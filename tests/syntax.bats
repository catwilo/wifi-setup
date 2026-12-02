#!/usr/bin/env bats
# syntax.bats -- bash -n + shellcheck sobre todo el codigo shell del repo.

load helpers

setup() { setup_env; }

@test "entrypoints: bash -n OK" {
    local f
    for f in "$INSTALL" "$UNINSTALL" "$CHECKS" "$WIFI" "$REPO/nodes/thinkpadE430/install-broadcom-wl-driver.sh"; do
        run bash -n "$f"
        [ "$status" -eq 0 ] || { echo "syntax error en $f:" >&3; echo "$output" >&3; return 1; }
    done
}

@test "shell modules and node scripts: bash -n OK" {
    local f
    for f in "$REPO"/lib/*.sh "$REPO"/nodes/thinkpadE430/*.sh; do
        run bash -n "$f"
        [ "$status" -eq 0 ] || { echo "syntax error en $f:" >&3; echo "$output" >&3; return 1; }
    done
}

@test "shellcheck limpio (usa .shellcheckrc)" {
    command -v shellcheck >/dev/null 2>&1 || skip "shellcheck no instalado"
    cd "$REPO"
    run shellcheck -x install.sh uninstall.sh checks.sh bin/wifi lib/*.sh nodes/thinkpadE430/*.sh
    [ "$status" -eq 0 ] || { echo "$output" >&3; return 1; }
}

