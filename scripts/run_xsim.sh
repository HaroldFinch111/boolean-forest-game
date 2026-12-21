#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$root/outputs/xsim_stage1"
out="$root/outputs/game"
mkdir -p "$work" "$out"
cd "$work"
base=/opt/Xilinx/2025.2.1
export LD_LIBRARY_PATH="$base/Vitis/aietools/lib/lnx64.o/Rhel/9:${LD_LIBRARY_PATH:-}"
export PATH="$base/Vivado/bin:$PATH"
printf '%s\n' 'log_wave /tb_game/g/*' 'run all' 'quit' > run.tcl
args=()
if [[ ${1:-} == --preview ]]; then args=(-testplusarg preview); fi
{
    xvlog --sv -work xil_defaultlib "$root"/rtl/{controls,game,map_rom,player_phys,player_sprite,render}.v "$root/sim/tb_game.sv"
    xelab xil_defaultlib.tb_game -debug typical -s tb_game
    xsim tb_game -wdb "$out/sim_1.wdb" -t run.tcl "${args[@]}"
} 2>&1 | tee "$out/sim_1.simulate.log"
grep -qx LEVEL1_ROUTE_PASS "$out/sim_1.simulate.log"
grep -qx LEVEL1_KEYBOARD_ROUTE_PASS "$out/sim_1.simulate.log"
grep -qx LEVEL3_ROUTE_PASS "$out/sim_1.simulate.log"
grep -qx LEVEL3_KEYBOARD_ROUTE_PASS "$out/sim_1.simulate.log"
grep -qx TEST_PASS "$out/sim_1.simulate.log"
if grep -Eiq '^(fatal|error):' "$out/sim_1.simulate.log"; then exit 1; fi
if [[ ${1:-} == --preview ]]; then
    python3 - "$out" <<'PY'
import struct, sys, zlib
from pathlib import Path

def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

for screen in ("menu", "ready", "level1", "level1_wall_open", "level3", "level3_scaling", "level3_grown", "level3_lift"):
    rows = [bytes.fromhex(row) for row in Path(screen + ".hex").read_text().splitlines()]
    assert len(rows) == 480 and all(len(row) == 640 * 3 for row in rows)
    if screen == "level3_grown":
        grown_rows = rows
    header = struct.pack(">2I5B", 640, 480, 8, 2, 0, 0, 0)
    pixels = zlib.compress(b"".join(b"\0" + row for row in rows))
    png = bytes.fromhex("89504e470d0a1a0a") + chunk(b"IHDR", header) + chunk(b"IDAT", pixels) + chunk(b"IEND", b"")
    (Path(sys.argv[1]) / (screen + ".png")).write_bytes(png)
detail_rows = []
for row in grown_rows[392:456]:
    enlarged = b"".join(row[x*3:x*3+3] * 4 for x in range(144, 288))
    detail_rows.extend([enlarged] * 4)
header = struct.pack(">2I5B", 576, 256, 8, 2, 0, 0, 0)
pixels = zlib.compress(b"".join(b"\0" + row for row in detail_rows))
png = bytes.fromhex("89504e470d0a1a0a") + chunk(b"IHDR", header) + chunk(b"IDAT", pixels) + chunk(b"IEND", b"")
(Path(sys.argv[1]) / "level3_resize_detail.png").write_bytes(png)
PY
fi

bash "$root/scripts/run_resize_xsim.sh"
bash "$root/scripts/run_level2_xsim.sh" "$@"
