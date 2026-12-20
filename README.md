# uvm-tictactoe-verification

A UVM testbench for a tic-tac-toe game engine written in SystemVerilog. The game is the design under test. The testbench checks every move against an independent reference model, runs directed and random games, and measures functional coverage.

Third project in a series on pre-silicon verification:

| Project | What it shows |
|---|---|
| A: SIMT GPU core verification | C++ Verilator testbench, 45 tests, random programs, Perl regression, coverage |
| B: Register block generator (regblock-gen) | Generated RTL verified by directed, random, mutation, formal and regression checks |
| C: This repo | The same ideas in UVM: agent, driver, monitor, scoreboard, sequences, coverage |

## Milestones

- [ ] C1: repo, simulator check, hello-world UVM test
- [ ] C2: game RTL and interface
- [ ] C3: driver, monitor, agent, environment, test
- [ ] C4: reference model and scoreboard
- [ ] C5: directed and random sequences
- [ ] C6: functional coverage and planted bugs
- [ ] C7: documentation and wrap-up

## Status

Not started. Results will go here once the testbench runs.