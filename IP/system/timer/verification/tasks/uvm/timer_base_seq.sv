// timer_base_seq.sv — UVM sequences for Timer APB4 testbench.
//
// Contains:
//   timer_base_seq    : abstract base; provides helper tasks write_reg/read_reg
//   timer_reg_rw_seq  : write CTRL and LOAD, read back and verify
//   timer_irq_seq     : one-shot count with IRQ_ENABLE[0] = 1, poll IRQ_STATUS until
//                       UNDERFLOW = 1, then W1C
//
// Register map (APB byte addresses; doc/spec.md, standard block IP_SPEC_sideband.md):
//   CTRL       @ 0x000   EN[0], MODE[1], PRESCALE[11:4], RESTART[12], SNAPSHOT[14]
//   STATUS     @ 0x004   ACTIVE[1]
//   LOAD       @ 0x008
//   COUNT      @ 0x00C
//   IRQ_STATUS @ 0xFD0   UNDERFLOW[0] sticky, W1C
//   IRQ_ENABLE @ 0xFD4
//
// NOTE: Requires a UVM-capable simulator (VCS, Questasim, or Riviera-PRO).
//       Not compatible with Icarus Verilog or GHDL.

// =============================================================================
// timer_base_seq
// =============================================================================
class timer_base_seq extends uvm_sequence #(timer_seq_item);

  `uvm_object_utils(timer_base_seq)

  // Register address constants
  localparam logic [11:0] ADDR_CTRL   = 12'h000;
  localparam logic [11:0] ADDR_STATUS = 12'h004;
  localparam logic [11:0] ADDR_LOAD   = 12'h008;
  localparam logic [11:0] ADDR_COUNT  = 12'h00C;
  localparam logic [11:0] ADDR_IRQ_STATUS = 12'hFD0;
  localparam logic [11:0] ADDR_IRQ_ENABLE = 12'hFD4;

  function new(string name = "timer_base_seq");
    super.new(name);
  endfunction

  // -------------------------------------------------------------------------
  // write_reg — send a single APB write transaction
  // -------------------------------------------------------------------------
  task write_reg(input logic [11:0] addr,
                 input logic [31:0] data,
                 input logic [3:0]  strb = 4'hF);
    timer_seq_item item;
    `uvm_create(item)
    item.addr  = addr;
    item.data  = data;
    item.strb  = strb;
    item.write = 1'b1;
    `uvm_send(item)
    `uvm_info("SEQ",
      $sformatf("write_reg addr=0x%03X data=0x%08X strb=0x%X",
                addr, data, strb),
      UVM_MEDIUM)
  endtask

  // -------------------------------------------------------------------------
  // read_reg — send a single APB read transaction; returns data in rdata_out
  // -------------------------------------------------------------------------
  task read_reg(input  logic [11:0] addr,
                output logic [31:0] rdata_out);
    timer_seq_item item;
    `uvm_create(item)
    item.addr  = addr;
    item.write = 1'b0;
    item.strb  = 4'h0;
    `uvm_send(item)
    rdata_out = item.rdata;
    `uvm_info("SEQ",
      $sformatf("read_reg  addr=0x%03X rdata=0x%08X", addr, item.rdata),
      UVM_MEDIUM)
  endtask

  virtual task body();
    // Base class body is empty; override in derived sequences
  endtask

endclass : timer_base_seq


// =============================================================================
// timer_reg_rw_seq
//
// 1. Write CTRL = 0xA01  (EN=1, MODE=0, PRESCALE=0xA0)
// 2. Write LOAD = 8
// 3. Read  back CTRL — compare against expected 0xA01
// 4. Read  back LOAD — compare against expected 8
// =============================================================================
class timer_reg_rw_seq extends timer_base_seq;

  `uvm_object_utils(timer_reg_rw_seq)

  function new(string name = "timer_reg_rw_seq");
    super.new(name);
  endfunction

  task body();
    logic [31:0] rdata;

    `uvm_info("SEQ", "--- timer_reg_rw_seq START ---", UVM_LOW)

    // Write CTRL: EN[0]=1, PRESCALE[11:4]=0xA0  =>  0x0000_0A01
    write_reg(ADDR_CTRL, 32'h0000_0A01);

    // Write LOAD: VALUE = 8
    write_reg(ADDR_LOAD, 32'h0000_0008);

    // Read back CTRL
    read_reg(ADDR_CTRL, rdata);
    if (rdata !== 32'h0000_0A01) begin
      `uvm_error("SEQ",
        $sformatf("timer_reg_rw_seq: CTRL mismatch exp=0x00000A01 got=0x%08X",
                  rdata))
    end else begin
      `uvm_info("SEQ", "CTRL read-back PASS", UVM_LOW)
    end

    // Read back LOAD
    read_reg(ADDR_LOAD, rdata);
    if (rdata !== 32'h0000_0008) begin
      `uvm_error("SEQ",
        $sformatf("timer_reg_rw_seq: LOAD mismatch exp=0x00000008 got=0x%08X",
                  rdata))
    end else begin
      `uvm_info("SEQ", "LOAD read-back PASS", UVM_LOW)
    end

    `uvm_info("SEQ", "--- timer_reg_rw_seq END ---", UVM_LOW)
  endtask

