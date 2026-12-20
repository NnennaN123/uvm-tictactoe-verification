// Bundle of the engine's pins, used by the UVM testbench in the next milestones.
interface ttt_if (input logic clk);
  logic       rst_n;
  logic       new_game;
  logic       move_valid;
  logic [3:0] move_pos;
  logic [8:0] board_x;
  logic [8:0] board_o;
  logic       turn;
  logic [1:0] winner;
  logic       game_over;
  logic       illegal;
endinterface