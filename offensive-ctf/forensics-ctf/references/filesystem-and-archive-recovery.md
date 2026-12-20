# Filesystem and Archive Recovery

## Table of Contents
- [Safe Archive Triage and In-Memory Payload Inspection](#safe-archive-triage-and-in-memory-payload-inspection)
- [LUKS Master Key Recovery from Memory Dump](#luks-master-key-recovery-from-memory-dump)
- [PRNG Timestamp Seed Brute-Force for Encryption Key Recovery](#prng-timestamp-seed-brute-force-for-encryption-key-recovery)
- [VBA Macro Encoded Binary Recovery](#vba-macro-encoded-binary-recovery)
- [FemtoZip Shared Dictionary Decompression](#femtozip-shared-dictionary-decompression)
- [XFS Filesystem Reconstruction from Corrupted Metadata](#xfs-filesystem-reconstruction-from-corrupted-metadata)
- [Tar Archive Duplicate Entry Extraction](#tar-archive-duplicate-entry-extraction)
- [Nested Matryoshka Filesystem Extraction](#nested-matryoshka-filesystem-extraction)
- [Anti-Carving via Null Byte Interleaving](#anti-carving-via-null-byte-interleaving)
- [BTRFS Subvolume/Snapshot Recovery](#btrfs-subvolumesnapshot-recovery)
- [FAT16 Free Space Data Recovery](#fat16-free-space-data-recovery)
- [FAT16 Deleted File Recovery via Sleuth Kit](#fat16-deleted-file-recovery-via-sleuth-kit)
- [Ext2 Orphaned Inode Recovery via fsck](#ext2-orphaned-inode-recovery-via-fsck)
- [Corrupted ZIP Repair via Header Field Manipulation](#corrupted-zip-repair-via-header-field-manipulation)
- [Recovering Deleted.git Repository from FAT Image](#recovering-deletedgit-repository-from-fat-image)
- [DNSSEC Key Recovery from Git Commit History](#dnssec-key-recovery-from-git-commit-history)
- [XZ Stream Header Repair via CRC32 Reconstruction](#xz-stream-header-repair-via-crc32-reconstruction)
- [ZipCrypto Known-Plaintext Cracking via bkcrack](#zipcrypto-known-plaintext-cracking-via-bkcrack)
- [SQLite Serial-Type Byte Forensics](#sqlite-serial-type-byte-forensics)
- [Recursive Binwalk Chain PNG->PDF->DOCX->PNG->Base64](#recursive-binwalk-chain-png-pdf-docx-png-base64)
- [Regex-Password Nested Zip Chain with exrex](#regex-password-nested-zip-chain-with-exrex)
- [See Also](#see-also)

-

## Safe Archive Triage and In-Memory Payload Inspection

Inventory an untrusted archive before extraction. Record member names, declared sizes, compression ratios, encryption state, and total claimed output. Reject absolute paths, drive/device paths, `..` traversal, NTFS alternate-data-stream names, and entries whose resolved destination escapes the case workspace. Do not call `extractall()` on unvalidated members.

For an encrypted ZIP containing a quarantinable executable, hash and analyze the member directly in memory:

```python
import hashlib
import zipfile
import pefile

with zipfile.ZipFile("evidence.zip") as archive:
    payload = archive.read("collection/path/sample.exe", pwd=b"case-password")

print(hashlib.sha256(payload).hexdigest())
pe = pefile.PE(data=payload, fast_load=False)
print(hex(pe.OPTIONAL_HEADER.ImageBase), pe.FILE_HEADER.Machine)
```

This preserves the original container and avoids materializing malware merely to inspect PE headers, imports, strings, or disassembly. If a tool requires a file, use an isolated execution workspace and record that exception explicitly.

Tar headers may claim huge sparse files even when the compressed archive is small. List names and sizes first, set per-member and total-output limits, and stream only relevant regular files:

```python
import tarfile

limit = 128 * 1024 * 1024
with tarfile.open("logs.tar.gz", mode="r|*") as archive:
    for member in archive:
        if member.isfile() and member.size <= limit and member.name.endswith("auth.log"):
            stream = archive.extractfile(member)
            for line in stream or ():
                # Apply a bounded evidence search here.
                pass
```

Monitor free space before any bulk recovery. If an extraction is aborted, remove only the resolved derived output tree after verifying it remains inside the case workspace; never touch the original archive.

-

## LUKS Master Key Recovery from Memory Dump

Recover LUKS encryption keys from VM memory dumps using AES key schedule detection:

1. **Extract memory:** Obtain memory dump from VM snapshot (.elf,.vmem,.raw)
2. **Find AES keys:** Use `aeskeyfind` to detect AES key schedules in memory

```bash
aeskeyfind memory.elf
# Output: candidate AES-256 keys (64 hex chars each)
```

3. **Write key to file:** Convert hex key to binary

```bash
echo "deadbeef..." | xxd -r -p > master.key
```

4. **Add new LUKS passphrase using master key:**

```bash
cryptsetup luksAddKey -master-key-file master.key /dev/mapper/volume
# Enter new passphrase when prompted
cryptsetup luksOpen /dev/mapper/volume decrypted
mount /dev/mapper/decrypted /mnt
```

**Key insight:** AES key schedules have a distinctive mathematical structure that `aeskeyfind` detects regardless of where they appear in memory. Works for LUKS, dm-crypt, FileVault, and BitLocker volumes.

Companion tools: `rsakeyfind` (RSA keys), `aesfix`.

-

## PRNG Timestamp Seed Brute-Force for Encryption Key Recovery

When encryption keys are generated from PRNG seeded with timestamps, brute-force the seed:

1. **Identify seed source:** Look for `Time.now.to_i`, `time(NULL)`, `System.currentTimeMillis()` used as PRNG seed
2. **Determine time window:** Use file metadata (creation/modification timestamps) to bound the search
3. **Brute-force seeds:** Try each second in a +/-24 hour window around the file timestamp

```python
import struct
from Crypto.Cipher import AES

# Ruby-compatible Random implementation (or use ctypes for C rand)
for seed in range(timestamp - 86400, timestamp + 86400):
    rng = RandomWithSeed(seed)
    key = bytes([rng.rand(256) for _ in range(32)])  # AES-256
    iv = bytes([rng.rand(256) for _ in range(16)])

    cipher = AES.new(key, AES.MODE_CBC, iv)
    plaintext = cipher.decrypt(ciphertext)

    # Validate: check for known file signatures
    if plaintext[:4] == b'\x89PNG' or plaintext[:2] == b'\xff\xd8':
        print(f"Found key with seed: {seed}")
        break
```

**Key insight:** Expand the time window beyond the obvious timestamp - clock skew, timezone differences, and filesystem granularity can shift the effective seed by hours.

-

## VBA Macro Encoded Binary Recovery

Excel/Word macros may encode binary data in cell values. Extract and decode:

1. **Extract macro:** Use `olevba` or open in LibreOffice to inspect VBA code
2. **Identify encoding:** Look for cell iteration patterns like `Cells(i, j).Value`
3. **Reverse the encoding formula:**

```python
# If macro encodes as: cell_value = byte_value * 3 + 78
# Reverse: byte_value = (cell_value - 78) // 3

import openpyxl
wb = openpyxl.load_workbook('challenge.xlsx')
ws = wb.active

binary_data = bytearray()
for row in ws.iter_rows():
    for cell in row:
        if cell.value is not None:
            binary_data.append((int(cell.value) - 78) // 3)

with open('recovered.bin', 'wb') as f:
    f.write(binary_data)
```

**Key insight:** Check the recovered file with `file` command - common outputs are ELF binaries, PE executables, or images containing the flag.

-

## FemtoZip Shared Dictionary Decompression

FemtoZip uses a shared dictionary model for compressing corpora of similar documents. When given a `.model` file and compressed data:

```bash
# Install femtozip
git clone https://github.com/gtoubassi/femtozip
cd femtozip && make

# Decompress using provided model./fzip -model fashion.model -decompress compressed_dir/ -output decompressed_dir/
```

After decompression, search through potentially thousands of files:

```bash
# Filter by metadata fields
grep -r "category.*forensic" decompressed_dir/ | grep "year.*2016"
```

**Key insight:** FemtoZip is rare in lab tasks. Identify it by the `.model` file and the presence of many small compressed files that share common structure (JSON, XML templates).

-

## XFS Filesystem Reconstruction from Corrupted Metadata

When XFS superblock or allocation group metadata is corrupted but inodes are intact:

1. **Parse inode directly:** XFS inodes contain extent lists with `[startoff, startblock, blockcount]` tuples
2. **Calculate block offsets:** Multiply startblock by filesystem block size (typically 4K)
3. **Extract file data:** Copy blocks directly from the raw disk image

```bash
# Extract file from known inode extent
# startblock=104333, blockcount=256, block_size=4096
dd if=disk.img bs=4096 skip=104333 count=256 of=recovered.jpg

# Parse XFS inode structure (at known offset)
python3 -c "
import struct
with open('disk.img', 'rb') as f:
    f.seek(inode_offset)
    magic = f.read(2)  # 'IN' = 0x494e
    # Parse di_core (96 bytes): mode, uid, gid, nlink, size, etc.
    # Parse extent list: each extent = 16 bytes
    # startoff (54 bits) | startblock (52 bits) | blockcount (21 bits)
"
```

**Key insight:** XFS stores extent maps inline in the inode (up to ~4 extents). For files with more extents, follow the B+tree root in the inode. Use `xfs_db` if available: `xfs_db -r disk.img` → `inode <num>` → `print`.

-

## Tar Archive Duplicate Entry Extraction

List member names before extracting. Repeated paths can represent distinct records; extracting the whole archive into one directory can overwrite earlier versions. For a known regular file, GNU tar counts exact named occurrences from one:

```bash
tar -tf archive.tar.xz
tar --extract --file=archive.tar.xz --occurrence=2 --to-stdout -- ./report.txt > second.bin
```

Keep the archive spelling, including any leading `./`. Check the exit status: shell redirection can create an empty output even when no member matched. For multiple copies, iterate over [TarInfo records](https://docs.python.org/3/library/tarfile.html#tarfile.TarFile.extractfile), not repeated lookups by name:

```python
import shutil
import tarfile

with tarfile.open("archive.tar.xz", "r|*") as archive:
    for index, member in enumerate(archive):
        if member.isfile() and member.name == "./report.txt":
            with archive.extractfile(member) as src, open(f"entry-{index}.bin", "xb") as dst:
                shutil.copyfileobj(src, dst)
```

The index is the zero-based position in the archive, not the occurrence number. Use a fresh output directory and bound total expanded bytes for untrusted inputs.

## Nested Matryoshka Filesystem Extraction

Identify the next layer by content, not filename. Keep the parent unchanged and write each decoded child to a new file, e.g. `xz -dc -- layer-1 > layer-2` or `gzip -dc -- layer-1 > layer-2`. Stop on a decoder error, repeated content, exhausted expansion budget or an ambiguous choice of children. Record the parent hash, member path, offset and child hash at each step.

- For partitioned media, extract the selected partition or set [`losetup --read-only --offset`](https://man7.org/linux/man-pages/man8/losetup.8.html) in **bytes**: start LBA × logical sector size. Bound the mapping with `--sizelimit` using the partition length in bytes.
- Prefer an offline filesystem reader. If mounting a working copy, suppress filesystem-specific recovery: [ext4](https://docs.kernel.org/admin-guide/ext4.html) can replay its journal even with `ro`; use `ro,noload`. A dirty filesystem seen without replay can be inconsistent. For Btrfs see [snapshot recovery](#btrfs-subvolumesnapshot-recovery).
- Enumerate candidates rather than piping the first path into the next iteration. Unmount before detaching the associated loop device. A missing driver or failed mount is a coverage gap, not an empty layer.

```bash
#!/bin/bash
# Unwrap nested layers without modifying any parent; each child is decoded into a new file.
set -eu
layer="disk.img"
for i in $(seq 1 20); do
    echo "=== Layer $i: $layer ==="
    kind=$(file -b "$layer")
    echo "$kind"
    next="layer-$((i+1)).bin"
    case "$kind" in
        *XZ*)         xz -dc -- "$layer" > "$next" ;;
        *gzip*)       gzip -dc -- "$layer" > "$next" ;;
        *ext2*|*ext3*|*ext4*|*ISO*|*XFS*|*HFS*|*AmigaDOS*)
            mkdir -p "mnt-$i"
            # ro,noload suppresses ext journal replay; other filesystems may ignore noload or need norecovery
            sudo mount -o ro,noload,loop "$layer" "mnt-$i" || { echo "mount failed: $kind"; break; }
            find "mnt-$i" -type f \( -name '*.img' -o -name '*.xz' -o -name '*.gz' \) | head
            child=$(find "mnt-$i" -type f \( -name '*.img' -o -name '*.xz' -o -name '*.gz' \) | head -n 1)
            [ -n "$child" ] || { echo "no nested image"; break; }
            cp -- "$child" "$next"
            sudo umount "mnt-$i" ;;
        *) echo "unrecognized layer"; break ;;
    esac
    layer="$next"
done
```

## Anti-Carving via Null Byte Interleaving

Files stored with null bytes inserted at every other position defeat magic-byte-based file carving tools (binwalk, foremost, scalpel):

1. **Identify anti-carving:** File carving finds nothing, but `xfs_db` or filesystem-level tools show the file exists with correct size
2. **Extract raw blocks:** Use filesystem extent information to locate file data

```bash
# XFS: find file extents
xfs_db -r disk.img -c 'inode <inum>' -c 'print'
# Extract extent data
dd if=disk.img bs=4096 skip=<startblock> count=<blockcount> of=raw.bin
```

3. **Remove interleaved null bytes:** Keep only even-positioned (or odd-positioned) bytes

```python
with open('raw.bin', 'rb') as f:
    data = f.read()
# Remove null bytes at odd positions
cleaned = bytes(data[i] for i in range(0, len(data), 2))
with open('cleaned.bin', 'wb') as f:
    f.write(cleaned)
```

```perl
# Perl one-liner equivalent
perl -0777 -pe 's/(.)./\1/gs' raw.bin > recovered.png
```

**Key insight:** When file carving fails but the filesystem metadata is intact, extract via block-level access and look for byte-level obfuscation patterns. Null byte interleaving doubles the file size — compare actual size vs expected size as a detection heuristic.

-

-

## BTRFS Subvolume/Snapshot Recovery

A default mount can hide other subvolumes. Inspect the top level (ID 5) of a single-device **filesystem** image, not a whole partitioned disk. [Btrfs tree-log replay](https://btrfs.readthedocs.io/en/stable/Administration.html) can occur even on a read-only mount. In an isolated Linux analysis environment with an unused mount point:

```bash
mkdir btrfs-top &&
sudo mount -t btrfs -o loop,ro,nologreplay,subvolid=5 working.img btrfs-top
# Only after a successful mount:
sudo btrfs subvolume list -a btrfs-top
sudo btrfs subvolume get-default btrfs-top
# For a listed path such as @backup:
sudo btrfs subvolume show btrfs-top/@backup
sudo umount btrfs-top
```

[`subvolume list`](https://btrfs.readthedocs.io/en/stable/btrfs-subvolume.html) takes a mounted path, not a raw loop device. Compare the candidate file under each listed path with the default view. Record subvolume ID, UUID, parent UUID and read-only flag; a name such as `@backup` establishes neither snapshot ancestry nor immutability. A snapshot retains only the state it captured; a nested subvolume needs its own coverage.

## FAT16 Free Space Data Recovery

**Pattern:** Data is hidden in the free (unallocated) clusters of a FAT16 filesystem. The mounted filesystem shows no suspicious files, but free clusters contain recoverable data.

```python
import struct

with open("disk.img", "rb") as f:
    # Read FAT16 boot sector
    f.seek(0)
    boot = f.read(512)
    bytes_per_sector = struct.unpack_from("<H", boot, 11)[0]
    sectors_per_cluster = boot[13]
    reserved_sectors = struct.unpack_from("<H", boot, 14)[0]
    num_fats = boot[16]
    sectors_per_fat = struct.unpack_from("<H", boot, 22)[0]
    root_entries = struct.unpack_from("<H", boot, 17)[0]

    cluster_size = bytes_per_sector * sectors_per_cluster
    fat_start = reserved_sectors * bytes_per_sector
    root_dir_start = fat_start + (num_fats * sectors_per_fat * bytes_per_sector)
    data_start = root_dir_start + (root_entries * 32)

    # Read FAT table
    f.seek(fat_start)
    fat = f.read(sectors_per_fat * bytes_per_sector)

    # Find free clusters (FAT entry == 0x0000)
    free_data = b""
    for cluster in range(2, len(fat) // 2):
        entry = struct.unpack_from("<H", fat, cluster * 2)[0]
        if entry == 0x0000:  # Free cluster
            offset = data_start + (cluster - 2) * cluster_size
            f.seek(offset)
            free_data += f.read(cluster_size)

    # Search for flag in free space
    if b"CTF{" in free_data:
        idx = free_data.index
        print(free_data[idx:idx+100])
```

**Key insight:** FAT16/FAT32 mark deleted file clusters as "free" (entry = 0x0000) but don't zero the data. Enumerating free clusters and reading their contents recovers deleted or hidden data. Tools like `foremost`, `scalpel`, or manual FAT parsing extract this data. Check the volume label for hints (e.g., "FREESPACE").

**When to recognize:** Artifact set provides a filesystem image. Mounting shows nothing useful, but `file` identifies it as FAT16/FAT32. Volume label or challenge description hints at "free space", "deleted", or "hidden in plain sight".

-

## FAT16 Deleted File Recovery via Sleuth Kit

**Pattern:** A file has been deleted from a FAT16 filesystem image. The file's data and cluster chain remain intact, but the directory entry's first byte is replaced with `0xE5` (the FAT deletion marker). Sleuth Kit's `fls` and `icat` recover the file by inode.

```bash
# Step 1: Identify the filesystem
file flash.img
# flash.img: DOS/MBR boot sector, code offset 0x3e+2,... FAT (16 bit)...

# Step 2: List all files including deleted ones (-d = deleted only, -r = recursive)
fls -r -d flash.img
# r/r * 4:    _lag.png    (first char replaced by FAT deletion marker)

# Step 3: Recover the deleted file by its inode number
icat flash.img 4 > recovered_flag.png

# Step 4: Verify recovery
file recovered_flag.png
# recovered_flag.png: PNG image data, 800 x 600, 8-bit/color RGBA
```

**Key insight:** FAT16/FAT32 deletion only marks the directory entry's first byte as `0xE5` and marks clusters as free in the FAT table, but the actual file data remains on disk until overwritten. The filename appears scrambled (e.g., `flag.png` becomes `_lag.png`), but `fls -d` lists deleted entries and `icat` extracts the full file by following the original cluster chain. This is more targeted than free space carving because it preserves the original file boundaries.

**When to recognize:** Artifact set provides a FAT filesystem image with a deleted file. The prompt wording or artifact context hints at deletion (`rm`, `deleted`, `removed`). Mount shows the file is missing, but `fls` reveals the deleted directory entry.

**Alternative approaches:**
- `foremost` / `scalpel` for carving without filesystem awareness
- `fatcat` for low-level FAT manipulation
- Manual hex editing: search for `0xE5` entries in directory clusters

-

## Ext2 Orphaned Inode Recovery via fsck

Distinguish an **allocated but unlinked** inode from one already freed by deletion. [`e2fsck`](https://man7.org/linux/man-pages/man8/e2fsck.8.html) can reconnect an unattached allocated inode; it is not a general undelete tool. Work on an unmounted ext2 filesystem image.

```bash
e2fsck -fn disk.img                  # diagnose without writing; 4 = errors left uncorrected
# Only if the report identifies an unattached inode, create a separate repair copy:
mkdir recovery && cp disk.img recovery/repair.img || exit 1
rc=0
e2fsck -fy recovery/repair.img || rc=$?  # modifies the copy; 1 = errors corrected
case "$rc" in 0|1) ;; *) exit "$rc" ;; esac
debugfs -R 'ls -l /lost+found' recovery/repair.img
# Substitute the actual directory entry from the listing:
debugfs -R 'dump /lost+found/#12 recovery/recovered.bin' recovery/repair.img
```

Inspect the full exit status and diagnostics; errors can combine as bit flags. Keep the original digest and repair log. Validate recovered bytes independently. A generated name is not the original path, and reconnected metadata does not prove complete file contents.

**Alternative tools:**
- `debugfs` — interactive ext2 exploration: `debugfs disk.img` then `lsdel` to list deleted inodes
- `extundelete` — automated ext3/ext4 recovery
- `icat` (Sleuth Kit) — extract file by inode number: `icat disk.img 13 > recovered`

-

## Corrupted ZIP Repair via Header Field Manipulation

ZIP archives with corrupted filename length fields can be repaired by hex-editing both the Local File Header and Central Directory Entry.

```python
# ZIP Local File Header format (at offset 0x04 from PK\x03\x04):
# Offset 26: filename length (2 bytes, little-endian)
# ZIP Central Directory Entry (at PK\x01\x02):
# Offset 28: filename length (2 bytes, little-endian)

# Fix: set both filename lengths to actual filename size
import struct
with open('broken.zip', 'rb') as f:
    data = bytearray(f.read())

# Find and fix Local File Header filename length
lfh = data.index(b'PK\x03\x04')
struct.pack_into('<H', data, lfh + 26, 8)  # set to 8 bytes

# Find and fix Central Directory filename length
cde = data.index(b'PK\x01\x02')
struct.pack_into('<H', data, cde + 28, 8)  # must match

# Write fixed bytes as filename
data[lfh+30:lfh+38] = b'flag.txt'

with open('fixed.zip', 'wb') as f:
    f.write(data)

# Alternative: brute-force deflate at candidate offsets
import zlib
with open('broken.zip', 'rb') as f:
    raw = f.read()
for offset in range(0x1E, 0x100):
    try:
        result = zlib.decompress(raw[offset:], -15)
        print(f"Offset {offset:#x}: {result}")
        break
    except zlib.error:
        continue
```

**Key insight:** ZIP filename length fields appear in both the Local File Header (offset 26) and Central Directory (offset 28). Both must match and reflect the actual filename. When these are corrupted to absurd values (e.g., 9001), the archive appears empty. As a fallback, brute-force raw deflate decompression at candidate data offsets.

**Detection:** ZIP file that `unzip -l` reports as empty or produces errors about invalid filename lengths. `hexdump` shows valid `PK\x03\x04` and `PK\x01\x02` signatures but unreasonable values in length fields.

-

## Recovering Deleted.git Repository from FAT Image

A FAT filesystem image with a deleted `.git` directory. Use TSK `fls -r` to list all files including deleted ones (marked with `*`). Extract deleted inodes with `icat`. Reconstruct the git object directory structure from the extracted files, then use `git fsck` and `git log` to recover commit history and flag.

```bash
# Step 1: List all files including deleted ones (* prefix = deleted)
fls -r disk.img | grep '\*'
# Example output:
# r/r * 5:.git/HEAD
# r/r * 6:.git/config
# r/r * 7:.git/objects/ab/cdef1234...

# Step 2: Extract deleted files by inode number
icat disk.img 5 > HEAD
icat disk.img 6 > config
# Repeat for all git object inodes

# Step 3: Rebuild.git directory structure
mkdir -p recovered/.git/objects/ab/
# Place each extracted object at its correct path

# Step 4: Recover commit history
cd recovered
git fsck -full        # Check object integrity, find dangling commits
git log -all          # Show all commits including unreferenced ones
git show <commit_hash> # Inspect specific commit for flag
```

**Key insight:** FAT marks deleted files by changing the first byte of the directory entry to `0xE5` but keeps cluster data intact until reused. TSK's `fls`/`icat` extracts deleted files by inode, making deletion forensically reversible. Git objects are content-addressed — once extracted, `git fsck` finds all reachable commits even without a valid HEAD reference.

-

## DNSSEC Key Recovery from Git Commit History

DNSSEC private signing keys committed to a git repository and later deleted remain permanently in the commit history. Recover the keys to set up a local BIND instance and forge DNSSEC-signed DNS responses.

```bash
# Step 1: Find commits that deleted key files
git log -all -diff-filter=D - '*.private' '*.key' 'Kexample.*.+*.+*.key'

# Step 2: Recover the deleted key files from the commit before deletion
git show <commit_hash>^:<path/to/Kzone.+005+12345.private> > recovered.private
git show <commit_hash>^:<path/to/Kzone.+005+12345.key> > recovered.key

# Alternative: search all commits for key material
git log -all -p - '*.private' | grep -A 20 'Private-key-format'

# Step 3: Verify key contents
cat recovered.private
# Private-key-format: v1.3
# Algorithm: 5 (RSASHA1)
#...

# Step 4: Use recovered keys to forge DNSSEC-signed responses
# Configure BIND with the recovered signing keys and sign the zone
dnssec-signzone -K /path/to/keys -o example.com zone.db
```

**Key insight:** Sensitive cryptographic key material in git history is permanently recoverable — `git log -diff-filter=D` finds all commits that deleted files, and `git show <commit>^:<path>` retrieves the file's state just before deletion. DNSSEC private keys enable forging any DNS record for the zone, allowing DNS cache poisoning or redirecting traffic to attacker-controlled servers.

-

## XZ Stream Header Repair via CRC32 Reconstruction

**Pattern:** The file has a valid XZ stream footer but the stream header has been overwritten (commonly with `PK\x03\x04` to make it look like a ZIP). Rebuild the 12-byte XZ header from the format spec: magic `FD 37 7A 58 5A 00`, two bytes of stream flags, and a 4-byte little-endian CRC32 of those flags. Prepend the reconstructed header to the rest of the file and `xz -d` decompresses cleanly.

```bash
# 1. Confirm the footer — XZ stream footer magic is "YZ" at the end.
xxd broken.xz | tail -1
# 00002ff0: 00 00 01 59 5A...YZ

# 2. Read stream_flags from the footer (byte at offset -6 from EOF)
STREAM_FLAGS=$(xxd -p -s -6 -l 2 broken.xz)
# e.g. 00 04  → CHECK_CRC64

# 3. Compute CRC32 of the 2 flag bytes (little-endian output)
CRC=$(python3 -c "import binascii; print(binascii.crc32(bytes.fromhex('$STREAM_FLAGS')).to_bytes(4,'little').hex())")

# 4. Rebuild the header and replace the first 12 bytes
printf '\xFD7zXZ\x00' > newhdr.bin
printf '%s' "$STREAM_FLAGS" | xxd -r -p >> newhdr.bin
printf '%s' "$CRC"          | xxd -r -p >> newhdr.bin
dd if=newhdr.bin of=broken.xz bs=1 count=12 conv=notrunc

# 5. Decompress
xz -d broken.xz
```

**Key insight:** XZ streams are defined by a fixed 12-byte header and a 12-byte footer that both include the same `stream_flags` byte — when the header is damaged you can copy the flags out of the still-intact footer and recompute the header CRC32 locally. The same header-reconstruction trick works for any format where the checksum input is small enough to brute-force or derive from the footer: GZIP (trailing `isize`/`crc32`), ZIP (central directory before the local file header), and zstd (frame header with skip-frames). When the challenge hands you a blob whose magic bytes belong to the wrong format, check the **last few bytes** for the real footer signature before trying to salvage the header.

-

## ZipCrypto Known-Plaintext Cracking via bkcrack

**Pattern:** ZipCrypto (the legacy PKZIP stream cipher, not AES-256) falls to known-plaintext attacks when you have at least 12 bytes of known plaintext for an encrypted file. `pkcrack` is the classic tool but often fails on modern archives; `bkcrack` (https://github.com/kimci86/bkcrack) handles edge cases with partial headers.

```bash
# Extract any unencrypted neighbour and its encrypted version
unzip secret.zip unencrypted_known.txt
bkcrack -C secret.zip -c target.txt -p unencrypted_known.txt -P known.zip
# Decrypt the whole archive with the recovered internal state
bkcrack -C secret.zip -k <k0> <k1> <k2> -d target_decrypted.bin
```

**Key insight:** ZIP headers often include well-known constants (PNG/JPEG magic, empty `README.txt`, `.gitignore`). Any encrypted ZIP that also ships an unencrypted reference file — or where you can guess 12+ bytes of header — falls immediately to `bkcrack`. Swap to it when `pkcrack` throws.

-

## SQLite Serial-Type Byte Forensics

**Pattern:** Two near-identical SQLite files differ only in selected bytes. SQLite records encode each column with a "serial type" varint that both describes the type and carries the length (types ≥13 mean strings, length `(type - 13) / 2`). Walk the records, locate the changed serial-type bytes between versions, and read the adjacent text payload to recover hidden characters.

```python
def extract_hidden(path):
    with open(path, 'rb') as f: db = f.read()
    offsets = [0x892, 0xBA5, 0xE13]   # diff the two files first
    return bytes(db[off] for off in offsets)
```

**Key insight:** SQLite's varint serial-type scheme stores metadata *inline* with the payload, so an attacker who can flip one varint changes the interpretation of the next N bytes. Diff two versions byte-by-byte, cluster the diffs by record, and decode each varint to locate hidden text fields.

-

## Recursive Binwalk Chain PNG->PDF->DOCX->PNG->Base64

**Pattern:** One carrier file hides a chain of embedded documents — PNG with a PDF appended, the PDF embeds a DOCX (which is a ZIP), the DOCX embeds another PNG, and that PNG has Base64 appended after the IEND/EOF. Each layer changes container format to evade naive string searches.

```bash
# Layer 1-2: carve everything out of the outer PNG (pulls PDF, ZIP streams, etc.)
binwalk -dd=".*" art.png
cd _art.png.extracted
file *                      # identify the Microsoft Word 2007+ blob

# Layer 3: DOCX is a ZIP archive
unzip 34591D -d docx/        # hex offset from binwalk becomes the filename
ls docx/word/media/          # image1.png is the next-layer carrier

# Layer 4: recurse binwalk into the inner PNG to pull an embedded PDF
binwalk -dd=".*" docx/word/media/image1.png

# Layer 5: check for data appended after %%EOF of the inner PDF
strings _image1.png.extracted/*.pdf | tail -n 10
# -> ZmxhZ3tQMGxZdEByX0QwX3kwdV9HM3RfSXRfTjB3P30K
echo 'ZmxhZ3tQMGxZdEByX0QwX3kwdV9HM3RfSXRfTjB3P30K' | base64 -d
```

**Key insight:** When `grep flag` on the outermost file fails, assume each extracted file is itself a carrier. DOCX/XLSX/PPTX/APK/JAR are all ZIPs, so `unzip` works directly. PDFs commonly carry data *after* the final `%%EOF`, so always `strings | tail` or seek past the trailer. `binwalk -dd=".*"` writes every signature hit to disk so you can recurse with minimal typing.

-

## Regex-Password Nested Zip Chain with exrex

**Pattern:** Outer zip contains a `hint.txt` (regex) and `archive.zip`; the regex enumerates the password set for the inner zip. Each extracted zip produces the next regex hint. Chain is deep (1000+ layers) so it must be scripted. `exrex.generate(regex)` materialises every string matching a regex, which is perfect for constrained password spaces.

```python
import exrex, zipfile, os

hint = r'^  7  y  RU[A-Z]KKx2 R4\d[a-z]B  N$'
archive = 'RegularZips.zip'

for i in range(10000):
    candidates = list(exrex.generate(hint))
    out_dir = f'layer{i}'
    os.makedirs(out_dir, exist_ok=True)
    with zipfile.ZipFile(archive) as zf:
        for pw in candidates:
            try:
                zf.extractall(out_dir, pwd=pw.encode())
                print(f'[{i}] pw={pw}')
                break
            except Exception:
                continue
        else:
            raise RuntimeError(f'no password matched regex at layer {i}')
    with open(os.path.join(out_dir, 'hint.txt')) as f:
        hint = f.read().strip()
    archive = os.path.join(out_dir, 'archive.zip')
    if not os.path.exists(archive):
        print('FLAG IN', out_dir)
        break
```

**Key insight:** When a zip's password is described by a regex, don't brute ASCII — use `exrex` to enumerate only matching strings (often just a handful of candidates per layer). Automate the extract-read-hint-repeat cycle; 1000 layers finish in seconds because the search space per layer is tiny.

-

## See Also

- [disk-memory-and-vm-triage.md](disk-memory-and-vm-triage.md) - Core disk/memory forensics (Volatility, disk image analysis, VM/OVA/VMDK, VMware snapshots, coredumps, KAPE triage, PowerShell ransomware, Android/Docker/cloud forensics, BSON reconstruction, TrueCrypt/VeraCrypt mounting)
- [advanced-disk-and-memory.md](advanced-disk-and-memory.md) - Advanced disk and memory techniques
