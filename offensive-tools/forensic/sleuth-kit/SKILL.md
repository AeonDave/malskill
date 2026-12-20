---
name: sleuth-kit
description: "CLI file-system forensics toolkit for analyzing disk images (.dd/.img/.E01/.vmdk)."
license: IPL-1.0
compatibility: "Linux/macOS/Windows; sleuthkit.org."
metadata:
  author: AeonDave
  version: "2.0"
---

# The Sleuth Kit (TSK)

Scriptable CLI disk forensics — partitions, file systems, deleted file recovery, timeline generation.

## Installation

```bash
# Debian/Ubuntu/Kali
sudo apt install sleuthkit

# macOS
brew install sleuthkit

# Verify
mmls --version
```

---

## Core Commands Overview

| Command | Purpose |
|---------|---------|
| `mmls` | List partitions / volume layout |
| `fsstat` | File system metadata and geometry |
| `fls` | List files and directories (including deleted) |
| `istat` | Inode metadata for a specific file |
| `icat` | Extract file content by inode number |
| `ils` | List inodes |
| `blkcat` | Dump raw data blocks |
| `blkls` | List unallocated blocks |
| `blkstat` | Stats on a specific block |
| `tsk_recover` | Bulk recover deleted files |
| `tsk_gettimes` | Extract MACB timestamps |
| `mactime` | Build timeline from bodyfile |
| `img_stat` | Image format info |
| `sigfind` | Find block signatures (file carving assist) |

---

## Step 1: Partition Layout

```bash
# Show partition table (works on .dd, .img, .E01, .vmdk, .raw)
mmls disk.img

# Example output:
# Slot    Start        End          Length       Description
# 000:  Meta        0000000000   0000000000   0000000001   Safety Table
# 002:  000:000     0000002048   0001026047   0001024000   Linux (0x83)

# Note the 'Start' sector for each partition — needed for offset calculations
```

