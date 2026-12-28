// Code your testbench here
// or browse Examples
// ---------- DUT ----------
module adder(input logic [3:0] a, b, output logic [4:0] sum);
  assign sum = a + b;
endmodule

// ---------- Interface ----------
interface adder_if(input logic clk);
  logic [3:0] a, b;
  logic [4:0] sum;
endinterface

// ---------- UVM package ----------
package adder_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class adder_item extends uvm_sequence_item;
    rand bit [3:0] a, b;
    bit [4:0] sum;
    `uvm_object_utils(adder_item)
    function new(string name = "adder_item");
      super.new(name);
    endfunction
  endclass

  class adder_seq extends uvm_sequence #(adder_item);
    `uvm_object_utils(adder_seq)
    function new(string name = "adder_seq");
      super.new(name);
    endfunction
    task body();
      repeat (20) begin
        req = adder_item::type_id::create("req");
        start_item(req);
        if (!req.randomize()) `uvm_error("SEQ", "randomize failed")
        finish_item(req);
      end
    endtask
  endclass

  class adder_driver extends uvm_driver #(adder_item);
    `uvm_component_utils(adder_driver)
    virtual adder_if vif;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual adder_if)::get(this, "", "vif", vif))
        `uvm_fatal("DRV", "no vif")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        seq_item_port.get_next_item(req);
        @(posedge vif.clk);
        vif.a <= req.a;
        vif.b <= req.b;
        @(negedge vif.clk);
        seq_item_port.item_done();
      end
    endtask
  endclass

  class adder_monitor extends uvm_monitor;
    `uvm_component_utils(adder_monitor)
    virtual adder_if vif;
    uvm_analysis_port #(adder_item) ap;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual adder_if)::get(this, "", "vif", vif))
        `uvm_fatal("MON", "no vif")
    endfunction
    task run_phase(uvm_phase phase);
      adder_item t;
      forever begin
        @(negedge vif.clk);
        if ($isunknown({vif.a, vif.b})) continue;
        t = adder_item::type_id::create("t");
        t.a = vif.a;
        t.b = vif.b;
        t.sum = vif.sum;
        ap.write(t);
      end
    endtask
  endclass

  class adder_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(adder_scoreboard)
    uvm_analysis_imp #(adder_item, adder_scoreboard) imp;
    int pass, fail;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
    endfunction
    function void write(adder_item t);
      bit [4:0] exp = t.a + t.b;
      if (t.sum === exp) pass++;
      else begin
        fail++;
        `uvm_error("SCB", $sformatf("a=%0d b=%0d sum=%0d exp=%0d",
                                    t.a, t.b, t.sum, exp))
      end
    endfunction
    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("PASS=%0d FAIL=%0d", pass, fail), UVM_NONE)
    endfunction
  endclass

  class adder_agent extends uvm_agent;
    `uvm_component_utils(adder_agent)
    uvm_sequencer #(adder_item) sqr;
    adder_driver drv;
    adder_monitor mon;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      sqr = uvm_sequencer#(adder_item)::type_id::create("sqr", this);
      drv = adder_driver::type_id::create("drv", this);
      mon = adder_monitor::type_id::create("mon", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  class adder_env extends uvm_env;
    `uvm_component_utils(adder_env)
    adder_agent agt;
    adder_scoreboard scb;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agt = adder_agent::type_id::create("agt", this);
      scb = adder_scoreboard::type_id::create("scb", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.imp);
    endfunction
  endclass

  class adder_test extends uvm_test;
    `uvm_component_utils(adder_test)
    adder_env env;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = adder_env::type_id::create("env", this);
    endfunction
    task run_phase(uvm_phase phase);
      adder_seq seq = adder_seq::type_id::create("seq");
      phase.raise_objection(this);
      seq.start(env.agt.sqr);
      phase.drop_objection(this);
    endtask
  endclass
endpackage

// ---------- Top ----------
module tb_top;
  import uvm_pkg::*;
  import adder_pkg::*;

  logic clk = 0;
  always #5 clk = ~clk;

  adder_if vif(clk);
  adder dut(.a(vif.a), .b(vif.b), .sum(vif.sum));

  initial begin
    uvm_config_db#(virtual adder_if)::set(null, "*", "vif", vif);
    run_test("adder_test");
  end
endmodule