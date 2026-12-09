#!/usr/bin/env bash
# Install Agent Skills from this repository as folders, .skill archives, or zip bundles.

set -euo pipefail

trap 'printf "[ERROR] Unexpected failure at line %s.\n" "$LINENO" >&2' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_ROOT=""
DESTINATION=""
FORMAT=""
LAYOUT=""
ALL=false
SKILL_REFS_RAW=""

VALIDATOR_SCRIPT="$SCRIPT_DIR/scripts/quick_validate.py"
PACKAGER_SCRIPT="$SCRIPT_DIR/scripts/package_skill.py"
SELECTOR_SCRIPT="$SCRIPT_DIR/scripts/skill_selector.py"
DISCOVERY_EXCLUSIONS=(
    "dist"
    "installed-skills"
    "node_modules"
    "tmp"
    "__pycache__"
)

info() {
    printf '[+] %s\n' "$1"
}

step() {
    printf '[*] %s\n' "$1"
}

warn() {
    printf '[!] %s\n' "$1"
}

usage() {
    printf '%s\n' \
        'Usage: ./install.sh [options]' \
        '' \
        'Options:' \
        '  -s, --source <dir>        Root to scan for SKILL.md folders (default: repo root)' \
        '  -d, --destination <dir>   Destination root for installed folders or .skill files' \
        '  -f, --format <folder|skill|zip>' \
        '                            folder = copy skill directories' \
        '                            skill  = create .skill zip archives' \
        '                            zip    = create standard .zip archives' \
        '  -l, --layout <flat|group>' \
        '                            flat   = install every selected skill at the destination root' \
        '                            group  = preserve the source-root-relative category structure' \
        '  -k, --skills <refs>       Comma-separated skill refs (relative paths or unique names)' \
        '  -a, --all                 Select all discovered skills' \
        '  -h, --help                Show this help' \
        '' \
        'Interactive tree: arrows navigate, Space toggles a checkbox, Enter opens a folder,' \
        'Backspace goes up, C continues, Q cancels. [.] means partially selected.' \
        '' \
        'Examples:' \
        '  ./install.sh' \
        '  ./install.sh --all --format folder --layout flat --destination ~/.agents/skills' \
        '  ./install.sh --skills offensive-tools/windows/mimikatz --format zip --layout group --destination ./dist/skills'
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -s|--source|-d|--destination|-f|--format|-l|--layout|-k|--skills)
            if [[ $# -lt 2 || -z "$2" ]]; then
                printf '[ERROR] Missing value for %s.\n' "$1" >&2
                exit 1
            fi
            ;;
    esac
    case "$1" in
        -s|--source)
            SOURCE_ROOT="$2"
            shift 2
            ;;
        -d|--destination)
            DESTINATION="$2"
            shift 2
            ;;
        -f|--format)
            FORMAT="$2"
            shift 2
            ;;
        -l|--layout)
            LAYOUT="$2"
            shift 2
            ;;
        -k|--skills)
            SKILL_REFS_RAW="$2"
            shift 2
            ;;
        -a|--all)
            ALL=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf '[ERROR] Unknown argument: %s\n' "$1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

if [[ -z "$SOURCE_ROOT" ]]; then
    SOURCE_ROOT="$SCRIPT_DIR"
fi
SOURCE_ROOT="$(cd "$SOURCE_ROOT" && pwd)"

if [[ ! -f "$VALIDATOR_SCRIPT" || ! -f "$PACKAGER_SCRIPT" ]]; then
    printf '[ERROR] Validator or packager script not found under %s\n' "$SCRIPT_DIR" >&2
    exit 1
fi

declare -a PYTHON_CMD=()
is_wsl() {
    grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null || grep -qi microsoft /proc/version 2>/dev/null
}

find_python() {
    if [[ -x "$SCRIPT_DIR/.venv/bin/python3" ]]; then
        PYTHON_CMD=("$SCRIPT_DIR/.venv/bin/python3")
        return
    fi
    if ! is_wsl && [[ -x "$SCRIPT_DIR/.venv/Scripts/python.exe" ]]; then
        PYTHON_CMD=("$SCRIPT_DIR/.venv/Scripts/python.exe")
        return
    fi
    if command -v python3 >/dev/null 2>&1 && python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' >/dev/null 2>&1; then
        PYTHON_CMD=(python3)
        return
    fi
    if command -v python >/dev/null 2>&1 && python -c 'import sys; sys.exit(sys.version_info < (3, 10))' >/dev/null 2>&1; then
        PYTHON_CMD=(python)
        return
    fi
    printf '[ERROR] Python not found. Install Python or activate the repo virtual environment first.\n' >&2
    exit 1
}

