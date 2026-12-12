// fifo_uvm_model_api.svh - The behavioural model of the fifo_sync_<proto> UVM benches: the
// fifo_model instance u_model (design/behavioral/fifo_model.sv, the directed benches' model)
// and fifo_model_api_c, the class through which fifo_uvm_pkg's scoreboard calls it.
//
// Included inside each top tb_fifo_uvm_<proto>.sv, after the DUT (a class in the top may name
// u_model; a class in the package may not, hence fifo_uvm_pkg::fifo_model_api). The top sets
// uvm_config_db "fifo_model" to u_model_api before run_test(). Needs the top's DATA_W ...
// HAS_DMA parameters and pin nets (n_*, s_*); test_mode_i is tied 0 (functional mode).

  fifo_model #(
    .DATA_W   (DATA_W),
    .DEPTH    (DEPTH),
    .BUS_SIDE (BUS_SIDE),
    .FWFT     (FWFT),
    .MEM_STYLE(MEM_STYLE),
    .ECC_EN   (ECC_EN),
    .HAS_DMA  (HAS_DMA)
  ) u_model (
    .clk            (clk),
    .fifo_wr_en     (n_wr_en),
    .fifo_wr_data   (n_wr_data),
    .fifo_full      (n_full),
    .fifo_rd_en     (n_rd_en),
    .fifo_rd_data   (n_rd_data),
    .fifo_empty     (n_empty),
    .fifo_ecc_uncorr(n_unc),
    .irq_o          (s_irq),
    .dbg_freeze_i   (s_frz),
    .idle_o         (s_idle),
    .dma_tx_req_o   (s_tx_req),
    .dma_tx_ack_i   (s_tx_ack),
    .dma_rx_req_o   (s_rx_req),
    .dma_rx_ack_i   (s_rx_ack),
    .test_mode_i    (1'b0)
  );

  class fifo_model_api_c extends fifo_model_api;
    task sb_wr(int unsigned acc, int unsigned a, logic [63:0] d, bit [7:0] s, logic err);
      u_model.sb_wr(acc, a, d[DATA_W-1:0], s[DATA_W/8-1:0], err);
    endtask

    task sb_rd_beat(int s, int unsigned a, logic [63:0] d, logic err);
      u_model.sb_rd_beat(s, a, d[DATA_W-1:0], err);
    endtask

    task sb_pins();
      u_model.sb_pins();
    endtask

    task sb_native(int ncyc, logic wr_en, logic [63:0] wr_data, logic full, logic rd_en,
                   logic [63:0] rd_data, logic empty, logic ecc_uncorr);
      u_model.sb_native(ncyc, wr_en, wr_data[DATA_W-1:0], full, rd_en, rd_data[DATA_W-1:0],
                        empty, ecc_uncorr);
    endtask

    task sb_end();
      u_model.sb_end();
    endtask

    task m_reset();
      u_model.m_reset();
    endtask

    function void set_knobs(bit amb_ok, bit settled, bit chk_idle, bit dma_pop);
      u_model.amb_ok   = amb_ok;
      u_model.settled  = settled;
      u_model.chk_idle = chk_idle;
      u_model.dma_pop  = dma_pop;
    endfunction

    function void set_dma_stat(bit [1:0] v);
      u_model.m_dma_stat = v;
    endfunction

    function int unsigned cyc();
      return u_model.cyc;
    endfunction

    function int unsigned m_n();
      return u_model.m_n();
    endfunction

    function int unsigned fails();
      return u_model.fails;
    endfunction

    function string last_msg();
      return u_model.last_msg;
    endfunction

    function int unsigned last_kind();
      return u_model.last_kind;
    endfunction

    function logic [6:0] m_irq_status();
      return u_model.m_irq_status();
    endfunction

    function logic [6:0] m_irq_en();
      return u_model.m_irq_en;
    endfunction

    function logic m_tx_req();
      return u_model.m_tx_req();
    endfunction

    function logic m_rx_req();
      return u_model.m_rx_req();
    endfunction

    function int unsigned cnt(string name);
      case (name)
        "push":    return u_model.c_push;
        "pop":     return u_model.c_pop;
        "npush":   return u_model.c_npush;
        "npop":    return u_model.c_npop;
        "full":    return u_model.c_full;
        "ovf":     return u_model.c_ovf;
        "unf":     return u_model.c_unf;
        "err":     return u_model.c_err;
        "peek":    return u_model.c_peek;
        "frz":     return u_model.c_frz;
        "clr":     return u_model.c_clr;
        "soft":    return u_model.c_soft;
        "corr":    return u_model.c_corr;
        "unc":     return u_model.c_unc;
        "dma":     return u_model.c_dma;
        "idle":    return u_model.c_idle;
        "irq":     return u_model.c_irq;
        "amb_pop": return u_model.c_amb_pop;
        "amb_unf": return u_model.c_amb_unf;
        default:   $fatal(1, "fifo_model_api_c::cnt: no counter c_%s", name);
      endcase
      return 0;
    endfunction
  endclass : fifo_model_api_c

  fifo_model_api_c u_model_api;
