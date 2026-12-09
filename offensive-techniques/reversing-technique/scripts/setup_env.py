#!/usr/bin/env python3
"""Detect OS, enumerate available analysis tools, and print or run install
commands for missing ones. Zero external dependencies. Never prompts.

Usage:
    python setup_env.py [--tier 1|2|3|4] [--install [--only a,b] [--yes]]

Without --install, only reports tool availability.
With --install, prints the install command for each selected missing tool.
Add --yes to execute those commands. --only limits the selection by name.
"""

import argparse
import os
import platform
import shutil
import subprocess
import sys

# ── Tool definitions ─────────────────────────────────────────────────────────

TOOLS = {
    1: {  # Core
        "cli": ["file", "strings", "python3", "py", "pip3", "pip"],
        "python_pkgs": [],
    },
    2: {  # Standard
        "cli": [
            "objdump", "dumpbin", "readelf", "nm", "yara", "exiftool",
            "7z", "r2", "rabin2", "rg", "xxd", "binwalk",
        ],
        "python_pkgs": ["pefile", "lief", "yara-python", "capstone", "oletools", "pycryptodome"],
    },
    3: {  # Advanced
        "cli": [
            "floss", "capa", "analyzeHeadless", "jadx", "apktool",
            "ilspycmd", "gdb", "upx", "diec",
        ],
        "python_pkgs": ["unicorn", "keystone-engine"],
    },
    4: {  # Dynamic (lab only)
        "cli": ["strace", "ltrace", "tshark", "procmon"],
        "python_pkgs": ["volatility3", "scapy"],
    },
}

# ── Install commands per platform ────────────────────────────────────────────

APT_PACKAGES = {
    "file": "file", "strings": "binutils", "objdump": "binutils",
    "readelf": "binutils", "nm": "binutils", "xxd": "xxd",
    "yara": "yara", "exiftool": "libimage-exiftool-perl",
    "7z": "p7zip-full", "rg": "ripgrep", "binwalk": "binwalk",
    "gdb": "gdb", "strace": "strace", "ltrace": "ltrace",
    "tshark": "tshark", "upx": "upx-ucl",
}

WINGET_PACKAGES = {
    "python3": "Python.Python.3.12", "py": "Python.Python.3.12",
    "7z": "7zip.7zip", "rg": "BurntSushi.ripgrep.MSVC",
    "yara": "VirusTotal.YARA",
    "exiftool": "OliverBetz.ExifTool",
}

PIP_INSTALL = "pip install --user"

# ── Detection ────────────────────────────────────────────────────────────────

def detect_platform() -> dict:
    system = platform.system()
    is_wsl = False
    if system == "Linux":
        try:
            with open("/proc/version", "r") as f:
                if "microsoft" in f.read().lower():
                    is_wsl = True
        except FileNotFoundError:
            pass

    return {
        "system": system,
        "is_wsl": is_wsl,
        "machine": platform.machine(),
        "python": sys.version,
        "label": f"{system} (WSL)" if is_wsl else system,
    }

def check_cli_tool(name: str) -> bool:
    return shutil.which(name) is not None

# Distribution name -> import name where they differ.
PY_IMPORT_NAMES = {
    "yara-python": "yara",
    "pycryptodome": "Crypto",
    "keystone-engine": "keystone",
}

def check_python_pkg(name: str) -> bool:
    pkg_import = PY_IMPORT_NAMES.get(name, name.replace("-", "_"))
    try:
        __import__(pkg_import)
        return True
    except ImportError:
        return False

def enumerate_tools(max_tier: int) -> dict:
    results = {"available": [], "missing": []}
    for tier in range(1, max_tier + 1):
        for tool in TOOLS[tier]["cli"]:
            entry = {"name": tool, "tier": tier, "type": "cli"}
            if check_cli_tool(tool):
                entry["status"] = "OK"
                results["available"].append(entry)
            else:
                entry["status"] = "MISSING"
                results["missing"].append(entry)
        for pkg in TOOLS[tier]["python_pkgs"]:
            entry = {"name": pkg, "tier": tier, "type": "python"}
            if check_python_pkg(pkg):
                entry["status"] = "OK"
                results["available"].append(entry)
            else:
                entry["status"] = "MISSING"
                results["missing"].append(entry)
    return results

