// tasks_stream.sv - claude stream source / sink BFM (SV, Icarus-safe).
//
// The stream rules are in .agents/IP_SPEC_stream.md; the BFM is described in
// its "Verification" section and in .agents/IP_SPEC_skid_buffer.md.
// `include this file inside a test-bench module (no interface, no classes, no
// queues: Icarus 12 runs it). It adds a source engine, a sink engine and the
// tasks that steer them.
// Icarus (OSS CAD Suite 13.0-devel, 2026-11-29): no string-valued ?: as a task
// argument (ivl assertion in draw_eval_vec4); use if / else instead. The code also
// avoids continue / return and $fgets into a string, which older Icarus rejects.
// On Verilator 5.043, $sscanf returns -1 when the input ends before the format does, so
// lines are split by counting fields first (str_n_fields). (A comment must not start with
// the tool's name: it is read as a directive.)
//
// Required in the including scope:
//   parameters (int unsigned)  DW, UW, IW, HAS_KEEP   (stream parameters)
//   logic clk, rst_n                                 clock, sync active-low reset
//
// Declared here for the including scope (connect them to the DUT):
//   source side, the BFM drives the DUT input:
//     src_tvalid, src_tdata [DW-1:0], src_tlast, src_tuser [StrUwP-1:0],
//     src_tid [StrIwP-1:0], src_tkeep [StrKwP-1:0]; src_tready comes from the DUT
//   sink side, the BFM takes the DUT output:
//     snk_tready (BFM drives it); snk_tvalid, snk_tdata, snk_tlast, snk_tuser,
//     snk_tid, snk_tkeep come from the DUT
//   StrUwP / StrIwP / StrKwP = max(UW, 1), max(IW, 1), tkeep width or 1: absent
//   optional signals are 1 bit and driven 0 (IP_SPEC_skid_buffer.md, D-S1).
//
// Source engine (every rising edge): a beat is presented when src_next <
// src_total, held (with its payload) until src_tready, then the next one. Before
// each new beat it idles for a cycle with probability src_gap_pct %. Beat
// content: src_mode 0 = pseudo-random (seed str_seed), 1 = walking ones / zeros
// (every bit of every field toggles both ways), 2 = str_vec[] loaded from a
// vector file (stream_load_vectors). Absent optional inputs (UW = 0, IW = 0,
// HAS_KEEP = 0) carry random bits, which the DUT must ignore; the sink expects
// the absent outputs to be 0.
//
// Sink engine: snk_tready from snk_mode 0 = ready with probability
// (100 - snk_stall_pct) %, 1 = toggling every cycle. Every received beat is
// compared with the beat the source sent under the same index (identity DUTs:
// skid buffer, FIFOs; a DUT that transforms data is checked by writing the
// output with stream_open_out and comparing files in Python,
// claude_stream_vec.py). Protocol checks on the DUT output (IP_SPEC_stream.md
// handshake rules 3 and 5, tkeep packed rule): tvalid low in reset; once tvalid
// is high it stays high with a stable payload until tready.
//
// Counters: src_next, src_sent (beats accepted by the DUT), snk_recv (beats
// received), str_errors (mismatches and protocol violations, each printed as a
// FAIL line). stream_restart(base) sets all three to base (call it in reset:
// beats held by the DUT are lost by the reset, the next test starts at base).

// Deviation: tasks and engines defined in a standalone file for `include inside TB modules.

