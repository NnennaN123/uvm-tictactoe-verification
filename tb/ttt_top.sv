// Top level: clock, reset, interface, engine, and the start of UVM.
module ttt_top;
  import uvm_pkg::*;
  import ttt_pkg::*;

  logic clk = 0;
  always #5 clk = ~clk;

  ttt_if vif (clk);

  ttt_engine dut (
    .clk(clk), .rst_n(vif.rst_n), .new_game(vif.new_game),
    .move_valid(vif.move_valid), .move_pos(vif.move_pos),
    .board_x(vif.board_x), .board_o(vif.board_o), .turn(vif.turn),
    .winner(vif.winner), .game_over(vif.game_over), .illegal(vif.illegal)
  );

  // Reset is held for 3 clocks, then released.
  initial begin
    vif.rst_n = 0;
    repeat (3) @(posedge clk);
    vif.rst_n = 1;
  end

  initial begin
    // Hand the interface to everything under the test, then start UVM.
    uvm_config_db#(virtual ttt_if)::set(null, "uvm_test_top.*", "vif", vif);
    run_test();
  end
endmodule