endclass : timer_reg_rw_seq


// =============================================================================
// timer_irq_seq
//
// 1. Write CTRL = 0 (stop the counter timer_reg_rw_seq left running)
// 2. Write LOAD = 4, IRQ_ENABLE = 1, IRQ_STATUS = 1 (clear an earlier underflow)
// 3. Write CTRL = 0x3  (EN=1, MODE=1 one-shot: a single underflow)
// 4. Poll IRQ_STATUS[UNDERFLOW] (bit 0) for up to 200 read iterations
// 5. If seen: W1C — write IRQ_STATUS = 0x1 to clear; verify cleared
// 6. If timeout: report uvm_error
// =============================================================================
class timer_irq_seq extends timer_base_seq;

  `uvm_object_utils(timer_irq_seq)

  // Maximum number of IRQ_STATUS polls before declaring a timeout
  int unsigned max_poll = 200;

  function new(string name = "timer_irq_seq");
    super.new(name);
  endfunction

  task body();
    logic [31:0] rdata;
    int unsigned poll_count;
    bit          irq_seen;

    `uvm_info("SEQ", "--- timer_irq_seq START ---", UVM_LOW)

    write_reg(ADDR_CTRL, 32'h0000_0000);
    write_reg(ADDR_LOAD, 32'h0000_0004);
    write_reg(ADDR_IRQ_ENABLE, 32'h0000_0001);
    write_reg(ADDR_IRQ_STATUS, 32'h0000_0001);

    // One-shot: EN[0]=1, MODE[1]=1 => 0x3 (one underflow, no re-fire after the W1C)
    write_reg(ADDR_CTRL, 32'h0000_0003);

    irq_seen   = 1'b0;
    poll_count = 0;

    while (poll_count < max_poll) begin
      read_reg(ADDR_IRQ_STATUS, rdata);
      if (rdata[0]) begin
        irq_seen = 1'b1;
        `uvm_info("SEQ",
          $sformatf("IRQ seen after %0d polls, IRQ_STATUS=0x%08X",
                    poll_count + 1, rdata),
          UVM_LOW)
        break;
      end
      poll_count++;
    end

    if (!irq_seen) begin
      `uvm_error("SEQ",
        $sformatf("timer_irq_seq: UNDERFLOW not seen within %0d polls", max_poll))
    end else begin
      // W1C — write 1 to IRQ_STATUS[UNDERFLOW] to clear it
      write_reg(ADDR_IRQ_STATUS, 32'h0000_0001);

      read_reg(ADDR_IRQ_STATUS, rdata);
      if (rdata[0] !== 1'b0) begin
        `uvm_error("SEQ",
          $sformatf("timer_irq_seq: W1C failed, IRQ_STATUS=0x%08X still set",
                    rdata))
      end else begin
        `uvm_info("SEQ", "W1C clear PASS — UNDERFLOW bit cleared", UVM_LOW)
      end
    end

    `uvm_info("SEQ", "--- timer_irq_seq END ---", UVM_LOW)
  endtask

endclass : timer_irq_seq