`ifndef CLAUDE_STREAM_VEC_MAX
`define CLAUDE_STREAM_VEC_MAX 4096
`endif

localparam int unsigned StrUwP = (UW > 0) ? UW : 1;
localparam int unsigned StrIwP = (IW > 0) ? IW : 1;
localparam int unsigned StrKw  = (HAS_KEEP != 0) ? DW / 8 : 0;
localparam int unsigned StrKwP = (StrKw > 0) ? StrKw : 1;
// Packed beat: {tkeep, tid, tuser, tlast, tdata} at the padded widths.
localparam int unsigned StrBw  = DW + 1 + StrUwP + StrIwP + StrKwP;
localparam int unsigned StrWords = (DW + 31) / 32;

// Stream signals (see the header).
logic              src_tvalid, src_tready, src_tlast;
logic [DW-1:0]     src_tdata;
logic [StrUwP-1:0] src_tuser;
logic [StrIwP-1:0] src_tid;
logic [StrKwP-1:0] src_tkeep;
logic              snk_tvalid, snk_tready, snk_tlast;
logic [DW-1:0]     snk_tdata;
logic [StrUwP-1:0] snk_tuser;
logic [StrIwP-1:0] snk_tid;
logic [StrKwP-1:0] snk_tkeep;

int unsigned src_next;       // index of the next beat to present
int unsigned src_sent;       // beats accepted by the DUT
int unsigned src_total;      // the source sends while src_next < src_total
int unsigned src_gap_pct;    // idle-cycle probability (%) before a new beat
int unsigned src_mode;       // 0 random, 1 walking, 2 vector file
int unsigned snk_recv;       // beats received
int unsigned snk_mode;       // 0 random stall, 1 toggle
int unsigned snk_stall_pct;  // stall probability (%), snk_mode 0
int unsigned str_errors;     // mismatches and protocol violations
logic [31:0] str_seed;       // beat-content seed (src_mode 0)
logic [31:0] src_rng;        // gap generator state
logic [31:0] snk_rng;        // stall generator state
integer      str_out_fd;     // output vector file (0 = none)

// Vector-file beats (src_mode 2), packed as StrBw.
logic [StrBw-1:0] str_vec [0:`CLAUDE_STREAM_VEC_MAX-1];
int unsigned      str_vec_n;

// ---------------------------------------------------------------------------
// Beat content
// ---------------------------------------------------------------------------
function automatic logic [31:0] str_xs32(input logic [31:0] x);
  logic [31:0] v;
  v = x;
  v = v ^ (v << 13);
  v = v ^ (v >> 17);
  v = v ^ (v << 5);
  str_xs32 = v;
endfunction

function automatic logic [StrBw-1:0] str_pack(input logic [DW-1:0] d, input logic l,
                                             input logic [StrUwP-1:0] u,
                                             input logic [StrIwP-1:0] i,
                                             input logic [StrKwP-1:0] k);
  str_pack = {k, i, u, l, d};
endfunction

