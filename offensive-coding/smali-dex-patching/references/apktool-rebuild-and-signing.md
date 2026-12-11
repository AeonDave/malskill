# Apktool Rebuild and APK Signing

Load when the rebuild/sign step fails, when handling split APKs, or when choosing between v1/v2/v3/v4 signing schemes.

## Apktool workflow

```bash
# Decompile — separates resources, extracts smali per DEX
apktool d target.apk -o unpacked/
apktool d target.apk -o unpacked/ -r          # skip resources (if arsc decode fails)
apktool d target.apk -o unpacked/ -s          # skip smali (resources only)

# Rebuild
apktool b unpacked/ -o patched-unsigned.apk
apktool b unpacked/ -o patched-unsigned.apk --use-aapt2   # AAPT2 (default on modern apktool)
apktool b unpacked/ --no-crunch                # skip 9-patch/PNG optimization
```

Output goes to `dist/<name>.apk` unless `-o` overrides. Not signed, not aligned.

## `apktool.yml` — the bookkeeping file

Created during decompile at `unpacked/apktool.yml`. Contains:

```yaml
apkFileName: target.apk
compressionType: false
doNotCompress:
- resources.arsc
- assets/prof.data
- lib/arm64-v8a/libnative.so
isFrameworkApk: false
packageInfo:
  forcedPackageId: '127'
  renameManifestPackage: null
sdkInfo:
  minSdkVersion: '26'
  targetSdkVersion: '34'
sharedLibrary: false
sparseResources: false
unknownFiles: {}
usesFramework:
  ids:
  - 1
  tag: null
version: 2.11.0
versionInfo:
  versionCode: '42'
  versionName: 1.2.3
```

Key fields:

- `doNotCompress` — files kept uncompressed. `.so` files here are directly `mmap`-able (faster load, required for 16 KB page alignment).
- `minSdkVersion` — passed to apksigner via `--min-sdk-version`.
- `packageInfo.forcedPackageId` — if not `127` (0x7f, standard), you're editing a shared-library APK; do not merge resources across.

## AAPT vs AAPT2

- AAPT (v1) — deprecated; only for very old APKs that use compact resource formats AAPT2 can't parse.
- AAPT2 — default since apktool 2.8+; supports Android 12+ resource formats.
- Force with `--use-aapt2` (usually redundant on modern apktool).

## Common rebuild failures

| Error | Cause | Fix |
|-------|-------|-----|
| `Error: could not decode arsc file` | Original APK uses unsupported resource format | Retry with `apktool d -r` (skip resources); patch only smali |
| `resource id 0x7f0x0000 already used` | Two `public.xml` entries for the same ID | Deduplicate; usually from combining two split APKs |
| `Method too large` | Smali method has too many instructions after edit | Refactor edit into a helper method; use `.method static synthetic` |
| `Invalid resource directory name: res/font-v26` | Non-standard folder | Add to `doNotCompress` in `apktool.yml`, or accept the warning |
| `unknown file .../BootReceiver.class` | Leftover Java `.class` from a partial edit | Remove; apktool only wants `.smali` |
| `no framework file: 1` | Missing SDK framework | `apktool if <path>/android.jar` to install |
| `unresolved reference to Lcom/foo;` | Class referenced in smali doesn't exist | Fix typo, or copy the class from source APK |

### Smali-edit rebuild errors

`apktool b` errors are usually one of:

| Error | Fix |
|-------|-----|
| `resource id 0x7f0x0000 already used` | Two mods added to `public.xml`; delete duplicate or use `apk.sh` bundling |
| `Error: could not decode arsc file` | Resource decoding failed on decompile — retry with `apktool d -r` (skip resources); patch and rebuild without resources |
| `Invalid resource directory name` | Non-standard folder in res/; check `apktool.yml` `doNotCompress` list |
| `Method too large` (V/DEX opcodes) | Method size limit; smali edit added too many instructions. Refactor into a helper method |
| `unresolved reference to <class>;` | You referenced a class that doesn't exist; check descriptor spelling |
| `.registers` mismatch | Explicit register count doesn't match usage; recount or use `.locals` |

## zipalign

When using `apksigner`, align the APK before signing. An APK produced by the Android Gradle plugin normally needs only an alignment check.

```bash
zipalign -P 16 -f -v 4 unsigned.apk aligned.apk  # 16 KB page alignment for uncompressed .so files
zipalign -c -P 16 -v 4 aligned.apk               # verify native-library and ordinary entry alignment
```

Options:

