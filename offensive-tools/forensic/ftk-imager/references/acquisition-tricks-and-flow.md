# FTK Imager — Deep Reference

## E01 Multi-Segment Image Handling

E01 images may be split into multiple segments (`image.E01`, `image.E02`, `image.E03`, ...).

```bash
# FTK Imager GUI: open only the first segment (.E01) — auto-detects rest

# CLI: point to first segment
ftkimager image.E01 --verify   # handles segments automatically

# ewf-tools (Linux): open first segment only
sudo ewfmount image.E01 /mnt/ewf/
ls /mnt/ewf/   # single ewf1 virtual device, segments merged transparently

# List segment info
ewfinfo image.E01    # shows segment count, hash, acquisition details

# Export decoded media to a fresh destination prefix, not necessarily a single file
ewfexport -u -f raw -t output image.E01
```

---

Check the [export segment size](https://manpages.debian.org/trixie/ewf-tools/ewfexport.1.en.html) and inspect the resulting files. The number of EWF segments does not determine the number of raw output segments. A missing input segment is an acquisition gap, not an empty extent.

## ewf-tools Reference

```bash
sudo apt install libewf-dev ewf-tools

# Mount E01 as virtual device
sudo ewfmount image.E01 /mnt/ewf/
# Use /mnt/ewf/ewf1 like a disk device

# Info (metadata, case notes, hash)
ewfinfo image.E01

# Verify integrity
ewfverify image.E01

# Export to different format
ewfexport image.E01 -t output -f raw          # → raw dd
ewfexport image.E01 -t output -f ewf          # → new E01
ewfexport image.E01 -t output -f smart        # → Smart/s01

# Acquire from dd → E01
ewfacquire -t output_case disk.dd
```

---

## Encrypted Disk Handling

### BitLocker

```bash
# Detect BitLocker
fsstat -o 2048 disk.img | grep -i "bitlocker\|FVE"
# A partition type alone does not identify volume encryption.

# Mount with password (Linux)
sudo apt install dislocker
dislocker -V disk.img -u "PASSWORD" -- /mnt/bitlocker/
sudo mount -o loop,ro /mnt/bitlocker/dislocker-file /mnt/cleartext/

# Mount with recovery key
dislocker -V disk.img -p "000000-000000-000000-000000-000000-000000-000000-000000" -- /mnt/bitlocker/

# Get recovery key from AD or TPM dump (DPAPI context)
# Windows: manage-bde -protectors C: -get
```

### VeraCrypt / TrueCrypt

```bash
# Open container
veracrypt --text --mount container.bin /mnt/tc --password "PASSWORD"
# Browse /mnt/tc/

# Dismount
veracrypt --text --dismount /mnt/tc
```

### LUKS (Linux)

```bash
file disk.img   # "LUKS encrypted file, ver 1"

# Open with password
sudo cryptsetup open disk.img luks_vol --type luks
sudo mount /dev/mapper/luks_vol /mnt/luks

# Or with keyfile
sudo cryptsetup open disk.img luks_vol --type luks --key-file keyfile.key
```

---

## Memory Acquisition Tools Reference

| Tool | Platform | Notes |
|------|---------|-------|
| **FTK Imager** | Windows GUI + CLI | `\\.\PHYSICALMEMORY` target |
| **winpmem** | Windows CLI | Open source, raw or WinPmem format |
| **DumpIt** | Windows CLI | Single binary, simple usage |
| **avml** | Linux | Open source, LiME-compatible output |
| **LiME** | Linux kernel module | Most complete, requires compilation |
| **osxpmem** | macOS | macOS memory acquisition |

```bash
# winpmem (Windows)
winpmem_mini_x64.exe memdump.raw

# avml (Linux, no kernel module needed)
sudo avml memdump.raw

# LiME (Linux kernel module)
git clone https://github.com/504ensicsLabs/LiME
cd LiME/src && make
sudo insmod lime-*.ko "path=/tmp/memdump.lime format=lime"
# Output: /tmp/memdump.lime → feed to Volatility3 with linux.* plugins
```

---

## Image Format Conversion Reference

For raw input use `ewfacquire`; for EWF input use `ewfexport` as above. Before converting a virtual disk, identify its actual format and required parent images. A differencing disk alone may not represent the captured state. Keep the chain immutable and name the selected snapshot.

```bash
# qemu-img (universal converter)
sudo apt install qemu-utils
qemu-img convert -O raw source.vmdk output.dd
qemu-img convert -O raw source.vhd output.dd
qemu-img info source.vmdk   # inspect before converting
```

---

## Mounting Images on Linux (No FTK)

```bash
# Example only: a 24576-sector ext4 partition at LBA 2048 on 512-byte logical sectors.
# Confirm the units, start and length on the selected image first.
mmls -b 512 disk.dd
mkdir image-ro || exit 1
loop=$(sudo losetup --find --show --read-only --offset "$((2048*512))" \
    --sizelimit "$((24576*512))" disk.dd) || exit 1
if ! sudo mount -t ext4 -o ro,noload "$loop" image-ro; then
    sudo losetup -d "$loop"
    exit 1
fi
# After inspection, unmount before detaching the exact mapping.
sudo umount image-ro && sudo losetup -d "$loop"
```

Virtual disks (VMDK, VHD/VHDX, qcow2): expose the partitions read-only through qemu-nbd, or convert a working copy with `qemu-img convert -O raw` first.

```bash
sudo modprobe nbd max_part=16
sudo qemu-nbd --read-only -c /dev/nbd0 disk.vmdk
ls /dev/nbd0p*            # partition nodes appear for the guest's partition table
sudo mount -o ro /dev/nbd0p1 /mnt/vmdk
# After inspection: unmount, then disconnect
sudo umount /mnt/vmdk && sudo qemu-nbd -d /dev/nbd0
```

Prefer an offline parser. With EWF, use the decoded media file exposed by `ewfmount` instead of `disk.dd`; unmount that outer FUSE view last. Skip the partition offset for a filesystem-only image. [Read-only loop mapping](https://man7.org/linux/man-pages/man8/losetup.8.html) and [ext4 journal suppression](https://docs.kernel.org/admin-guide/ext4.html) solve different problems. A dirty filesystem without replay can present an inconsistent state. Other filesystems need their own recovery options.

## Hash Verification Chain

1. Preserve the acquisition record: device identity, byte range, expected length, read errors, fill policy, algorithm and acquisition digest. Compare a separate readback of that same range, not a hash of the EWF container against a raw-media hash.
2. Run `ewfverify image.E01` on the complete segment set. Record any stored digest comparison and verification errors. Preserve separate hashes of the individual container files for transfer checks.
3. For an acquired raw file, `sha256sum disk.dd > disk.dd.sha256` records a baseline; `sha256sum -c disk.dd.sha256` later checks it. A sidecar first generated after a truncated copy would still pass. Without an independent expected value, report only fixity since hashing, not source equality.

## Triage vs. Full Image Decision

| Situation | Approach |
|-----------|---------|
| Full analysis needed | Full physical image (dd or E01) |
| Time-constrained, specific artifact | Logical collection (FTK Imager → Export Files) |
| Live malware present | RAM first, then disk |
| Cloud/remote system | Agent-based acquisition (WinPmem, avml) |
| VM environment | Suspend VM → copy .vmem/.vmdk directly |
| Encrypted disk + known key | Decrypt → image decrypted volume |
