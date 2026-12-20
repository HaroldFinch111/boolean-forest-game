#!/usr/bin/env bash
set -e
cd "$(dirname "$0")/.."
base=/opt/Xilinx/2025.2.1
export LD_LIBRARY_PATH="$base/Vitis/aietools/lib/lnx64.o/Rhel/9:${LD_LIBRARY_PATH:-}"
export PATH="$base/Vivado/bin:$PATH"
if [[ $# == 0 ]]; then
    exec vivado game/andigan.xpr
fi
exec "$@"
