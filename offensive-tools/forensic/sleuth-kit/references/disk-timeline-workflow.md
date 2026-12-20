# Sleuth Kit — Deep Reference

## Offset Calculation

Use `-o` for the partition start in **sectors** and `-b` for bytes per device sector. Establish the latter from acquisition metadata before parsing the partition table. Filesystem block size is a separate quantity. An image of just the filesystem normally starts at offset zero.

```bash
mmls -b 512 disk.img
# Example: Units are in 512-byte sectors; Start = 0000002048.
fsstat -b 512 -o 2048 disk.img
fls -b 512 -o 2048 disk.img
```

For byte-oriented tools multiply the start by the logical sector size (2048 × 512 = 1048576). Parse zero-padded starts as decimal, not shell octal. Confirm the selected filesystem type, expected volume size and root entries before extracting.

## File System Type Reference

| FS type | fsstat output | Notes |
|---------|---------------|-------|
| NTFS | `File System Type: NTFS` | Windows; use inode 0 for $MFT |
| ext4 | `File System Type: Ext4` | Linux; root inode = 2 |
| FAT32 | `File System Type: FAT32` | USB/SD; no inode concept |
| exFAT | `File System Type: exFAT` | Large USB |
| HFS+ | `File System Type: HFS+` | macOS |
| APFS | Check `fls -f list` for build support | Distinguish the container, selected volume and snapshot |

```bash
# Check FS type
fsstat -o 2048 disk.img | head -3
```

---

## ext4 Journal Recovery

```bash
# Check for an internal journal before using the reported inode (8 here).
fsstat -o 2048 disk.img
istat -o 2048 disk.img 8
icat -o 2048 disk.img 8 > journal.raw
```

Journal metadata can describe earlier filesystem states without containing file contents. For tools that expect an ext filesystem, pass a partition image, not the surrounding disk. Define recovery windows from evidence timestamps rather than the analyst's current time. Write recovered files elsewhere.

