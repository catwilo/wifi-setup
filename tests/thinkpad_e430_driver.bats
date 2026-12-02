#!/usr/bin/env bats
# thinkpad_e430_driver.bats -- isolated checks for the optional E430 driver.

load helpers

setup() {
    setup_env
    DRIVER="$REPO/nodes/thinkpadE430/install-broadcom-wl-driver.sh"
}

@test "E430 driver help names its hardware-specific action" {
    run bash "$DRIVER" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"install-broadcom-wl-driver.sh"* ]]
    [[ "$output" == *"14e4:4727"* ]]
}

@test "E430 driver check accepts only the supported PCI ID without installing" {
    local pci="$BATS_TEST_TMPDIR/pci/0000:03:00.0"
    mkdir -p "$pci"
    printf '0x14e4\n' > "$pci/vendor"
    printf '0x4727\n' > "$pci/device"
    run env WIFI_SETUP_PCI_DEVICES="$BATS_TEST_TMPDIR/pci" bash "$DRIVER" --check
    [ "$status" -eq 0 ]
}

@test "E430 driver check rejects unsupported PCI hardware" {
    local pci="$BATS_TEST_TMPDIR/pci/0000:03:00.0"
    mkdir -p "$pci"
    printf '0x14e4\n' > "$pci/vendor"
    printf '0x43a0\n' > "$pci/device"
    run env WIFI_SETUP_PCI_DEVICES="$BATS_TEST_TMPDIR/pci" bash "$DRIVER" --check
    [ "$status" -ne 0 ]
    [[ "$output" == *"14e4:4727 was not found"* ]]
}

@test "general installer does not invoke the E430 driver exception" {
    run grep -E 'install-broadcom-wl-driver|broadcom-sta-dkms|14e4:4727' "$INSTALL"
    [ "$status" -ne 0 ]
}
