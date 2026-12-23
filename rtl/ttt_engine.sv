// Tic-tac-toe game engine (design under test for the UVM project).
// Squares are numbered 0 to 8, left to right, top to bottom:
//   0 1 2
//   3 4 5
//   6 7 8
// X always moves first. One move is accepted per clock edge when move_valid is high.
// An illegal move changes nothing and raises 'illegal' for one cycle.
module ttt_engine (
  input  logic       clk,
  input  logic       rst_n,       // asynchronous, active low
  input  logic       new_game,    // synchronous: clears the board and starts over
  input  logic       move_valid,
  input  logic [3:0] move_pos,    // 0 to 8 is legal, 9 to 15 is illegal
  output logic [8:0] board_x,     // one bit per square, 1 = X is there
  output logic [8:0] board_o,     // one bit per square, 1 = O is there
  output logic       turn,        // 0 = X to move, 1 = O to move (holds its value once the game ends)
  output logic [1:0] winner,      // 0 = none yet, 1 = X wins, 2 = O wins, 3 = draw
  output logic       game_over,
  output logic       illegal      // high for one cycle after an illegal move
);

  // The 8 winning lines: 3 rows, 3 columns, 2 diagonals.
  function automatic logic wins(input logic [8:0] b);
    wins = (b[0] & b[1] & b[2]) | (b[3] & b[4] & b[5]) | (b[6] & b[7] & b[8]) |
           (b[0] & b[3] & b[6]) | (b[1] & b[4] & b[7]) | (b[2] & b[5] & b[8]) |
           (b[0] & b[4] & b[8]) | (b[2] & b[4] & b[6]);
  endfunction

  logic [8:0] pos_oh, occupied, nx, no;
  logic       legal;

  always_comb begin
    pos_oh = 9'b0;
    if (move_pos <= 4'd8) pos_oh[move_pos] = 1'b1;       // one-hot square, stays 0 for 9 to 15
    occupied = board_x | board_o;
    legal = move_valid && !game_over && (pos_oh != 9'b0) && ((pos_oh & occupied) == 9'b0);
    nx = board_x | ((legal && !turn) ? pos_oh : 9'b0);   // board after this move, if legal
    no = board_o | ((legal &&  turn) ? pos_oh : 9'b0);
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      board_x   <= 9'b0;
      board_o   <= 9'b0;
      turn      <= 1'b0;
      winner    <= 2'd0;
      game_over <= 1'b0;
      illegal   <= 1'b0;
    end else begin
      illegal <= 1'b0;
      if (new_game) begin
        board_x   <= 9'b0;
        board_o   <= 9'b0;
        turn      <= 1'b0;
        winner    <= 2'd0;
        game_over <= 1'b0;
      end else if (legal) begin
        board_x <= nx;
        board_o <= no;
        if (wins(nx)) begin
          winner <= 2'd1;  game_over <= 1'b1;
        end else if (wins(no)) begin
          winner <= 2'd2;  game_over <= 1'b1;
        end else if ((nx | no) == 9'h1FF) begin
          winner <= 2'd3;  game_over <= 1'b1;
        end else begin
          turn <= ~turn;
        end
      end else if (move_valid) begin
        illegal <= 1'b1;
      end
    end
  end
endmodule