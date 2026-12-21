#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/outputs/game"
work="$root/outputs/xsim_stage1/temple"
mkdir -p "$work" "$out"
cd "$work"
base=/opt/Xilinx/2025.2.1
export LD_LIBRARY_PATH="$base/Vitis/aietools/lib/lnx64.o/Rhel/9:${LD_LIBRARY_PATH:-}"
export PATH="$base/Vivado/bin:$PATH"
printf '%s\n' 'log_wave /tb_level2/d/l2/*' 'run all' 'quit' > temple.tcl
args=()
if [[ ${1:-} == --preview ]]; then args=(-testplusarg preview); fi
{
    xvlog --sv -i "$root/rtl" "$root"/rtl/{controls,game,map_rom,player_phys,player_sprite,render,level2,level2_view}.v "$root/sim/tb_level2.sv"
    xelab work.tb_level2 -debug typical -s temple
    xsim temple -t temple.tcl -wdb "$out/level2.wdb" "${args[@]}"
} 2>&1 | tee "$out/level2.simulate.log"
for m in LEVEL2_KEYBOARD_ROUTE_PASS LEVEL2_MECHANISMS_PASS LEVEL2_TIMEOUT_PASS TEST_PASS; do
    grep -qx "$m" "$out/level2.simulate.log"
done
if grep -Eiq '^(fatal|error):' "$out/level2.simulate.log"; then exit 1; fi
if [[ ${1:-} == --preview ]]; then
    python3 - "$out" <<'PY'
from pathlib import Path
import sys, struct, zlib
def chunk(k,v):
    return struct.pack(">I",len(v))+k+v+struct.pack(">I",zlib.crc32(k+v))
for scene in ("level2","level2_lift","level2_win"):
    rows=Path(scene+".hex").read_text().splitlines()
    assert len(rows)==480 and all(len(r)==3840 for r in rows)
    pixels=b"".join(b"\x00"+bytes.fromhex(r) for r in rows)
    data=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",640,480,8,2,0,0,0))
    (Path(sys.argv[1])/(scene+".png")).write_bytes(data+chunk(b"IDAT",zlib.compress(pixels))+chunk(b"IEND",b""))
PY
fi
