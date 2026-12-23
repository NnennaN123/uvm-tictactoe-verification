#!/usr/bin/env python3
"""Plant one bug at a time in rtl/ttt_engine.sv and record which tests catch it."""
import os
import re
import subprocess
import sys

RTL = "rtl/ttt_engine.sv"
TESTS = ["ttt_directed_test", "ttt_random_test"]

# (name, text to find, replacement, which occurrence to change: 1 = first)
MUTANTS = [
    ("occupied_check_removed", "&& ((pos_oh & occupied) == 9'b0)", "", 1),
    ("square_8_rejected", "if (move_pos <= 4'd8)", "if (move_pos <= 4'd7)", 1),
    ("moves_after_game_over", "legal = move_valid && !game_over &&", "legal = move_valid &&", 1),
    ("draw_winner_wrong", "winner <= 2'd3;", "winner <= 2'd2;", 1),
    ("draw_never_detected", "end else if ((nx | no) == 9'h1FF) begin", "end else if (1'b0) begin", 1),
    ("turn_flips_after_x_win", "winner <= 2'd1;  game_over <= 1'b1;",
     "winner <= 2'd1;  game_over <= 1'b1;  turn <= ~turn;", 1),
    ("new_game_keeps_turn", "turn      <= 1'b0;", "turn      <= turn;", 2),
    ("anti_diagonal_missed", "(b[2] & b[4] & b[6]);", "1'b0;", 1),
    ("illegal_not_flagged_after_game_over", "end else if (move_valid) begin",
     "end else if (move_valid && !game_over) begin", 1),
]


def run_test(test):
    """Return the number of UVM errors and fatals, or None if the build failed."""
    env = dict(os.environ, TOP="ttt_top")
    p = subprocess.run(["./sim.sh", test], capture_output=True, text=True,
                       errors="replace", env=env)
    out = p.stdout + p.stderr
    e = re.search(r"UVM_ERROR\s*:\s*(\d+)", out)
    f = re.search(r"UVM_FATAL\s*:\s*(\d+)", out)
    if not e or not f:
        with open("mutate_debug.txt", "w") as fh:
            fh.write(out)
        return None
    return int(e.group(1)) + int(f.group(1))


def verdict(n):
    if n is None:
        return "BUILD ERROR"
    return "MISSED" if n == 0 else f"caught ({n})"


def main():
    orig = open(RTL).read()
    print("baseline (clean RTL)...", flush=True)
    base = [run_test(t) for t in TESTS]
    if base != [0, 0]:
        sys.exit(f"clean RTL does not pass: {base}. See mutate_debug.txt.")

    rows = []
    try:
        for name, old, new, nth in MUTANTS:
            parts = orig.split(old)
            if len(parts) <= nth:
                print(f"{name}: text not found in {RTL}, skipped", flush=True)
                rows.append((name, "NOT APPLIED", "NOT APPLIED"))
                continue
            mutated = old.join(parts[:nth]) + new + old.join(parts[nth:])
            with open(RTL, "w") as fh:
                fh.write(mutated)
            res = [run_test(t) for t in TESTS]
            rows.append((name, verdict(res[0]), verdict(res[1])))
            print(name, res, flush=True)
    finally:
        with open(RTL, "w") as fh:        # always put the real RTL back
            fh.write(orig)

    applied = [r for r in rows if r[1] != "NOT APPLIED"]
    d = sum(r[1].startswith("caught") for r in applied)
    r_ = sum(r[2].startswith("caught") for r in applied)
    both = sum(r[1].startswith("caught") or r[2].startswith("caught") for r in applied)
    with open("docs/MUTATION.md", "w") as fh:
        fh.write("# Mutation results\n\n")
        fh.write("One bug planted at a time in rtl/ttt_engine.sv. Counts are UVM errors.\n\n")
        fh.write("| Bug | Directed test | Random test (500 items) |\n|---|---|---|\n")
        for name, a, b in rows:
            fh.write(f"| {name} | {a} | {b} |\n")
        fh.write(f"\nDirected caught {d}/{len(applied)}, random caught {r_}/{len(applied)}, "
                 f"at least one caught {both}/{len(applied)}.\n")
    print(f"directed {d}/{len(applied)}, random {r_}/{len(applied)}, either {both}/{len(applied)}")


if __name__ == "__main__":
    main()