#!/bin/bash
# clean.sh - remove the generated synthesis outputs of the FIFO register IP (Step 10),
# leaving the sources and the committed results.log records.
#
# Every tool runs in its own directory below work/ (run_vendor_synth.py,
# run_primetime_sta.py), so removing work/ removes all Design Compiler, PrimeTime,
# gate-level and FPGA outputs. The SKY130 / SAED32 .db caches under
# IP/common/synthesis/designcompiler/ are shared by every IP and are not touched.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
rm -rf "$SCRIPT_DIR/work" "$SCRIPT_DIR/__pycache__"
# Stray tool files if a script was run by hand in its own directory
rm -rf "$SCRIPT_DIR"/designcompiler/{command.log,default.svf,alib-*,ARCH,ENTI,PACK,*.pvl,*.pvk,*.syn,*.mr} \
       "$SCRIPT_DIR"/primetime/{pt_shell_command.log,.rce}
