"""The disk layout for "use the whole disk": archinstall's disk_config as JSON.

  python3 disk.py /dev/nvme0n1 > disk.json        size read from the device
  python3 disk.py /dev/vda --mib 30720 > disk.json   size given (tests)

The disk is wiped and gets two partitions:
  1  1 GiB  FAT32  /boot   kernels and the boot menu
  2  rest   Btrfs, zstd-compressed, with subvolumes
       @ /   @home /home   @log /var/log   @pkg /var/cache/pacman/pkg
       @snapshots /.snapshots
     so a snapshot of @ before an update holds the system and nothing else:
     your files, logs and the package cache are left out of it.
"""
import json
import subprocess
import sys
import uuid

ESP_MIB = 1024
START_MIB = 1
TAIL_MIB = 1          # GPT keeps a copy of its table at the end of the disk
MIN_MIB = 20 * 1024   # smaller than this and the install won't fit with room to spare

SUBVOLUMES = [
    ("@", "/"),
    ("@home", "/home"),
    ("@log", "/var/log"),
    ("@pkg", "/var/cache/pacman/pkg"),
    ("@snapshots", "/.snapshots"),
]


def size(unit, value, sector=512):
    return {"sector_size": {"unit": "B", "value": sector}, "unit": unit, "value": value}


def part(flags, fs, mnt, start, length, sector, btrfs=(), options=()):
    return {"btrfs": [{"name": n, "mountpoint": m} for n, m in btrfs], "dev_path": None,
            "flags": flags, "fs_type": fs, "mount_options": list(options), "mountpoint": mnt,
            "obj_id": str(uuid.uuid4()), "start": size("MiB", start, sector),
            "size": size("MiB", length, sector), "status": "create", "type": "primary"}


def layout(device, total_mib, sector=512):
    if total_mib < MIN_MIB:
        raise SystemExit(f"{device} is {total_mib} MiB; Reaper OS needs at least {MIN_MIB} MiB.")
    root_start = START_MIB + ESP_MIB
    root_len = total_mib - root_start - TAIL_MIB
    return {"disk_config": {"config_type": "default_layout", "device_modifications": [{
        "device": device, "wipe": True, "partitions": [
            part(["boot", "esp"], "fat32", "/boot", START_MIB, ESP_MIB, sector),
            part([], "btrfs", None, root_start, root_len, sector,
                 btrfs=SUBVOLUMES, options=["compress=zstd", "noatime"]),
        ]}]}}


def probe(device):
    out = subprocess.run(["lsblk", "-bdno", "SIZE,LOG-SEC", device], check=True,
                         capture_output=True, text=True).stdout.split()
    return int(out[0]) // (1024 * 1024), int(out[1])


def main(argv):
    device = argv[1]
    if "--mib" in argv:
        total, sector = int(argv[argv.index("--mib") + 1]), 512
    else:
        total, sector = probe(device)
    print(json.dumps(layout(device, total, sector), indent=2))


if __name__ == "__main__":
    main(sys.argv)