- `-f` — overwrite if exists.
- `-v` — verbose.
- `-p` is the deprecated 4 KiB mode for uncompressed native libraries. Use `-P 16` to check their 16 KiB ZIP alignment. ELF segment alignment is a separate check. [Android zipalign](https://developer.android.com/tools/zipalign)
- `4` — the trailing "4" is the byte alignment for other entries; standard.

**Signing before aligning breaks the v2 signature.** Always align first.

## apksigner (canonical signer)

Distributed with Android build-tools. Handles v1, v2, v3, v3.1, v4.

```bash
apksigner sign \
    --ks debug.keystore \
    --ks-pass pass:android \
    --key-pass pass:android \
    --ks-key-alias androiddebugkey \
    --v1-signing-enabled true \
    --v2-signing-enabled true \
    --v3-signing-enabled true \
    --v4-signing-enabled false \
    --min-sdk-version 26 \
    --out patched-signed.apk aligned.apk
```

Verify:

```bash
apksigner verify --verbose --print-certs patched-signed.apk
```

Expected output:

```
Verifies
Verified using v1 scheme (JAR signing): true
Verified using v2 scheme (APK Signature Scheme v2): true
Verified using v3 scheme (APK Signature Scheme v3): true
Verified using v4 scheme (APK Signature Scheme v4): false
Number of signers: 1
Signer #1 certificate DN: CN=Android Debug, O=Android, C=US
Signer #1 certificate SHA-256 digest: <hash>
```

## v1, v2, v3, v4 — pick the right combo

| Scheme | What it signs | When required |
|--------|---------------|---------------|
| v1 (JAR signing) | Individual entries via `META-INF/*.SF`, `.RSA`, `.MF` | Android 6- default; still checked on newer versions if v2+ absent |
| v2 (APK Signature Scheme v2) | Whole-file signature block outside the JAR structure | Android 7+ minimum for compatibility; per-file entries can't be tampered |
| v3 | v2 + **signature lineage** for key rotation | Android 9+; use if you need to rotate signing keys |
| v3.1 | v3 with per-signer scope constraints | Android 13+; niche |
| v4 | Incremental installation; produces `<apk>.idsig` sidecar file; requires v2 or v3 | Android 11+; optional (enables `adb install --incremental`) |

| Target SDK | Minimum |
|------------|---------|
| < 24 (Android 6-) | v1 (JAR) alone; v2 supported but unnecessary |
| 24–27 | v1 + v2 |
| 28+ | v2 + v3 minimum; v1 optional |
| 30+ (streaming, fs-verity) | v4 optional (produces `.idsig` sidecar) |

Modern APKs sign with all four schemes when possible. Missing v2 or v3 means:

- Play Store rejects the upload.
- Play Integrity produces `MEETS_BASIC_INTEGRITY` at best (no `MEETS_STRONG_INTEGRITY`).
- Some devices refuse update from a v1-only APK when a v2-signed version was previously installed.

## Debug keystore

One-time creation (or reuse Android Studio's `~/.android/debug.keystore`):

```bash
keytool -genkey -v -keystore debug.keystore \
    -storepass android -keypass android \
    -alias androiddebugkey \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug, O=Android, C=US"
```

Password `android` is a convention; some tools (uber-apk-signer) auto-detect this and prompt if different.

## uber-apk-signer (wrapper)

github.com/patrickfav/uber-apk-signer — bundled apksigner + zipalign + embedded debug keystore.

```bash
# Sign with embedded debug keystore
java -jar uber-apk-signer.jar -a unsigned.apk

# Batch a directory
java -jar uber-apk-signer.jar -a /path/to/apks/

# With custom keystore
java -jar uber-apk-signer.jar -a unsigned.apk --ks release.keystore --ksAlias mykey

# With v3 rotation (lineage file)
java -jar uber-apk-signer.jar -a unsigned.apk --lineage sig.lineage \
    --ks old.keystore --ks new.keystore
```

Auto-verifies with `apksigner verify` and reports. Supports v1/v2/v3/v4 + lineage.

## Signature lineage (v3 key rotation)

Only relevant if you have the ORIGINAL app's signing keys and want to migrate to a new key while keeping install/update compatibility. Not for patching-third-party-apps workflows.

Create a lineage:

```bash
apksigner rotate \
    --out sig.lineage \
    --old-signer --ks old.keystore --ks-key-alias old \
    --new-signer --ks new.keystore --ks-key-alias new
```

Sign with the lineage:

```bash
apksigner sign \
    --ks new.keystore --ks-key-alias new \
    --lineage sig.lineage \
    --out signed.apk aligned.apk
```

## Split APKs (App Bundles)

Modern apps distribute as `.aab` → Play generates per-device APK splits:

- `base.apk` — code + core resources
- `split_config.<density>.apk` — density-specific resources
- `split_config.<language>.apk` — language resources
- `split_config.<abi>.apk` — architecture-specific `.so`

Install:

```bash
adb install-multiple base.apk split_arm64_v8a.apk split_xxhdpi.apk split_en.apk
```

Reason: signature verification is per-split; re-signing base but not splits fails install with a mismatched-signature error.

### Extracting installed splits

```bash
adb shell pm path com.target.app
# → package:/data/app/~~xxx/com.target.app-yyy/base.apk
# → package:/data/app/~~xxx/com.target.app-yyy/split_config.arm64_v8a.apk
# → package:/data/app/~~xxx/com.target.app-yyy/split_config.xxhdpi.apk

# Pull each
adb pull /data/app/~~xxx/com.target.app-yyy/base.apk
adb pull /data/app/~~xxx/com.target.app-yyy/split_config.arm64_v8a.apk
# ...
```

### Patching a split-APK app

**Option 1: patch only base.apk**

1. Extract, patch, rebuild, sign only `base.apk`.
2. Install with `adb install-multiple base.apk split_*.apk`.

Fails if splits are v3-signed with the original certificate and your patched base uses a different certificate — installs demand consistent signing key across all splits.

**Option 2: combine splits into one APK** (recommended)

Use **`apk.sh`** (github.com/ax/apk.sh) to combine splits into a single patchable APK. Then patch, rebuild, re-split or install as single:

```bash
apk.sh pull com.target.app                        # pulls splits from device
apk.sh patch com.target.app.apk                   # decompiles, prompts for edits
apk.sh build com.target.app.apk                   # rebuilds, signs with debug key
adb install com.target.app-patched.apk
```

`apk.sh` fixes resource ID conflicts between splits automatically.

**Option 3: manual combine**

1. `unzip` each split to a single directory.
2. Merge `resources.arsc` — non-trivial; usually easier to use `apk.sh` or `APKEditor` (github.com/REAndroid/APKEditor).
3. Rebuild as single APK.

## Install failures

| Error | Meaning | Fix |
|-------|---------|-----|
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Signing key differs from installed version | `adb uninstall com.target.app` first |
| `INSTALL_PARSE_FAILED_NO_CERTIFICATES` | Sign step failed silently | Re-run `apksigner sign`; verify with `apksigner verify` |
| `INSTALL_PARSE_FAILED_INCONSISTENT_CERTIFICATES` | Multi-APK install with mismatched signers | Sign every split with the same key |
| `INSTALL_FAILED_INVALID_APK` | zipalign missing or corrupted | Re-align with `zipalign -P 16 -f -v 4` |
| `INSTALL_FAILED_INSUFFICIENT_STORAGE` | Device out of space | Uninstall test apps; `adb shell pm trim-caches 999G` |
| `INSTALL_FAILED_VERSION_DOWNGRADE` | Target versionCode < installed | Increment `versionCode` in manifest, or uninstall first |

### Reinstall over previously-signed APK

Android refuses to install an APK signed with a different key on top of an existing install of the same package:

```
INSTALL_FAILED_UPDATE_INCOMPATIBLE: Package … signatures do not match
```

Options:

1. **Uninstall first**: `adb uninstall com.target.app` (loses app data).
2. **Change the package name** (extreme; breaks intents/uris — only works for standalone reversing).
3. **Rotate the original signature** with a lineage file (requires the original private key — you don't have it).

Realistic answer: uninstall and reinstall. For persistent data testing, `adb backup` before uninstall works only when the app allows: apps targeting API 31+ are excluded unless `android:debuggable="true"`; older targets honour `allowBackup`. See [Android 12 restrictions](https://developer.android.com/about/versions/12/behavior-changes-12#adb-backup-restrictions). Otherwise run against an emulator with snapshot support.

## Quick verification checklist

For native libraries, check every LOAD segment in every shipped 64-bit ABI. If `android-jni-ndk` is installed, load its `references/16kb-page-size.md` for the ELF and ZIP checks. [Android page-size verification](https://developer.android.com/guide/practices/page-sizes#alignment-use-tools)

```bash
# 1. Signed correctly
apksigner verify --verbose --print-certs patched.apk

# 2. Aligned correctly
zipalign -c -P 16 -v 4 patched.apk

# 3. Manifest sane
aapt2 dump badging patched.apk | head -20

# 4. For 16 KB device support, also check every LOAD segment in each shipped 64-bit ELF.

# 5. DEX class count sane
find unpacked/ -name '*.smali' | wc -l    # rough baseline

# 6. Install
adb install patched.apk
```

## Anti-patterns

- Signing before zipalign → v2 signature invalid.
- Using outdated apktool (< 2.9) on modern APKs → resource decode fails.
- Signing with jarsigner (Java's built-in) → v1 only; modern APKs need v2+.
- `apksigner` reads the minimum SDK from the manifest by default. Check an explicit override against the app's supported API range. [Android apksigner](https://developer.android.com/tools/apksigner)
- Editing `META-INF/*.SF` or `.RSA` files manually → signature invalidated; ignored by apksigner rebuild.
- Rebuilding without deleting old `dist/` → apktool may cache stale state; `rm -rf dist/` before rebuild.

## apktool 3.0.0 — breaking changes

apktool **3.0.0** removed aapt1 entirely (`--use-aapt1` gone), dropped `-api/--api-level`, made `--only-main-classes` default, removed advanced short flags and 32-bit support. Update any pinned `apktool 2.x` workflow: long options only, aapt2-only ([release post](https://apktool.org/blog/apktool-3.0.0)).