# ── Installation ─────────────────────────────────────────────────────────────

def install_command(tool: dict, info: dict) -> list[str] | None:
    """Return the argv that installs `tool` on this platform, or None."""
    name = tool["name"]

    if tool["type"] == "python":
        return [sys.executable, "-m", "pip", "install", "--user", name]

    if tool["type"] == "cli":
        if info["system"] == "Linux" or info["is_wsl"]:
            apt_pkg = APT_PACKAGES.get(name)
            if apt_pkg:
                return ["sudo", "apt-get", "install", "-y", apt_pkg]
        elif info["system"] == "Windows":
            winget_id = WINGET_PACKAGES.get(name)
            if winget_id:
                return ["winget", "install", "--id", winget_id,
                        "--accept-source-agreements", "--accept-package-agreements"]
    return None

def install_tool(tool: dict, info: dict, execute: bool) -> bool:
    cmd = install_command(tool, info)
    if cmd is None:
        print(f"  [SKIP] No automated install for '{tool['name']}' on {info['label']}")
        return False
    print(f"  $ {subprocess.list2cmdline(cmd) if os.name == 'nt' else ' '.join(cmd)}")
    if not execute:
        return True
    # stdin closed: an installer that wants input fails instead of blocking.
    result = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True)
    status = "[OK]" if result.returncode == 0 else "[FAIL]"
    print(f"  {status} {tool['name']}")
    return result.returncode == 0

# ── Output ───────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(description="Malware analysis environment setup")
    parser.add_argument("--install", action="store_true",
                        help="Print install commands for missing tools (run them only with --yes)")
    parser.add_argument("--only", default="",
                        help="Comma-separated tool names to limit --install to")
    parser.add_argument("--yes", action="store_true",
                        help="Execute the install commands instead of printing them")
    parser.add_argument("--tier", type=int, default=3, choices=[1, 2, 3, 4],
                        help="Maximum tool tier to check (default: 3)")
    args = parser.parse_args()
    if args.yes and not args.install:
        parser.error("--yes requires --install")

    info = detect_platform()
    print("=" * 64)
    print("  Malware Analysis Environment Check")
    print("=" * 64)
    print(f"  Platform:  {info['label']}")
    print(f"  Arch:      {info['machine']}")
    print(f"  Python:    {info['python'].split()[0]}")

    results = enumerate_tools(args.tier)

    print(f"\n{'─' * 56}")
    print(f"  Available ({len(results['available'])})")
    print(f"{'─' * 56}")
    for t in results["available"]:
        print(f"  [OK]    T{t['tier']}  {t['name']:<24s}  ({t['type']})")

    print(f"\n{'─' * 56}")
    print(f"  Missing ({len(results['missing'])})")
    print(f"{'─' * 56}")
    for t in results["missing"]:
        print(f"  [MISS]  T{t['tier']}  {t['name']:<24s}  ({t['type']})")

    if not results["missing"]:
        print("\n  All tools available. Environment is ready.")
        print(f"{'=' * 64}")
        return

    # Coverage report
    total = len(results["available"]) + len(results["missing"])
    pct = len(results["available"]) / total * 100 if total > 0 else 0
    print(f"\n  Coverage: {len(results['available'])}/{total} ({pct:.0f}%)")

    if args.install:
        print(f"\n{'─' * 56}")
        print("  Installation" + ("" if args.yes else " (dry run; add --yes to execute)"))
        print(f"{'─' * 56}")
        only = {n.strip() for n in args.only.split(",") if n.strip()}
        unknown = only - {t["name"] for t in results["missing"]}
        for name in sorted(unknown):
            print(f"  [SKIP] {name}: not in the missing list for tier <= {args.tier}")
        for t in results["missing"]:
            if only and t["name"] not in only:
                continue
            install_tool(t, info, execute=args.yes)

    print(f"\n{'=' * 64}")

if __name__ == "__main__":
    main()
