#!/usr/bin/env bash
set -euo pipefail
export PATH="/usr/sbin:/sbin:$PATH"

if [[ $# -gt 1 || ( $# -eq 1 && $1 != --check ) ]]; then
    printf 'Usage: bash install-wl.sh [--check]\n' >&2
    exit 2
fi

. /etc/os-release
if [[ ${ID:-} != debian ]]; then
    printf 'wl setup requires Debian.\n' >&2
    exit 1
fi

# Check PCI IDs without requiring pciutils on a fresh installation.
supported=false
for device in /sys/bus/pci/devices/*; do
    [[ -r $device/vendor && -r $device/device ]] || continue
    [[ $(<"$device/vendor") == 0x14e4 ]] || continue
    case $(<"$device/device") in
        0x4727) supported=true; break ;;
    esac
done
if ! "$supported"; then
    printf 'Broadcom PCI device 14e4:4727 was not found.\n' >&2
    exit 1
fi
[[ ${1:-} != --check ]] || exit 0

kernel=$(uname -r)
if dpkg-query -W -f='${Status}' broadcom-sta-dkms 2>/dev/null | grep -qx 'install ok installed' &&
    modinfo -k "$kernel" wl >/dev/null 2>&1; then
    printf 'wl is already installed for %s.\n' "$kernel"
    exit 0
fi

root=()
if (( EUID != 0 )); then
    root=(sudo)
fi
"${root[@]}" apt-get update
packages=("linux-headers-$kernel" broadcom-sta-dkms)
if [[ ${VERSION_CODENAME:-} == trixie ]] && apt-cache madison broadcom-sta-dkms | awk '/trixie-backports/ { found = 1 } END { exit !found }'; then
    packages=("linux-headers-$kernel" broadcom-sta-dkms/trixie-backports)
fi
if ! "${root[@]}" apt-get install "${packages[@]}"; then
    printf 'Check APT non-free sources and header availability for %s.\n' "$kernel" >&2
    exit 1
fi
if ! modinfo -k "$kernel" wl >/dev/null 2>&1; then
    "${root[@]}" dkms autoinstall -k "$kernel"
    modinfo -k "$kernel" wl >/dev/null
fi
printf 'wl built for %s. After reboot, verify with lspci -nnk -d 14e4:4727.\n' "$kernel"
