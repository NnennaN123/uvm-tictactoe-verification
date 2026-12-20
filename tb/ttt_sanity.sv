// C2 sanity test: plain SystemVerilog, no UVM. Checks that the engine follows the rules
// before any UVM code is written around it.
module ttt_sanity;
  logic       clk = 0;
  logic       rst_n = 0, new_game = 0, move_valid = 0;
  logic [3:0] move_pos = 0;
  logic [8:0] board_x, board_o;
  logic       turn, game_over, illegal;
  logic [1:0] winner;

  always #5 clk = ~clk;

  ttt_engine dut (.*);   // connects each port to the signal with the same name

  int checks = 0, fails = 0;

  task automatic check(string what, int got, int exp);
    checks++;
    if (got !== exp) begin
      fails++;
      $display("FAIL: %s got %0d expected %0d", what, got, exp);
    end
  endtask

  // Drive on the falling edge, the engine samples on the rising edge, so there is no race.
  // When this returns, the engine has already processed the move.
  task automatic move(input logic [3:0] p);
    @(negedge clk);
    move_pos = p;
    move_valid = 1;
    @(negedge clk);
    move_valid = 0;
  endtask

  task automatic start_new_game();
    @(negedge clk);
    new_game = 1;
    @(negedge clk);
    new_game = 0;
  endtask

  initial begin
    // reset
    repeat (2) @(negedge clk);
    rst_n = 1;
    @(negedge clk);
    check("reset: board_x empty", board_x, 0);
    check("reset: board_o empty", board_o, 0);
    check("reset: X to move",     turn, 0);
    check("reset: not over",      game_over, 0);

    // game 1: X wins the top row (squares 0, 1, 2)
    move(0); move(3); move(1); move(4); move(2);
    check("X row: board_x", board_x, 9'b000000111);
    check("X row: board_o", board_o, 9'b000011000);
    check("X row: winner",  winner, 1);
    check("X row: over",    game_over, 1);

    // a move after the game ends is illegal and changes nothing
    move(5);
    check("after over: illegal", illegal, 1);
    check("after over: board_o same", board_o, 9'b000011000);

    // new game clears everything
    start_new_game();
    check("new game: board_x", board_x, 0);
    check("new game: winner",  winner, 0);
    check("new game: X to move", turn, 0);

    // illegal moves: taking an occupied square, and a square that does not exist
    move(4);
    check("X took 4: turn is O", turn, 1);
    move(4);
    check("occupied: illegal", illegal, 1);
    check("occupied: still O's turn", turn, 1);
    move(9);
    check("square 9: illegal", illegal, 1);
    check("square 9: board_o empty", board_o, 0);
    move(0);
    check("O moves 0: no illegal flag", illegal, 0);
    check("O moves 0: board_o", board_o, 9'b000000001);

    // game 2: a draw
    start_new_game();
    move(0); move(1); move(2); move(4); move(3); move(5); move(7); move(6); move(8);
    check("draw: winner", winner, 3);
    check("draw: over",   game_over, 1);
    check("draw: board full", board_x | board_o, 9'h1FF);

    $display("sanity: %0d/%0d checks passed", checks - fails, checks);
    if (fails != 0) $fatal(1, "sanity test failed");
    $finish;
  end
endmodule