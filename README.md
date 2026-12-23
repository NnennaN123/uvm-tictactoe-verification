# UVM Tic-Tac-Toe Verification

A UVM testbench for a tic-tac-toe game engine, built to practice pre-silicon design verification. The engine is the design under test. The testbench checks it with a reference-model scoreboard, directed and constrained-random sequences, functional coverage, and a mutation table that measures whether the checks can actually fail.

Part of a series of verification projects: [SIMT GPU core](https://github.com/NnennaN123/SIMT-GPU-Core-Verification-Environment-) (C++ and Verilator), [regblock-gen](https://github.com/NnennaN123/regblock-gen) (register generator, random, formal and mutation testing), and this one (UVM).

## The design

A small synchronous game engine (`rtl/ttt_engine.sv`). One move per clock edge, X first. It tracks the board, whose turn it is, the winner, and flags illegal moves. The rules are in [docs/SPEC.md](docs/SPEC.md), and the reference model was written from that spec, not from the RTL.

## Testbench

```
sequence -> sequencer -> driver --pins--> engine --pins--> monitor --> scoreboard (reference model)
                                                                  \-> functional coverage
```

- **Item, sequences:** a move or a new game. Directed sequences hit each rule. A random sequence sends 500 weighted items (about 8% new games, about 10% out-of-range squares).
- **Driver and monitor:** the driver sets pins on the falling clock edge. The monitor watches the pins on its own and never reads the driver's items.
- **Scoreboard:** feeds every observed item to a plain-class reference model and compares board, turn, winner, game over and illegal. It also fails a test that checked nothing.
- **Coverage:** a covergroup over squares, outcomes and moves after each game ending, plus a printed tally.
- **Tests:** `ttt_one_move_test`, `ttt_directed_test`, `ttt_random_test`, `ttt_all_test`.

## Results

| Check | Result |
|---|---|
| Directed test | 48 checks, 0 mismatches |
| Random test | 500 checks, 0 mismatches |
| Functional coverage | directed 95.6%, random 91.7%, combined 100.0% |
| Mutation (9 planted bugs) | directed caught 9/9, random caught 6/9, at least one caught 9/9 |

Details: [docs/MUTATION.md](docs/MUTATION.md), [docs/LEARNING.md](docs/LEARNING.md). Design notes and gotchas: [NOTES.md](NOTES.md).

## Run it

Needs Windows with Vivado 2023.1 (xsim, UVM 1.2 included) and WSL2. If Vivado is installed elsewhere, edit `VIVADO_BIN` in `sim.sh`.

```bash
TOP=ttt_top ./sim.sh ttt_directed_test     # one test
./run_all.sh                               # all tests, PASS or FAIL
python3 tools/mutate.py                    # plant 9 bugs, write docs/MUTATION.md
```

UVM tests pass or fail by the report summary (`UVM_ERROR : 0`, `UVM_FATAL : 0`), not by the exit code, so `run_all.sh` parses the log.

## Known limits

- The random sequence cannot see the game state, so after a game ends it keeps sending moves that are rejected until the next new game. About half the random items add little.
- Random rarely reaches a draw. The combined test covers it through the directed draw scenario.
- Coverage does not track which line won. Mutation testing found that gap (the anti-diagonal), and a directed scenario now covers it.
- Random runs use xsim's default seed, so they repeat exactly. There is no seed sweep.
- Tested on xsim only.

## License

MIT. See [LICENSE](LICENSE).
Play it or replay a log: https://nnennan123.github.io/uvm-tictactoe-verification/
