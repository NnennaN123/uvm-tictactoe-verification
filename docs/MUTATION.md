# Mutation results

One bug planted at a time in rtl/ttt_engine.sv. Counts are UVM errors.

| Bug | Directed test | Random test (500 items) |
|---|---|---|
| occupied_check_removed | caught (4) | caught (329) |
| square_8_rejected | caught (6) | caught (213) |
| moves_after_game_over | caught (2) | caught (114) |
| draw_winner_wrong | caught (2) | MISSED |
| draw_never_detected | caught (2) | MISSED |
| turn_flips_after_x_win | caught (4) | caught (42) |
| new_game_keeps_turn | caught (31) | caught (266) |
| anti_diagonal_missed | caught (1) | MISSED |
| illegal_not_flagged_after_game_over | caught (3) | caught (163) |

Directed caught 9/9, random caught 6/9, at least one caught 9/9.
