#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="reaperos"
iso_label="REAPEROS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Reaper OS"
iso_application="Reaper OS 0.3 Lanternwake live medium"
iso_version="0.3-lanternwake-$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
# xz with the x86 filter packs the live system about a tenth smaller than zstd.
airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
kernel_params_aarch64="clk_ignore_unused pd_ignore_unused arm64.nopauth"
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/usr/local/bin/choose-mirror"]="0:0:755"
  ["/usr/local/bin/livecd-sound"]="0:0:755"
  ["/etc/sudoers.d/10-reaper-live"]="0:0:440"
  ["/usr/local/bin/reaper-install"]="0:0:755"
  ["/usr/local/bin/reaper-selftest"]="0:0:755"
  ["/usr/local/bin/reaper-vmreport"]="0:0:755"
)
