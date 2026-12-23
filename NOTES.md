# Notes

## Why it is built this way
- **One package for all classes.** xvlog compiles each file in its own `$unit`, so UVM classes have to live in a package (`ttt_pkg`).
- **Reference model is independent.** It was written from `docs/SPEC.md` without reading the RTL. If it copied the RTL, a bug in the RTL would be copied into the check and nothing would ever fail.
- **Monitor samples the pins, not the driver's items.** That keeps the checker valid for any stimulus source.
- **Scoreboard fails an empty test.** A run that checks nothing would otherwise print `UVM_ERROR : 0` and look like a pass.

## What the testbench found
- A real bug in the RTL: the win conditions were swapped, so X wins reported winner 2 and O wins reported winner 1. The scoreboard flagged 5 mismatches, all on the `winner` field.
- A gap in the tests: no test won on the anti-diagonal (squares 2, 4, 6). Coverage was 100% and did not show it. The mutation table did.
- A gap in random: it never reaches a draw, so two draw bugs went unnoticed by the random test alone.

## Tool quirks (Vivado 2023.1 xsim from WSL)
- Vivado does not run from the WSL filesystem. `sim.sh` copies the sources to `C:\uvm_ttt_work` and runs xvlog, xelab and xsim there through `cmd.exe`.
- Windows batch treats `=` as a separator, so the test name is passed as `-testplusarg "UVM_TESTNAME=..."` with escaped quotes.
- `-L uvm` goes to both xvlog and xelab.
- `typedef uvm_sequencer #(item)` failed to elaborate. A real subclass works.
- The top module is `ttt_top` because `hello_test.sv` already defines `tb_top`.
- A last line without a newline in `filelist.f` is skipped by a plain `while read`. The script uses `|| [ -n "$f" ]`.
- UVM's own messages show mangled paths (`C:XilinxVivad...`). That is harmless, and the log parsing ignores it.

## Ideas not done
- A sequence that watches the monitor and restarts when a game ends.
- A coverpoint for the winning line.
- A seed sweep for the random test.
- A browser page that replays the `[MON]` log.