Read the sector unit from `mmls` and verify it against acquisition metadata. Examples below assume a whole disk, start sector 2048 and 512-byte logical sectors. For other geometries use [offset calculation](references/disk-timeline-workflow.md#offset-calculation).

---

## Step 2: File System Info

```bash
# Inspect file system (use offset from mmls)
fsstat -o 2048 disk.img

# Key output fields:
#   File System Type: ext4 / NTFS / FAT32
#   Last Mount Point: /
#   Block Size: 4096
```

---

## Step 3: List Files (including deleted)

```bash
# List all files recursively with inode numbers
fls -r -o 2048 disk.img

# Filter directory entries by allocation status, not the position of an asterisk
fls -r -d -o 2048 disk.img    # deleted names
fls -r -u -o 2048 disk.img    # undeleted names

# Show full paths (useful for bodyfile generation)
fls -r -p -o 2048 disk.img

# Filter for specific names
fls -r -o 2048 disk.img | grep -i "flag\|secret\|password\|\.txt\|\.docx"

# List directory only (no recursion)
fls -o 2048 disk.img 2   # inode 2 = root on ext

# NTFS: list specific directory inode
fls -o 2048 disk.img 5   # inode 5 = root on NTFS
```

**Output format:**
```
r/r 12:  filename.txt       (r = regular file, allocated)
r/r * 13: deleted.txt       (* = deleted, may be recoverable)
d/d 14:  dirname/           (d = directory)
```

---

## Step 4: Extract Files by Inode

```bash
# Extract file content using inode number
icat -o 2048 disk.img 12 > recovered_file.txt

# Attempt recovery; verify against the metadata because the inode may have been reused
icat -r -o 2048 disk.img 13 > deleted_recovered.txt

# View content inline
icat -o 2048 disk.img 12 | strings -n 6

# Detect file type
icat -o 2048 disk.img 12 | file -

# Dump binary safely
icat -o 2048 disk.img 12 | xxd | head -20
```

---

## Step 5: Inode Metadata

```bash
# Show full metadata for an inode (timestamps, size, blocks used)
istat -o 2048 disk.img 12

# MACB timestamps from istat:
#   Modified: file content last changed
#   Accessed: file last read
#   Changed:  metadata last changed (inode)
#   Born:     file creation time (if supported)
```

---

## Step 6: Bulk File Recovery

```bash
# Use fresh destinations outside the image. Recovery modes are not guarantees.
tsk_recover -o 2048 disk.img deleted/       # unallocated only
tsk_recover -a -o 2048 disk.img allocated/  # allocated only
tsk_recover -e -o 2048 disk.img both/       # both
```

---

## Step 7: Timeline Generation

```bash
fls -r -m /disk -o 2048 disk.img > bodyfile.txt &&
TZ=UTC mactime -d -y -b bodyfile.txt > timeline.csv
```

`fls` walks reachable directory entries, not every inode. Preserve the source bodyfile. Use [timeline normalization](references/disk-timeline-workflow.md#timeline-timezone-normalization) for date ranges and multiple sources.

```bash
# Quick timeline in time order (ISO dates, UTC), then cluster creation/modification bursts on a date of interest
fls -r -m /disk -o 2048 disk.img > bodyfile.txt &&
TZ=UTC mactime -y -b bodyfile.txt > timeline.txt
grep "2024-03-15" timeline.txt
```

**Bodyfile format (mactime compatible):**
```
MD5|name|inode|mode_as_string|UID|GID|size|atime|mtime|ctime|crtime
```

---

## NTFS-Specific Tricks

```bash
# Resolve the named $DATA attribute, not just its MFT record.
fls -r -p -o 2048 disk.img > ntfs-names.txt
# Example only: fls reports 49-128-5 for multiple.txt:NEW
istat -o 2048 disk.img 49
icat -o 2048 disk.img 49-128-5 > ads_content.bin

# Include allocated and unallocated metadata records
ils -e -o 2048 disk.img | head -20

# Extract $MFT directly
icat -o 2048 disk.img 0 > MFT.raw   # inode 0 = $MFT on NTFS
```

---

## Searching Raw Blocks

```bash
# Find string pattern in unallocated space
blkls -o 2048 disk.img | strings | grep -i flag

# Find pattern in all blocks (allocated + unallocated)
blkls -e -o 2048 disk.img | strings | grep -i "password\|key\|flag"

# Find file magic bytes (e.g., PNG: 89504E47)
sigfind -b 512 89504E47 disk.img

# Dump specific block for inspection
blkcat -o 2048 disk.img 1234 | xxd | head -30
```

---

## Common Challenge Workflows

### Find flag in disk image

```bash
# 1. Check partitions
mmls disk.img

# 2. List all files (including deleted)
fls -r -o 2048 disk.img | grep -i "flag\|\.txt\|secret"

# 3. Extract by inode
icat -o 2048 disk.img <INODE> > flag.txt
cat flag.txt
```

### Recover deleted file

```bash
# 1. List deleted files
fls -r -d -o 2048 disk.img

# 2. Note inode (e.g., "r/r * 42: deleted_secret.txt")
icat -o 2048 disk.img 42 > recovered.txt

# OR attempt bulk recovery from unallocated metadata
tsk_recover -o 2048 disk.img recovered/
ls -la recovered/
```

### Find hidden file in unallocated space

```bash
# Scan block boundaries in the entire input; a match alone says nothing about allocation
sigfind -b 512 FFD8FF disk.img   # JPEG
sigfind -b 512 89504E47 disk.img  # PNG
sigfind -b 512 504B0304 disk.img  # ZIP

# Find strings in unallocated
blkls -o 2048 disk.img | strings -n 8 | grep -iE "flag|CTF|secret|pass"
```

### Multiple partition image

```bash
# Get all partitions
mmls disk.img
# Analyze each non-meta partition
fsstat -o 2048 disk.img    # partition 1
fsstat -o 1026048 disk.img  # partition 2
fls -r -o 2048 disk.img
fls -r -o 1026048 disk.img
```

---

## Integration

| Tool | Use case |
|------|---------|
| `autopsy` | GUI front-end over TSK for visual investigation |
| `volatility3` | Memory analysis after disk artifacts identified |
| `file` / `xxd` | Identify and inspect extracted files |
| `binwalk` | Carve embedded files from extracted binaries |
| `foremost` / `scalpel` | File carving from raw image blocks |
| `strings` | Quick scan of extracted file content |

## Resources

| File | When to load |
|------|--------------|
| [references/disk-timeline-workflow.md](references/disk-timeline-workflow.md) | Load for sector units, NTFS named streams, carving and multi-source timelines |
