// C1: hello-world UVM test. Proves the toolchain works.
`include "uvm_macros.svh"   // UVM macros such as `uvm_info
import uvm_pkg::*;          // brings in the UVM classes

class hello_test extends uvm_test;
    `uvm_component_utils(hello_test)

    function new(string name, uvm_component parent);
    super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("HELLO", "UVM is running", UVM_LOW)
        phase.drop_objection(this);
    endtask
endclass

module tb_top;
initial run_test();
endmodule