`include "uvm_macros.svh"

package ttt_pkg;
    import uvm_pkg::*;

 // ---------- Section 1: the transaction ----------
  // One item describes one thing done to the engine: a move or a new game.
  // It also carries what the monitor saw afterward, so the scoreboard can reuse the class.

    class ttt_item extends uvm_sequence_item;
        rand logic [3:0] move_pos;    // 0 to 8 is legal, 9 to 15 is illegal
        rand bit new_game;
        logic [8:0] board_x, board_o;     // one bit per square, 1 = X or O is there
        logic turn, game_over, illegal;
        logic [1:0] winner;      // 0 = none yet, 1 = X wins, 2 = O wins, 3 = draw

        `uvm_object_utils(ttt_item)

        function new(string name = "ttt_item");
            super.new(name);
        endfunction

        function string convert2string();
            return $sformatf("pos=%0d new_game=%0b | x=%b o=%b turn=%0b over=%0b illegal=%0b winner=%0d",
                move_pos, new_game, board_x, board_o, turn, game_over, illegal, winner);
        endfunction
    endclass

    class ttt_sequencer extends uvm_sequencer #(ttt_item);
    `uvm_component_utils(ttt_sequencer)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

      // ---------- Section 2: the driver ----------
  // Turns an item into pin values. Inputs change on the falling edge and the engine
  // samples on the rising edge, the same rule as the sanity test.
    class ttt_driver extends uvm_driver #(ttt_item);
        `uvm_component_utils(ttt_driver)
        virtual ttt_if vif;

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        // The top module stored the interface in config_db. Without it the driver cannot reach the pins.
        if (!uvm_config_db#(virtual ttt_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "virtual interface not set for driver")
        endfunction

        task run_phase(uvm_phase phase);
        vif.move_valid = 0;
        vif.new_game   = 0;
        vif.move_pos   = 0;
        wait (vif.rst_n === 1'b1);          // do nothing until reset is released
        forever begin
            seq_item_port.get_next_item(req); // wait for the sequence to offer an item
            drive(req);
            seq_item_port.item_done();        // tell the sequence this item is finished
        end
        endtask

        task drive(ttt_item t);
        `uvm_info("DRV", $sformatf("move %0d new_game=%0b", t.move_pos, t.new_game), UVM_MEDIUM)
        @(negedge vif.clk);
        vif.move_pos   = t.move_pos;
        vif.move_valid = !t.new_game;
        vif.new_game   = t.new_game;
        @(negedge vif.clk);
        vif.move_valid = 0;
        vif.new_game   = 0;
        endtask
    endclass

      // ---------- Section 3: the monitor ----------
  // Watches the pins and rebuilds items. It never drives anything.
    class ttt_monitor extends uvm_monitor;
        `uvm_component_utils(ttt_monitor)
        virtual ttt_if vif;
        uvm_analysis_port #(ttt_item) ap;   // broadcasts what was seen to anyone listening

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db#(virtual ttt_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "virtual interface not set for monitor")
        endfunction

        task run_phase(uvm_phase phase);
        ttt_item t;
        wait (vif.rst_n === 1'b1);
        forever begin
            @(posedge vif.clk);                       // the engine samples its inputs here
            if (vif.move_valid || vif.new_game) begin
            t = ttt_item::type_id::create("t");
            t.move_pos = vif.move_pos;
            t.new_game = vif.new_game;
            @(negedge vif.clk);                     // half a cycle later the outputs show the result
            t.board_x   = vif.board_x;
            t.board_o   = vif.board_o;
            t.turn      = vif.turn;
            t.winner    = vif.winner;
            t.game_over = vif.game_over;
            t.illegal   = vif.illegal;
            `uvm_info("MON", t.convert2string(), UVM_MEDIUM)
            ap.write(t);
            end
        end
        endtask
    endclass


  // ---------- Section 3b: reference model ----------
  // A plain class (no UVM) that plays the game from the rules in docs/SPEC.md.
  // Written from the spec only, without looking at the RTL.
    class ttt_model;
        bit [8:0] bx, bo;     // squares owned by X and by O
        bit       turn;       // 0 = X to move, 1 = O
        bit [1:0] winner;     // 0 none, 1 X, 2 O, 3 draw
        bit       over;
        bit       illegal;    // result of the most recent step

        function new();
        reset_game();
        endfunction

        function void reset_game();
            bx = 9'b0;
            bo = 9'b0;
            turn = 1'b0;
            winner = 2'd0;
            over = 1'b0;
            illegal = 1'b0;
        endfunction

        function bit has_line(bit [8:0] b);
            if ((b[0] & b[1] & b[2]) | (b[3] & b[4] & b[5]) | (b[6] & b[7] & b[8]) |
                (b[0] & b[3] & b[6]) | (b[1] & b[4] & b[7]) | (b[2] & b[5] & b[8]) |
                (b[0] & b[4] & b[8]) | (b[2] & b[4] & b[6]))
                return 1'b1;
            else
                return 1'b0;
        endfunction

        
        function void step(bit [3:0] pos, bit new_game);
            illegal = 1'b0;
            if (new_game) begin
                reset_game();
            end else if (over || (pos > 4'd8) || ((bx | bo) & (1 << pos))) begin
                illegal = 1'b1;
            end else begin
                if (!turn) bx |= (1 << pos);
                else       bo |= (1 << pos);
                if (has_line(bx)) begin
                    winner = 2'd1;
                    over = 1'b1;
                end else if (has_line(bo)) begin
                    winner = 2'd2;
                    over = 1'b1;
                end else if ((bx | bo) == 9'h1FF) begin
                    winner = 2'd3;
                    over = 1'b1;
                end
                if (!over) turn = ~turn;
            end
        endfunction
    endclass

    // ---------- Section 3c: scoreboard ----------
    // Receives every item the monitor sees, runs it through the model, and compares.
    class ttt_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(ttt_scoreboard)
        uvm_analysis_imp #(ttt_item, ttt_scoreboard) imp;   // receives monitor items
        ttt_model model;
        int checks, mismatches;

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp   = new("imp", this);
        model = new();
        endfunction

        // Called by the monitor's ap.write(t).
        function void write(ttt_item t);
        string bad;
        model.step(t.move_pos, t.new_game);
        checks++;
        bad = "";
        if (t.board_x   !== model.bx)      bad = {bad, $sformatf(" board_x got %b exp %b;", t.board_x, model.bx)};
        if (t.board_o   !== model.bo)      bad = {bad, $sformatf(" board_o got %b exp %b;", t.board_o, model.bo)};
        if (t.turn      !== model.turn)    bad = {bad, $sformatf(" turn got %0b exp %0b;", t.turn, model.turn)};
        if (t.winner    !== model.winner)  bad = {bad, $sformatf(" winner got %0d exp %0d;", t.winner, model.winner)};
        if (t.game_over !== model.over)    bad = {bad, $sformatf(" game_over got %0b exp %0b;", t.game_over, model.over)};
        if (t.illegal   !== model.illegal) bad = {bad, $sformatf(" illegal got %0b exp %0b;", t.illegal, model.illegal)};
        if (bad != "") begin
            mismatches++;
            `uvm_error("SCB", {"mismatch on ", t.convert2string(), " ->", bad})
        end
        endfunction

        function void report_phase(uvm_phase phase);
        `uvm_info("SCB", $sformatf("%0d checks, %0d mismatches", checks, mismatches), UVM_LOW)
        // A test that checks nothing is not a pass (same idea as the silent-pass check in B).
        if (checks == 0) begin
            `uvm_error("SCB", "scoreboard saw no transactions")
        end
        endfunction
    endclass



    // ---------- Section 3d: functional coverage ----------
  // Records which situations the tests reached. Fed by the monitor, like the scoreboard.
  class ttt_coverage extends uvm_subscriber #(ttt_item);
    `uvm_component_utils(ttt_coverage)

    logic [3:0] pos;
    bit         ng;
    logic [1:0] win;
    logic       ill;
    int         tally [4][2];     // [winner][illegal], printed at the end so missed cells are visible

    covergroup ttt_cg;
      cp_pos: coverpoint pos iff (!ng) {
        bins sq[]         = {[0:8]};     // each square gets its own bin
        bins out_of_range = {[9:15]};
      }
      cp_new: coverpoint ng {
        bins move     = {0};
        bins new_game = {1};
      }
      cp_winner: coverpoint win {
        bins none  = {0};
        bins x_win = {1};
        bins o_win = {2};
        bins draw  = {3};
      }
      cp_illegal: coverpoint ill {
        bins ok  = {0};
        bins bad = {1};
      }
      // every square tried while illegal (occupied), plus out of range
      x_pos_ill: cross cp_pos, cp_illegal {
        ignore_bins impossible = binsof(cp_pos.out_of_range) && binsof(cp_illegal.ok);
      }
      // the winning move, and a move after each kind of game end
      x_win_ill: cross cp_winner, cp_illegal iff (!ng);
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ttt_cg = new();
    endfunction

    function void write(ttt_item t);
      pos = t.move_pos;
      ng  = t.new_game;
      win = t.winner;
      ill = t.illegal;
      ttt_cg.sample();
      if (!t.new_game && !$isunknown(t.winner) && !$isunknown(t.illegal))
        tally[t.winner][t.illegal]++;
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("COV", $sformatf("functional coverage %0.1f%%", ttt_cg.get_inst_coverage()), UVM_LOW)
      for (int w = 0; w < 4; w++)
        `uvm_info("COV", $sformatf("winner=%0d  ok=%0d  illegal=%0d", w, tally[w][0], tally[w][1]), UVM_LOW)
    endfunction
  endclass
    // ---------- Section 4: agent and environment ----------
  // The agent bundles sequencer, driver and monitor for one interface.
    class ttt_agent extends uvm_agent;
        `uvm_component_utils(ttt_agent)
        ttt_sequencer sqr;
        ttt_driver    drv;
        ttt_monitor   mon;

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = ttt_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin   // an active agent drives, a passive one only watches
            sqr = ttt_sequencer::type_id::create("sqr", this);
            drv = ttt_driver::type_id::create("drv", this);
        end
        endfunction

        function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (get_is_active() == UVM_ACTIVE)
            drv.seq_item_port.connect(sqr.seq_item_export);   // driver pulls items from the sequencer
        endfunction
    endclass

    // The environment holds the agent.
    class ttt_env extends uvm_env;
        `uvm_component_utils(ttt_env)
        ttt_agent      agt;
        ttt_scoreboard scb;
        ttt_coverage   cov;

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = ttt_agent::type_id::create("agt", this);
        scb = ttt_scoreboard::type_id::create("scb", this);
        cov = ttt_coverage::type_id::create("cov", this);
        endfunction

        function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);   // monitor broadcasts, scoreboard listens      
        agt.mon.ap.connect(cov.analysis_export);               
        
        endfunction
    endclass


      // ---------- Section 5: a sequence and a test ----------
  // A sequence is the stimulus scenario: here, two moves.
    class ttt_one_move_seq extends uvm_sequence #(ttt_item);
        `uvm_object_utils(ttt_one_move_seq)

        function new(string name = "ttt_one_move_seq");
        super.new(name);
        endfunction

        task send(logic [3:0] p);
        ttt_item t = ttt_item::type_id::create("t");
        start_item(t);        // claim the driver
        t.move_pos = p;
        t.new_game = 0;
        finish_item(t);       // hand the item over and wait until the driver is done
        endtask

        task body();
        send(4);   // X takes the center
        send(0);   // O takes the top left
        endtask
    endclass

    class ttt_one_move_test extends uvm_test;
        `uvm_component_utils(ttt_one_move_test)
        ttt_env env;

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = ttt_env::type_id::create("env", this);
        endfunction

        function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();      // prints the component tree
        endfunction

        task run_phase(uvm_phase phase);
        ttt_one_move_seq seq;
        phase.raise_objection(this);
        seq = ttt_one_move_seq::type_id::create("seq");
        seq.start(env.agt.sqr);
        #100;                          // let the monitor report the last move
        phase.drop_objection(this);
        endtask
    endclass


      // ---------- Section 6: sequence library ----------
  // Base class with two helpers, so the real sequences read like a list of moves.
  class ttt_base_seq extends uvm_sequence #(ttt_item);
    `uvm_object_utils(ttt_base_seq)

    function new(string name = "ttt_base_seq");
      super.new(name);
    endfunction

    task send(logic [3:0] p);
      ttt_item t = ttt_item::type_id::create("t");
      start_item(t);
      t.move_pos = p;
      t.new_game = 0;
      finish_item(t);
    endtask

    task restart();
      ttt_item t = ttt_item::type_id::create("t");
      start_item(t);
      t.move_pos = 0;
      t.new_game = 1;
      finish_item(t);
    endtask
  endclass

  // Directed: one scenario per rule in docs/SPEC.md.
  class ttt_directed_seq extends ttt_base_seq;
        `uvm_object_utils(ttt_directed_seq)

        function new(string name = "ttt_directed_seq");
        super.new(name);
        endfunction

        task body();
        // X wins the top row, then a move after the game is over
        restart();
        send(0); send(3); send(1); send(4); send(2);
        send(5);
        // O wins the middle row (X plays 0, 1, 8 and never gets a line)
        restart();
        send(0); send(3); send(1); send(4); send(8); send(5);
        send(6);
        // X wins on the diagonal
        restart();
        send(0); send(1); send(4); send(2); send(8);
        // draw, then a move after the draw
        restart();
        send(0); send(1); send(2); send(4); send(3); send(5); send(7); send(6); send(8);
        send(0);
        // illegal moves: occupied square, then squares 9 and 15, then a legal move for O
        restart();
        send(4); send(4); send(9); send(15); send(0);
        // new game in the middle of a game
        restart();
        send(4);
        restart();
        send(4);
        restart();
        send (2); send (0); send(4); send(1); send(6);
        endtask
    endclass


    // Random: n items, about 8% new games, about 10% of moves aimed at squares 9 to 15.
  class ttt_random_seq extends ttt_base_seq;
        `uvm_object_utils(ttt_random_seq)
        int unsigned n = 200;

        function new(string name = "ttt_random_seq");
        super.new(name);
        endfunction

        task body();
        repeat (n) begin
            ttt_item t = ttt_item::type_id::create("t");
            start_item(t);
            if (!t.randomize() with {
                new_game dist {0 :/ 92, 1 :/ 8};
                move_pos dist {[0:8] :/ 90, [9:15] :/ 10};
                }) begin
            `uvm_fatal("RAND", "randomize failed")
            end
            finish_item(t);
        end
        endtask
  endclass

  class ttt_directed_test extends ttt_one_move_test;
        `uvm_component_utils(ttt_directed_test)

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
        ttt_directed_seq seq;
        phase.raise_objection(this);
        seq = ttt_directed_seq::type_id::create("seq");
        seq.start(env.agt.sqr);
        #100;
        phase.drop_objection(this);
        endtask
  endclass

  class ttt_random_test extends ttt_one_move_test;
        `uvm_component_utils(ttt_random_test)

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
        ttt_random_seq seq;
        phase.raise_objection(this);
        seq = ttt_random_seq::type_id::create("seq");
        seq.n = 500;
        seq.start(env.agt.sqr);
        #100;
        phase.drop_objection(this);
        endtask
  endclass



    class ttt_all_test extends ttt_one_move_test;
        `uvm_component_utils(ttt_all_test)

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
        ttt_directed_seq d;
        ttt_random_seq   r;
        phase.raise_objection(this);
        d = ttt_directed_seq::type_id::create("d");
        d.start(env.agt.sqr);
        r = ttt_random_seq::type_id::create("r");
        r.n = 500;
        r.start(env.agt.sqr);
        #100;
        phase.drop_objection(this);
        endtask
    endclass
endpackage
