#!/usr/bin/env bash
# Boot the newest ISO in QEMU with GPU acceleration (Hyprland needs it).
#   ./run-vm.sh          UEFI boot (needs edk2-ovmf)
#   ./run-vm.sh bios     BIOS boot
# Needs: qemu-desktop (or qemu-full); KVM for reasonable speed.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
iso="$(ls -t "$here"/out/reaperos-*.iso 2>/dev/null | head -n1 || true)"
[[ -n "$iso" ]] || { echo "No ISO in out/. Run ./build.sh all first." >&2; exit 1; }
firmware=()
if [[ "${1:-uefi}" != bios ]]; then
    ovmf=/usr/share/edk2/x64/OVMF.4m.fd
    [[ -f $ovmf ]] || { echo "Install edk2-ovmf for UEFI boot, or run './run-vm.sh bios'." >&2; exit 1; }
    firmware=(-drive "if=pflash,format=raw,readonly=on,file=$ovmf")
fi
exec qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 4G \
    -device virtio-vga-gl -display gtk,gl=on \
    -device virtio-net-pci,netdev=n0 -netdev user,id=n0 \
    -audiodev pipewire,id=snd0 -device ich9-intel-hda -device hda-output,audiodev=snd0 \
    "${firmware[@]}" -cdrom "$iso" -boot d
