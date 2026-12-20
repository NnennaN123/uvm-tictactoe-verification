#!/bin/bash
# Run a UVM test with Vivado xsim from WSL. Usage: ./sim.sh <test_name>
# The sources are copied to a Windows folder because Vivado cannot run inside the WSL filesystem.
set -o pipefail
VIVADO_BIN='C:\Xilinx\Vivado\2023.1\bin'   # change this if Vivado is installed somewhere else
WORK=/mnt/c/uvm_ttt_work
TEST=${1:-hello_test}
TOP=${TOP:-tb_top}

rm -rf "$WORK" && mkdir -p "$WORK"
cp filelist.f "$WORK"/
while read -r f || [ -n "$f" ]; do [ -n "$f" ] && cp --parents "$f" "$WORK"; done < filelist.f
LOG="$PWD/sim_last.log"

cd "$WORK" || exit 1
{
  cmd.exe /c "$VIVADO_BIN\\xvlog.bat -sv -L uvm -f filelist.f" &&
  cmd.exe /c "$VIVADO_BIN\\xelab.bat -L uvm $TOP -s sim_snap" &&
  cmd.exe /c "$VIVADO_BIN\\xsim.bat sim_snap -R -testplusarg \"UVM_TESTNAME=$TEST\""
} 2>&1 | tee "$LOG"
echo "log saved to $LOG"