// Beat number idx of the source sequence (src_mode 0 / 1 / 2).
function automatic logic [StrBw-1:0] str_beat(input int unsigned idx, input int unsigned mode,
                                             input logic [31:0] seed);
  logic [31:0]       h;
  logic [DW-1:0]     d;
  logic              l;
  logic [StrUwP-1:0] u;
  logic [StrIwP-1:0] i;
  logic [StrKwP-1:0] k;
  int unsigned       n, w, lanes;
  d = '0;
  u = '0;
  i = '0;
  k = '0;
  if (mode == 2) begin
    str_beat = (idx < str_vec_n) ? str_vec[idx] : '0;
  end else begin
    if (mode == 1) begin
      // Walking one on even beats, walking zero on odd beats, per field.
      for (n = 0; n < DW; n++) d[n] = (n == ((idx / 2) % DW));
      if (idx % 2 == 1) d = ~d;
      for (n = 0; n < StrUwP; n++) u[n] = (n == ((idx / 2) % StrUwP)) ^ (idx % 2 == 1);
      for (n = 0; n < StrIwP; n++) i[n] = (n == ((idx / 2) % StrIwP)) ^ (idx % 2 == 1);
      l = (idx % 4 == 3);
      h = idx;
    end else begin
      h = str_xs32(str_xs32((seed ^ (idx * 32'h9e37_79b9)) | 32'h1));
      l = (h[2:0] == 3'd0);              // frames of 8 beats on average
      for (w = 0; w < StrWords; w++) begin
        h = str_xs32(h);
        for (n = 0; n < 32; n++) begin
          if (w * 32 + n < DW) d[w * 32 + n] = h[n];
        end
      end
      h = str_xs32(h);
      for (n = 0; n < StrUwP; n++) u[n] = h[n % 32];
      h = str_xs32(h);
      for (n = 0; n < StrIwP; n++) i[n] = h[n % 32];
      h = str_xs32(h);
    end
    // tkeep: all lanes, except a tlast beat (1 .. all lanes, contiguous from 0).
    if (StrKw > 0) begin
      lanes = l ? (1 + (h % StrKw)) : StrKw;
      for (n = 0; n < StrKwP; n++) k[n] = (n < lanes);
    end
    if (UW == 0) u = '0;
    if (IW == 0) i = '0;
    str_beat = str_pack(d, l, u, i, k);
  end
endfunction

// ---------------------------------------------------------------------------
// Source engine
// ---------------------------------------------------------------------------
always @(posedge clk) begin : p_stream_src
  logic [StrBw-1:0] b;
  logic             gap;
  if (!rst_n) begin
    src_tvalid <= 1'b0;
    src_tdata  <= '0;
    src_tlast  <= 1'b0;
    src_tuser  <= '0;
    src_tid    <= '0;
    src_tkeep  <= '0;
  end else begin
    if (src_tvalid && src_tready) src_sent = src_sent + 1;
    if (!src_tvalid || src_tready) begin
      src_rng = str_xs32(src_rng);
      gap = (src_rng % 100) < src_gap_pct;
      if (src_next < src_total && !gap) begin
        b = str_beat(src_next, src_mode, str_seed);
        {src_tkeep, src_tid, src_tuser, src_tlast, src_tdata} <= b;
        // Absent optional inputs carry random bits: the DUT must ignore them (D-S1).
        if (UW == 0) src_tuser <= src_rng[8];
        if (IW == 0) src_tid <= src_rng[9];
        if (StrKw == 0) src_tkeep <= src_rng[10];
        src_tvalid <= 1'b1;
        src_next = src_next + 1;
      end else begin
        src_tvalid <= 1'b0;
      end
    end
  end
end

// ---------------------------------------------------------------------------
// Sink engine and output checks
// ---------------------------------------------------------------------------
logic             snk_hold;      // last edge: tvalid high, tready low
logic [StrBw-1:0] snk_hold_beat; // ... with this payload

always @(posedge clk) begin : p_stream_snk
  logic [StrBw-1:0] got, exp;
  got = str_pack(snk_tdata, snk_tlast, snk_tuser, snk_tid, snk_tkeep);
  if (!rst_n) begin
    snk_tready <= 1'b0;
    snk_hold   = 1'b0;
  end else begin
    // Rule 3: once tvalid is high it stays high, payload stable, until tready.
    if (snk_hold && (snk_tvalid !== 1'b1 || got !== snk_hold_beat)) begin
      $display("FAIL [tasks_stream] t=%0t: output beat %0d changed or dropped before tready",
               $time, snk_recv);
      str_errors = str_errors + 1;
    end
    if (snk_tvalid === 1'b1 && snk_tready === 1'b1) begin
      exp = str_beat(snk_recv, src_mode, str_seed);
      if (got !== exp) begin
        $display("FAIL [tasks_stream] t=%0t: beat %0d got 0x%0h, expected 0x%0h",
                 $time, snk_recv, got, exp);
        str_errors = str_errors + 1;
      end
      if (StrKw > 0 && snk_tlast !== 1'b1 && snk_tkeep !== {StrKwP{1'b1}}) begin
        $display("FAIL [tasks_stream] t=%0t: beat %0d partial tkeep 0x%0h without tlast",
                 $time, snk_recv, snk_tkeep);
        str_errors = str_errors + 1;
      end
      if (str_out_fd != 0) stream_write_beat(got);
      snk_recv = snk_recv + 1;
    end
    snk_hold      = (snk_tvalid === 1'b1) && (snk_tready !== 1'b1);
    snk_hold_beat = got;
    snk_rng = str_xs32(snk_rng);
    if (snk_mode == 1) snk_tready <= ~snk_tready;
    else snk_tready <= (snk_rng % 100) >= snk_stall_pct;
  end
end

// Rule 5: tvalid low while reset is active (from the second edge in reset on).
logic str_rst_q;
always @(posedge clk) begin : p_stream_rst
  if (!rst_n && !str_rst_q && snk_tvalid === 1'b1) begin
    $display("FAIL [tasks_stream] t=%0t: output tvalid high during reset", $time);
    str_errors = str_errors + 1;
  end
  str_rst_q <= rst_n;
end

// ---------------------------------------------------------------------------
// Tasks
// ---------------------------------------------------------------------------

// Initial state (call once at time 0, before the first clock edge).
task automatic stream_init(input logic [31:0] seed);
  src_next      = 0;
  src_sent      = 0;
  src_total     = 0;
  src_gap_pct   = 0;
  src_mode      = 0;
  snk_recv      = 0;
  snk_mode      = 0;
  snk_stall_pct = 0;
  str_errors    = 0;
  str_seed      = seed | 32'h1;
  src_rng       = str_xs32(seed ^ 32'h5bd1_e995) | 32'h1;
  snk_rng       = str_xs32(seed ^ 32'h1b87_3593) | 32'h1;
  str_out_fd    = 0;
  str_vec_n     = 0;
  snk_hold      = 1'b0;
  str_rst_q     = 1'b1;  // the first edge in reset is not checked
endtask

// Restart the beat numbering at base (in reset, or with both sides idle).
task automatic stream_restart(input int unsigned base);
  src_next  = base;
  src_sent  = base;
  src_total = base;
  snk_recv  = base;
endtask

// Queue n more beats (on top of any still queued) and wait until the sink has
// them all (timeout in cycles).
task automatic stream_run(input int unsigned n, input int unsigned timeout);
  int unsigned c;
  logic        timed_out;
  src_total = src_total + n;
  c = 0;
  timed_out = 1'b0;
  while (snk_recv < src_total && !timed_out) begin
    @(posedge clk);
    c = c + 1;
    if (c > timeout) begin
      $display("FAIL [tasks_stream] timeout: %0d of %0d beats received (%0d accepted)",
               snk_recv, src_total, src_sent);
      str_errors = str_errors + 1;
      timed_out = 1'b1;
    end
  end
endtask

// Wait n clock edges.
task automatic stream_wait(input int unsigned n);
  repeat (n) @(posedge clk);
endtask

// Parse a hex token into a StrBw-wide value (ok = 0 on a bad digit). A task, not a
// function with an output argument (older Icarus releases reject those).
task automatic str_hex(input string s, output logic [StrBw-1:0] v, output logic ok);
  int unsigned n;
  byte         c;
  v  = '0;
  ok = (s.len() > 0);
  for (n = 0; n < s.len(); n++) begin
    c = s[n];
    v = v << 4;
    if (c >= "0" && c <= "9") v[3:0] = c - "0";
    else if (c >= "a" && c <= "f") v[3:0] = c - "a" + 10;
    else if (c >= "A" && c <= "F") v[3:0] = c - "A" + 10;
    else ok = 1'b0;
  end
endtask

// Number of whitespace-separated fields in s (space, tab, CR, LF).
function automatic int str_n_fields(input string s);
  int  n;
  byte c;
  logic in_f;
  n    = 0;
  in_f = 1'b0;
  for (int k = 0; k < s.len(); k++) begin
    c = s[k];
    if (c == " " || c == "\t" || c == "\n" || c == "\r" || c == 0) begin
      in_f = 1'b0;
    end else if (!in_f) begin
      in_f = 1'b1;
      n    = n + 1;
    end
  end
  str_n_fields = n;
endfunction

// Load a claude stream vector file into str_vec[] (src_mode 2). Checks the magic
// line and the DW / UW / IW / HAS_KEEP of the header against the bench.
task automatic stream_load_vectors(input string path);
  integer           fd, r, dw, uw, iw, kp, w, fl, sg, cx, ln;
  string            line, f0, f1, f2, f3, f4, fmt;
  // $fgets reads into a reg buffer, then a string (Icarus 12 rejects a string
  // as $fgets's first argument). 1024 characters per line is plenty.
  logic [8*1024-1:0] line_r;
  logic [StrBw-1:0] d, l, u, i, k;
  logic             ok, ok1, ok2, ok3, ok4;
  int unsigned      want, got_hdr;
  fd = $fopen(path, "r");
  if (fd == 0) begin
    $display("FAIL [tasks_stream] cannot open vector file %s", path);
    str_errors = str_errors + 1;
  end else begin
    str_vec_n = 0;
    got_hdr   = 0;
    want      = 2 + (UW > 0) + (IW > 0) + (HAS_KEEP != 0);
    r = $fgets(line_r, fd);
    line = string'(line_r);
    if (line != "# claude stream vectors v1\n" && line != "# claude stream vectors v1") begin
      $display("FAIL [tasks_stream] %s: not a claude stream vector file", path);
      str_errors = str_errors + 1;
    end
    while ($fgets(line_r, fd) > 0) begin
      line = string'(line_r);
      if (line.len() > 0 && line[0] == "#") begin
        // The header layout is fixed (claude_stream_vec.py FMT_KEYS); one format string.
        r = $sscanf(line, "# FMT=%s W=%d FRAC_W=%d SIGNED=%d CPLX=%d LANES=%d DW=%d UW=%d IW=%d HAS_KEEP=%d",
                    fmt, w, fl, sg, cx, ln, dw, uw, iw, kp);
        if (r == 10) begin
          got_hdr = 1;
          if (dw != DW || uw != UW || iw != IW || kp != HAS_KEEP) begin
            $display("FAIL [tasks_stream] %s: header DW/UW/IW/HAS_KEEP %0d/%0d/%0d/%0d, bench %0d/%0d/%0d/%0d",
                     path, dw, uw, iw, kp, DW, UW, IW, HAS_KEEP);
            str_errors = str_errors + 1;
          end
        end
      end else begin
        // Count the fields first, then $sscanf exactly that many: Verilator returns -1
        // (not the number matched) when the line runs out before the format does.
        r = str_n_fields(line);
        case (r)
          1:       r = $sscanf(line, "%s", f0);
          2:       r = $sscanf(line, "%s %s", f0, f1);
          3:       r = $sscanf(line, "%s %s %s", f0, f1, f2);
          4:       r = $sscanf(line, "%s %s %s %s", f0, f1, f2, f3);
          5:       r = $sscanf(line, "%s %s %s %s %s", f0, f1, f2, f3, f4);
          default: ;                                    // 0 (blank) or > 5 (bad line)
        endcase
        if (r <= 0) begin
          // blank line: skipped
        end else if (r != want || got_hdr == 0 || str_vec_n >= `CLAUDE_STREAM_VEC_MAX) begin
          $display("FAIL [tasks_stream] %s: bad beat line '%s'", path, line);
          str_errors = str_errors + 1;
        end else begin
          str_hex(f0, d, ok);
          str_hex(f1, l, ok1);
          u = '0;
          i = '0;
          k = '0;
          ok2 = 1'b1;
          ok3 = 1'b1;
          ok4 = 1'b1;
          r = 2;
          if (UW > 0) begin
            if (r == 2) str_hex(f2, u, ok2);
            else        str_hex(f3, u, ok2);
            r = r + 1;
          end
          if (IW > 0) begin
            if (r == 2)      str_hex(f2, i, ok3);
            else if (r == 3) str_hex(f3, i, ok3);
            else             str_hex(f4, i, ok3);
            r = r + 1;
          end
          if (HAS_KEEP != 0) begin
            if (r == 2)      str_hex(f2, k, ok4);
            else if (r == 3) str_hex(f3, k, ok4);
            else             str_hex(f4, k, ok4);
          end
          if (!(ok && ok1 && ok2 && ok3 && ok4)) begin
            $display("FAIL [tasks_stream] %s: bad hex in '%s'", path, line);
            str_errors = str_errors + 1;
          end
          str_vec[str_vec_n] = str_pack(d[DW-1:0], l[0], u[StrUwP-1:0], i[StrIwP-1:0],
                                        k[StrKwP-1:0]);
          str_vec_n = str_vec_n + 1;
        end
      end
    end
    $fclose(fd);
    if (got_hdr == 0) begin
      $display("FAIL [tasks_stream] %s: no format header line", path);
      str_errors = str_errors + 1;
    end
  end
endtask

// Write every received beat to a vector file (header with the bench's widths).
task automatic stream_open_out(input string path);
  str_out_fd = $fopen(path, "w");
  if (str_out_fd == 0) begin
    $display("FAIL [tasks_stream] cannot create %s", path);
    str_errors = str_errors + 1;
  end else begin
    $fdisplay(str_out_fd, "# claude stream vectors v1");
    $fdisplay(str_out_fd, "# fields: tdata tlast tuser tid tkeep   (hex, no 0x; tuser/tid/tkeep only if present)");
    $fdisplay(str_out_fd, "# FMT=FIXED W=%0d FRAC_W=0 SIGNED=0 CPLX=0 LANES=1 DW=%0d UW=%0d IW=%0d HAS_KEEP=%0d",
              DW, DW, UW, IW, HAS_KEEP);
  end
endtask

task automatic stream_write_beat(input logic [StrBw-1:0] b);
  logic [DW-1:0]     d;
  logic              l;
  logic [StrUwP-1:0] u;
  logic [StrIwP-1:0] i;
  logic [StrKwP-1:0] k;
  {k, i, u, l, d} = b;
  $fwrite(str_out_fd, "%h %0d", d, l);
  if (UW > 0) $fwrite(str_out_fd, " %h", u);
  if (IW > 0) $fwrite(str_out_fd, " %h", i);
  if (HAS_KEEP != 0) $fwrite(str_out_fd, " %h", k);
  $fwrite(str_out_fd, "\n");
endtask

task automatic stream_close_out();
  if (str_out_fd != 0) $fclose(str_out_fd);
  str_out_fd = 0;
endtask
