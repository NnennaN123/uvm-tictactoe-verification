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

        function new(string name, uvm_component parent);
        super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = ttt_agent::type_id::create("agt", this);
        scb = ttt_scoreboard::type_id::create("scb", this);
        endfunction

        function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);   // monitor broadcasts, scoreboard listens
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

endpackage

