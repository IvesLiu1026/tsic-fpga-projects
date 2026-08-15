#!/usr/bin/env bash
set -euo pipefail

check() {
    local label="$1"
    local cmd="$2"
    shift 2

    if command -v "$cmd" >/dev/null 2>&1; then
        printf "%-18s OK  %s\n" "$label" "$(command -v "$cmd")"
        if [ "$#" -gt 0 ]; then
            "$@" 2>/dev/null | sed 's/^/  /' | sed -n '1,2p' || true
        fi
    else
        printf "%-18s MISSING\n" "$label"
    fi
}

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "Workspace: $ROOT"
echo
check "git" git git --version
check "nvim" nvim nvim --version
check "svls" svls svls --version
check "pwsh" pwsh pwsh --version
check "python3" python3 python3 --version
check "iverilog" iverilog iverilog -V
check "verilator" verilator verilator --version
check "yosys" yosys yosys -V
check "nextpnr" nextpnr-himbaechel nextpnr-himbaechel --version
check "gowin_pack" gowin_pack gowin_pack --help
check "openFPGALoader" openFPGALoader openFPGALoader -V
check "gw_sh" gw_sh
check "programmer_cli" programmer_cli

if [ -f "$ROOT/tools/gowin-env.sh" ]; then
    # shellcheck disable=SC1091
    source "$ROOT/tools/gowin-env.sh"
    check "Gowin gw_sh" gw_sh
    check "Gowin programmer" programmer_cli programmer_cli --help
fi

echo
if [ -n "${GOWIN_HOME:-}" ]; then
    echo "GOWIN_HOME=$GOWIN_HOME"
else
    echo "GOWIN_HOME is not set. That is expected on macOS unless you run Gowin through a Linux/Windows install."
fi