run_python() {
    "${PYTHON_CMD[@]}" -X utf8 "$@"
}

find_python

# ─── Skill discovery ──────────────────────────────────────────────────────────

declare -a SKILL_NAMES=()
declare -a SKILL_RELS=()
declare -a SKILL_FULLS=()

should_skip_skill_dir() {
    local rel="$1"
    local segment excluded

    [[ "$rel" == '.' ]] && return 1

    IFS='/' read -r -a segments <<< "$rel"
    for segment in "${segments[@]}"; do
        if [[ "$segment" == .* ]]; then
            return 0
        fi
        if [[ "$segment" == _* ]]; then
            return 0
        fi
        for excluded in "${DISCOVERY_EXCLUSIONS[@]}"; do
            if [[ "$segment" == "$excluded" ]]; then
                return 0
            fi
        done
    done

    return 1
}

discover_skills() {
    while IFS= read -r -d '' skill_file; do
        local dir rel name
        dir="$(cd "$(dirname "$skill_file")" && pwd)"
        rel="${dir#"$SOURCE_ROOT"/}"
        if [[ "$dir" == "$SOURCE_ROOT" ]]; then
            rel="."
        fi
        if should_skip_skill_dir "$rel"; then
            continue
        fi
        name="$(basename "$dir")"
        SKILL_NAMES+=("$name")
        SKILL_RELS+=("$rel")
        SKILL_FULLS+=("$dir")
    done < <(find "$SOURCE_ROOT" -type f \( -name 'SKILL.md' -o -name 'skill.md' \) -print0 | sort -z)

    if [[ ${#SKILL_FULLS[@]} -eq 0 ]]; then
        printf '[ERROR] No SKILL.md files found under %s\n' "$SOURCE_ROOT" >&2
        exit 1
    fi
}

declare -a SELECTED_NAMES=()
declare -a SELECTED_RELS=()
declare -a SELECTED_FULLS=()
add_selection_by_index() {
    local index="$1"
    local full="${SKILL_FULLS[$((index - 1))]}"
    local i
    for ((i = 0; i < ${#SELECTED_FULLS[@]}; i++)); do
        if [[ "${SELECTED_FULLS[$i]}" == "$full" ]]; then
            return
        fi
    done
    SELECTED_NAMES+=("${SKILL_NAMES[$((index - 1))]}")
    SELECTED_RELS+=("${SKILL_RELS[$((index - 1))]}")
    SELECTED_FULLS+=("$full")
}

resolve_skill_ref() {
    local ref="$1"
    local normalized="${ref//\\//}"
    local -a exact_matches=()
    local -a name_matches=()
    local i

    for ((i = 0; i < ${#SKILL_FULLS[@]}; i++)); do
        if [[ "${SKILL_RELS[$i]}" == "$normalized" || "${SKILL_FULLS[$i]}" == "$normalized" ]]; then
            exact_matches+=("$((i + 1))")
        fi
        if [[ "${SKILL_NAMES[$i]}" == "$normalized" ]]; then
            name_matches+=("$((i + 1))")
        fi
    done

    if [[ ${#exact_matches[@]} -gt 0 ]]; then
        printf '%s\n' "${exact_matches[@]}"
        return
    fi

    if [[ ${#name_matches[@]} -eq 1 ]]; then
        printf '%s\n' "${name_matches[0]}"
        return
    fi

    if [[ ${#name_matches[@]} -gt 1 ]]; then
        printf '[ERROR] Ambiguous skill reference: %s\n' "$ref" >&2
        printf '        Use one of:\n' >&2
        for i in "${name_matches[@]}"; do
            printf '        - %s\n' "${SKILL_RELS[$((i - 1))]}" >&2
        done
        exit 1
    fi

    printf '[ERROR] Skill reference not found: %s\n' "$ref" >&2
    exit 1
}

select_skills() {
    local i ref indexes catalog_file selected_paths selected_path matched
    if $ALL; then
        for ((i = 1; i <= ${#SKILL_FULLS[@]}; i++)); do
            add_selection_by_index "$i"
        done
        return
    fi

    if [[ -n "$SKILL_REFS_RAW" ]]; then
        IFS=',' read -r -a refs <<< "$SKILL_REFS_RAW"
        for ref in "${refs[@]}"; do
            indexes="$(resolve_skill_ref "$ref")" || exit 1
            while IFS= read -r idx; do
                [[ -n "$idx" ]] && add_selection_by_index "$idx"
            done <<< "$indexes"
        done
        return
    fi

    step "Discovered ${#SKILL_FULLS[@]} skill folders under $SOURCE_ROOT"
    catalog_file="$(mktemp)"
    if ! {
        for ((i = 0; i < ${#SKILL_RELS[@]}; i++)); do
            printf '%s\0%s\0' "${SKILL_NAMES[$i]}" "${SKILL_RELS[$i]}"
        done
    } | run_python -c 'import json, sys
from pathlib import Path
fields = sys.stdin.buffer.read().decode("utf-8").split("\0")[:-1]
records = [{"name": fields[i], "path": fields[i + 1]} for i in range(0, len(fields), 2)]
Path(sys.argv[1]).write_text(json.dumps(records), encoding="utf-8")' "$catalog_file"; then
        rm -f -- "$catalog_file"
        exit 1
    fi
    if selected_paths="$(run_python "$SELECTOR_SCRIPT" --skills-file "$catalog_file")"; then
        rm -f -- "$catalog_file"
    else
        rm -f -- "$catalog_file"
        exit 1
    fi
    while IFS= read -r selected_path; do
        selected_path="${selected_path%$'\r'}"
        [[ -z "$selected_path" ]] && continue
        matched=false
        for ((i = 0; i < ${#SKILL_RELS[@]}; i++)); do
            if [[ "${SKILL_RELS[$i]}" == "$selected_path" ]]; then
                add_selection_by_index "$((i + 1))"
                matched=true
                break
            fi
        done
        if ! $matched; then
            printf '[ERROR] Unknown selector result: %s\n' "$selected_path" >&2
            exit 1
        fi
    done <<< "$selected_paths"
}

assert_unique_artifact_names() {
    local i
    {
    for ((i = 0; i < ${#SELECTED_NAMES[@]}; i++)); do
        printf '%s\0%s\0' "${SELECTED_NAMES[$i]}" "${SELECTED_RELS[$i]}"
    done
    } | run_python -c 'import os, sys
fields = sys.stdin.buffer.read().decode("utf-8").split("\0")[:-1]
seen = {}
for name, path in zip(fields[::2], fields[1::2]):
    stem = path if sys.argv[1] == "group" and path != "." else name
    key = os.path.normcase(stem)
    if key in seen:
        sys.exit("[ERROR] Selected skills would collide at install time: " + seen[key] + " and " + path)
    seen[key] = path
' "$LAYOUT"
}

skill_dir_target_path() {
    local rel="$1"
    local name="$2"

    if [[ "$LAYOUT" == 'group' && "$rel" != '.' ]]; then
        printf '%s/%s\n' "$DESTINATION" "$rel"
        return
    fi

    printf '%s/%s\n' "$DESTINATION" "$name"
}

archive_target_path() {
    local rel="$1"
    local name="$2"
    local extension="$3"
    local parent_dir

    if [[ "$LAYOUT" == 'group' && "$rel" != '.' ]]; then
        parent_dir="$(dirname "$rel")"
        if [[ "$parent_dir" != '.' ]]; then
            printf '%s/%s/%s.%s\n' "$DESTINATION" "$parent_dir" "$name" "$extension"
            return
        fi
    fi

    printf '%s/%s.%s\n' "$DESTINATION" "$name" "$extension"
}

canonical_path() {
    local resolved
    resolved="$(run_python -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve())' "$1")" || return 1
    resolved="${resolved%$'\r'}"
    if command -v cygpath >/dev/null 2>&1; then
        cygpath -u "$resolved"
    else
        printf '%s\n' "$resolved"
    fi
}

assert_safe_targets() {
    local target="${1:-}"
    printf '%s\0' "${SKILL_RELS[@]}" | run_python -c 'import sys
from pathlib import Path, PurePosixPath
root, destination = (Path(value).resolve() for value in sys.argv[1:3])
format_name, layout, explicit_target = sys.argv[3:6]
paths = sys.stdin.buffer.read().decode("utf-8").split("\0")[:-1]
sources = [root.joinpath(*PurePosixPath(path).parts).resolve() for path in paths]
targets = []
if explicit_target:
    targets.append(Path(explicit_target).resolve())
else:
    for path in sys.argv[6:]:
        relative = PurePosixPath(path)
        name = root.name if path == "." else relative.name
        if format_name == "folder":
            target = destination.joinpath(*relative.parts) if layout == "group" and path != "." else destination / name
        else:
            parent = destination.joinpath(*relative.parent.parts) if layout == "group" and path != "." else destination
            target = parent / (name + "." + format_name)
        targets.append(target.resolve())
for target in targets:
    if target == destination or destination not in target.parents:
        sys.exit("[ERROR] Install target escapes destination: " + str(target))
    for source in sources:
        if target == source or target in source.parents or source in target.parents:
            sys.exit("[ERROR] Install target overlaps source skill: " + str(target))
' "$SOURCE_ROOT" "$DESTINATION" "$FORMAT" "$LAYOUT" "$target" "${SELECTED_RELS[@]}"
}

choose_destination() {
    local home_dir choice manual index custom_index option
    local -a known_options=()
    local -a ordered_options=()

    if [[ -n "$DESTINATION" ]]; then
        DESTINATION="$(canonical_path "$DESTINATION")"
        return
    fi

    home_dir="${HOME:-$SCRIPT_DIR}"
    known_options=(
        "$home_dir/.agents/skills"
        "$home_dir/.claude/skills"
        "$home_dir/.pi/agent/skills"
        "$home_dir/.codex/skills"
        "$home_dir/.copilot/skills"
        "/etc/codex/skills"
    )

    for option in "${known_options[@]}"; do
        if [[ -d "$option" ]]; then
            ordered_options+=("$option")
        fi
    done

    step "Choose destination root"
    for ((index = 0; index < ${#ordered_options[@]}; index++)); do
        printf '[%d] %s (existing)\n' "$((index + 1))" "${ordered_options[$index]}"
    done
    custom_index=$(( ${#ordered_options[@]} + 1 ))
    printf '[%d] Enter a custom destination path\n' "$custom_index"
    read -r -p 'Select destination: ' choice

    choice="${choice// /}"
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#ordered_options[@]} )); then
        DESTINATION="${ordered_options[$((choice - 1))]}"
    elif [[ "$choice" =~ ^[0-9]+$ ]] && (( choice == custom_index )); then
        read -r -p 'Enter destination path: ' manual
        if [[ -z "$manual" ]]; then
            printf '[ERROR] Destination path cannot be empty.\n' >&2
            exit 1
        fi
        DESTINATION="$manual"
    else
        printf '[ERROR] Invalid destination selection: %s\n' "$choice" >&2
        exit 1
    fi

    DESTINATION="$(canonical_path "$DESTINATION")"
}

choose_format() {
    local choice
    if [[ -n "$FORMAT" ]]; then
        case "$FORMAT" in
            folder|skill|zip) return ;;
            *)
                printf '[ERROR] Unsupported format: %s\n' "$FORMAT" >&2
                exit 1
                ;;
        esac
    fi

    step 'Choose output format'
    printf '[1] folder  - copy each skill directory into the destination root\n'
    printf '[2] .skill  - create a standard zip-based .skill archive per selected skill\n'
    printf '[3] .zip    - create a standard .zip archive per selected skill\n'
    read -r -p 'Select format: ' choice
    case "${choice// /}" in
        1) FORMAT='folder' ;;
        2) FORMAT='skill' ;;
        3) FORMAT='zip' ;;
        *)
            printf '[ERROR] Invalid format selection: %s\n' "$choice" >&2
            exit 1
            ;;
    esac
}

choose_layout() {
    local choice
    if [[ -n "$LAYOUT" ]]; then
        case "$LAYOUT" in
            flat|group) return ;;
            *)
                printf '[ERROR] Unsupported layout: %s\n' "$LAYOUT" >&2
                exit 1
                ;;
        esac
    fi

    step 'Choose install layout'
    printf '[1] flat   - install every selected skill at the destination root\n'
    printf '[2] group  - preserve the source-root-relative category structure\n'
    read -r -p 'Select layout: ' choice
    case "${choice// /}" in
        1) LAYOUT='flat' ;;
        2) LAYOUT='group' ;;
        *)
            printf '[ERROR] Invalid layout selection: %s\n' "$choice" >&2
            exit 1
            ;;
    esac
}

validate_selected_skills() {
    local i
    for ((i = 0; i < ${#SELECTED_FULLS[@]}; i++)); do
        step "Validating ${SELECTED_RELS[$i]}"
        run_python "$VALIDATOR_SCRIPT" "${SELECTED_FULLS[$i]}"
    done
}

remove_existing_skill_directory() {
    local target="$1"
    if [[ ! -e "$target" ]]; then
        return
    fi
    if [[ ! -d "$target" ]]; then
        printf '[ERROR] Target exists and is not a directory: %s\n' "$target" >&2
        exit 1
    fi
    assert_safe_targets "$target"
    rm -rf -- "$target"
}

install_as_folders() {
    local i target target_parent
    mkdir -p "$DESTINATION"
    for ((i = 0; i < ${#SELECTED_FULLS[@]}; i++)); do
        target="$(skill_dir_target_path "${SELECTED_RELS[$i]}" "${SELECTED_NAMES[$i]}")"
        target_parent="$(dirname "$target")"
        if [[ -e "$target" ]]; then
            warn "Removing existing installed skill directory: $target"
            remove_existing_skill_directory "$target"
        fi
        mkdir -p "$target_parent"
        step "Installing folder ${SELECTED_RELS[$i]} -> $target"
        cp -R "${SELECTED_FULLS[$i]}" "$target"
    done
}

install_as_archives() {
    local extension="$1"
    local i target target_dir temp_dir packaged
    mkdir -p "$DESTINATION"
    for ((i = 0; i < ${#SELECTED_FULLS[@]}; i++)); do
        target="$(archive_target_path "${SELECTED_RELS[$i]}" "${SELECTED_NAMES[$i]}" "$extension")"
        target_dir="$(dirname "$target")"
        mkdir -p "$target_dir"
        if [[ -e "$target" ]]; then
            if [[ -d "$target" ]]; then
                printf '[ERROR] Refusing to overwrite directory with .%s archive: %s\n' "$extension" "$target" >&2
                exit 1
            fi
            warn "Replacing existing archive: $target"
        fi
        step "Packaging ${SELECTED_RELS[$i]} -> $target"
        temp_dir="$(mktemp -d)"
        if ! run_python "$PACKAGER_SCRIPT" "${SELECTED_FULLS[$i]}" "$temp_dir"; then
            rm -rf "$temp_dir"
            exit 1
        fi

        packaged="$temp_dir/${SELECTED_NAMES[$i]}.skill"
        if [[ ! -f "$packaged" ]]; then
            rm -rf "$temp_dir"
            printf '[ERROR] Packager did not create expected archive: %s\n' "$packaged" >&2
            exit 1
        fi

        if ! assert_safe_targets "$target" || ! mv -f -- "$packaged" "$target"; then
            rm -rf -- "$temp_dir"
            exit 1
        fi
        rm -rf "$temp_dir"
    done
}

# ─── Main ─────────────────────────────────────────────────────────────────────

printf '\n'
info "Agent Skills installer"
printf '[*] Source root: %s\n' "$SOURCE_ROOT"
printf '\n'

# ── Skills flow ──
discover_skills
select_skills

if [[ ${#SELECTED_FULLS[@]} -eq 0 ]]; then
    printf '[ERROR] No skills selected.\n' >&2
    exit 1
fi

choose_format
choose_layout
assert_unique_artifact_names
choose_destination
assert_safe_targets

printf '\n'
info "Selected ${#SELECTED_FULLS[@]} skill(s)"
info "Destination root: $DESTINATION"
info "Format: $FORMAT"
info "Layout: $LAYOUT"
printf '\n'

validate_selected_skills

case "$FORMAT" in
    folder)
        install_as_folders
        ;;
    skill)
        install_as_archives 'skill'
        ;;
    zip)
        install_as_archives 'zip'
        ;;
    *)
        printf '[ERROR] Unsupported format: %s\n' "$FORMAT" >&2
        exit 1
        ;;
esac

printf '\n'
info 'Install complete.'
for ((i = 0; i < ${#SELECTED_FULLS[@]}; i++)); do
    if [[ "$FORMAT" == 'folder' ]]; then
        printf '    %s\n' "$(skill_dir_target_path "${SELECTED_RELS[$i]}" "${SELECTED_NAMES[$i]}")"
    elif [[ "$FORMAT" == 'zip' ]]; then
        printf '    %s\n' "$(archive_target_path "${SELECTED_RELS[$i]}" "${SELECTED_NAMES[$i]}" 'zip')"
    else
        printf '    %s\n' "$(archive_target_path "${SELECTED_RELS[$i]}" "${SELECTED_NAMES[$i]}" 'skill')"
    fi
done