[`ext4magic`](https://manpages.debian.org/trixie/ext4magic/ext4magic.8.en.html) reads the journal to recover deleted ext3/4 files by time window (`-a` after, `-b` before, epoch seconds), with `-r` for deleted files and `-R` for the whole directory tree:

```bash
# Files deleted after a recorded event on a partition image (not the whole disk)
ext4magic -r -d recovered/ -a "$(date -d '2024-03-15 08:00' +%s)" partition.img
# Names and inodes first, then a filtered recovery
ext4magic -L partition.img | head
ext4magic -r -d recovered/ -f 'report' partition.img
```

## FAT32/exFAT Specifics

Use `fls -r -d -p -o 2048 fat_disk.img` to enumerate deleted names. FAT metadata addresses in TSK are derived from directory entry locations, not file data cluster numbers. The legacy FAT deleted-name marker is not a general exFAT rule. Check for reuse and fragmentation before treating recovered bytes as a complete file. Where metadata is gone, carve by signature into a fresh directory:

```bash
foremost -i fat_disk.img -o carved_output/
photorec fat_disk.img        # interactive; writes to a chosen directory
```

## NTFS Deep Dive

```bash
# $MFT — master file table (inode 0)
icat -o 2048 disk.img 0 > MFT.raw
# Parse with python-ntfs or mftdump.py

# $Bitmap — track allocated/unallocated blocks
icat -o 2048 disk.img 6 > bitmap.raw

# $LogFile — NTFS transaction journal (recent changes even after deletion)
icat -o 2048 disk.img 2 > logfile.raw

# Resolve the $J stream of $Extend/$UsnJrnl on this volume.
fls -r -p -o 2048 disk.img > ntfs-names.txt
grep -F '$UsnJrnl:$J' ntfs-names.txt
# Use the complete metadata address from that fls line (record-type-id) with icat, then parse the $USNJRNL
icat -o 2048 disk.img <inode-type-id> > usnjrnl.j

# $Recycle.Bin
fls -r -o 2048 disk.img | grep -i "recycle\|\$R\|\$I"
```

---

TSK [metadata addresses](https://wiki.sleuthkit.org/Metadata-Address/) identify a named NTFS stream by record, attribute type and attribute ID. For `49-128-5`, use `icat -o 2048 disk.img 49-128-5`. Record 2 is `$LogFile`, not `$UsnJrnl`; `icat -s` includes slack, not a named stream. A sparse `$J` stream can have a large logical size; omitting holes changes offsets.

## File Carving Integration

Use carving when metadata is missing but the underlying bytes may remain. Overwritten bytes are not recoverable by signature matching. Preserve the source offset and verify structure and completeness, especially for fragmented files. Use a separate output directory per run.

```bash
# foremost (by file type)
sudo apt install foremost
foremost -i disk.img -o carve_output/ -c /etc/foremost.conf

# Carve specific types only
foremost -t jpg,png,zip,pdf -i disk.img -o carve_output/

# scalpel (faster, configurable)
sudo apt install scalpel
scalpel disk.img -o scalpel_output/

# photorec (GUI/CLI, many file types)
sudo apt install testdisk   # includes photorec
photorec disk.img           # interactive

# binwalk (firmware/embedded images)
binwalk -e disk.img -C binwalk_output/
```

---

## Timeline: Timezone Normalization

```bash
# Use distinct source prefixes in the bodyfile name column and newline-terminated records.
cat disk.body memory.body > combined.body &&
TZ=UTC mactime -d -y -b combined.body > timeline.csv

# Date range in the same rendering environment; inspect events at both boundaries.
TZ=UTC mactime -d -y -b combined.body 2024-01-01..2025-01-01 > window.csv
```

`-d` selects CSV; `-y` selects ISO dates. Repeated `-b` does not merge files in TSK 4.12.1. Check that a known record from **each** source appears in the unfiltered output. Retain the original epoch fields and MACB semantics. Rendering in UTC cannot fix source clock drift or an incorrectly interpreted local filesystem time.

## E01 Image Support

```bash
# ewf-tools for E01 on Linux
sudo apt install libewf-dev ewf-tools

# Mount E01 to use with TSK
sudo ewfmount image.E01 /mnt/ewf/
# Now use /mnt/ewf/ewf1 as disk image
mmls /mnt/ewf/ewf1
fls -r -o 2048 /mnt/ewf/ewf1

# Convert E01 → raw dd (for tool compatibility)
ewfexport -u -t output -f raw image.E01
# Inspect the actual output segments and compare the logical byte count before use.

# Verify E01 integrity
ewfverify image.E01
```

---

## Encrypted Volume Detection

```bash
# Detect BitLocker (NTFS + BitLocker header)
fsstat -o 2048 disk.img | grep -i "BitLocker\|FVE"
mmls disk.img   # look for partition type 0x27 (recovery) or unusual sizes

# VeraCrypt containers
file suspected_container.bin   # "data" or encrypted blob
# Attempt with known password:
veracrypt --text --mount suspected_container.bin /mnt/tc --password "password"

# LUKS (Linux encryption)
file disk.img   # "LUKS encrypted file"
cryptsetup open disk.img unlocked_vol --type luks --key-file keyfile
mount /dev/mapper/unlocked_vol /mnt/luks
```

---

## Quick Reference: Common Inodes

| NTFS Inode | Object |
|-----------|--------|
| 0 | `$MFT` — master file table |
| 1 | `$MFTMirr` — MFT backup |
| 2 | `$LogFile` — NTFS transaction log |
| 5 | `.` root directory |
| 6 | `$Bitmap` — allocation bitmap |
| 8 | `$BadClus` — bad cluster list |
| 9 | `$Secure` — security descriptors |
| 10 | `$UpCase` — uppercase table |

| ext2/3/4 Inode | Object |
|---------------|--------|
| 1 | bad blocks |
| 2 | root directory |
| 8 | conventional internal journal; confirm with `fsstat` |
| 11 | common first non-reserved inode; check the superblock |
