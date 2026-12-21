#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$root/outputs/xsim_resize"
out="$root/outputs/game"
mkdir -p "$work" "$out"
cd "$work"
base=/opt/Xilinx/2025.2.1
export LD_LIBRARY_PATH="$base/Vitis/aietools/lib/lnx64.o/Rhel/9:${LD_LIBRARY_PATH:-}"
export PATH="$base/Vivado/bin:$PATH"
printf '%s\n' 'log_wave /tb_resize/d/*' 'run all' 'quit' > run.tcl
{
    xvlog --sv -work xil_defaultlib "$root/rtl/map_rom.v" "$root/rtl/player_phys.v" "$root/sim/tb_resize.sv"
    xelab xil_defaultlib.tb_resize -debug typical -s tb_resize
    xsim tb_resize -wdb "$out/resize.wdb" -t run.tcl
} 2>&1 | tee "$out/resize.simulate.log"
grep -qx RESIZE_REGRESSION_PASS "$out/resize.simulate.log"
if grep -Eiq '^(fatal|error):' "$out/resize.simulate.log"; then exit 1; fi

{
    xvlog --sv -work xil_defaultlib "$root/rtl/render.v" "$root/rtl/player_sprite.v" "$root/sim/tb_visual.sv"
    xelab xil_defaultlib.tb_visual -debug typical -s tb_visual
    xsim tb_visual -runall
} 2>&1 | tee "$out/visual.simulate.log"
grep -qx VISUAL_REGRESSION_PASS "$out/visual.simulate.log"
if grep -Eiq '^(fatal|error):' "$out/visual.simulate.log"; then exit 1; fi

for test in controls feel; do
    {
        xvlog --sv -work xil_defaultlib "$root/rtl/controls.v" "$root/sim/tb_${test}.sv"
        xelab "xil_defaultlib.tb_${test}" -debug typical -s "tb_${test}"
        xsim "tb_${test}" -runall
    } 2>&1 | tee "$out/${test}.simulate.log"
    marker="$(echo "$test" | tr '[:lower:]' '[:upper:]')_REGRESSION_PASS"
    grep -qx "$marker" "$out/${test}.simulate.log"
    if grep -Eiq '^(fatal|error):' "$out/${test}.simulate.log"; then exit 1; fi
done
