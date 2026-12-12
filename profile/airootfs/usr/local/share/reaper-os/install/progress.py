"""Read archinstall's output and say where the install is, for the installer window.

  archinstall ... 2>&1 | python3 progress.py COMMANDS

Every line is passed on as it came, and when the install moves to a new stage
a line like "@@ phase 3" comes first. COMMANDS is how many custom commands the
plan runs (your packs and the Reaper settings), so that stage counts "@@ picks 4 9".
The stages, in the order archinstall does them:
  0 the disk   1 the base system   2 the boot menu   3 your account
  4 the desktop   5 your picks   6 finishing
"""
import re
import sys

PHASES = [
    (0, re.compile(r"Wiping partitions|Creating partitions|Creating subvolumes|Delete existing partition")),
    (1, re.compile(r"Installing packages: .*'base'")),
    (2, re.compile(r"Adding bootloader")),
    (3, re.compile(r"Creating user")),
    (4, re.compile(r"Installing packages: .*reaper-os-desktop")),
    (5, re.compile(r"Executing custom command")),
    (6, re.compile(r"Updating .*fstab")),
]
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")


def main():
    total = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    phase, picks = -1, 0
    for raw in sys.stdin:
        line = ANSI.sub("", raw.rstrip("\n")).replace("\r", "")
        for n, rx in PHASES:
            if n > phase and rx.search(line):
                phase = n
                print(f"@@ phase {n}", flush=True)
                break
        if phase == 5 and PHASES[5][1].search(line):
            picks += 1
            print(f"@@ picks {picks} {max(total, picks)}", flush=True)
        if line.strip():
            print(line, flush=True)


if __name__ == "__main__":
    main()
