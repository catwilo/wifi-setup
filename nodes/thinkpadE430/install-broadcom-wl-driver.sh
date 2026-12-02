#!/usr/bin/env bash
# install-broadcom-wl-driver.sh -- optional Broadcom driver for E430 PCI 14e4:4727.
set -euo pipefail
export PATH="/usr/sbin:/sbin:$PATH"

usage() {
    printf '%s\n' 'Usage: bash nodes/thinkpadE430/install-broadcom-wl-driver.sh [--check]'
    printf '%s\n' 'Instala Broadcom wl para ThinkPad E430 con PCI 14e4:4727.'
}

case ${1:-} in
    -h|--help) usage; exit 0 ;;
    '') ;;
    --check) ;;
    *) usage >&2; exit 2 ;;
esac

. /etc/os-release
if [[ ${ID:-} != debian ]]; then
    printf 'wl setup requires Debian.\n' >&2
    exit 1
fi

# Check PCI IDs without requiring pciutils on a fresh installation.
supported=false
pci_devices=${WIFI_SETUP_PCI_DEVICES:-/sys/bus/pci/devices}
for device in "$pci_devices"/*; do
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
