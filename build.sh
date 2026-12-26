#!/bin/sh
# Build OWLCS.SYS (PC Card Services + Socket Services for OS/2) and CSSTAT.EXE
# (its diagnostic utility).  Cross-built from Linux with Open Watcom.
set -e
: ${WATCOM:=/opt/watcom}
export WATCOM PATH=$WATCOM/binl64:$PATH
cd "$(dirname "$0")"
mkdir -p out

# 16-bit OS/2 PDD: 286 code (a 16-bit driver must not touch FS/GS or the upper
# halves of the 32-bit registers), compact model (far data: SS != DS in kernel
# context), DS pinned to DGROUP, no C startup.
CF="-q -bt=os2 -mc -zu -zdp -s -2 -oi -os -zl -zls -we -i=$WATCOM/h/os21x -i=$WATCOM/h"

wcc  $CF -fo=out/owlcs.obj   owlcs.c
wcc  $CF -fo=out/util.obj    util.c
wasm -q  -fo=out/csentry.obj csentry.asm

wlink op q name out/OWLCS.SYS format os2 dll initglobal op map=out/OWLCS.map \
  order clname DATA clname BSS clname CODE \
  file out/csentry.obj,out/owlcs.obj,out/util.obj \
  library $WATCOM/lib286/os2/clibc.lib

# Set the NE program flags IBM's own drivers use: library module, protected
# mode only, single data (word at ne_header+0x0c = 0x8009).
python3 -I - out/OWLCS.SYS <<'PY'
import struct, sys
f = sys.argv[1]; d = bytearray(open(f, 'rb').read())
ne = struct.unpack_from('<I', d, 0x3c)[0]
struct.pack_into('<H', d, ne + 0x0c, 0x8009)
open(f, 'wb').write(d)
PY

# CSSTAT.EXE: the diagnostic (lists sockets, cards, who holds which I/O/IRQ/window).
INCLUDE=$WATCOM/h/os21x:$WATCOM/h wcl -q -bt=os2 -l=os2 -ms -3 -os \
  -fo=out/ -fe=out/CSSTAT.EXE csstat.c

ls -l out/OWLCS.SYS out/CSSTAT.EXE
