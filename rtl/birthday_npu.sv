`timescale 1ns/1ps
// BIRTHDAY-NPU: Tightened, synthesizable 32-bit edge NPU with an integrated
// snoop-coherent direct-mapped read cache (default 1 KiB = 256 x 32-bit words).
//
// Features:
//   - Multi-precision MAC datapath:
//       * INT8  (4x signed   8-bit packed/word -> INT32 dp4a accumulate)
//       * UINT8 (4x unsigned 8-bit packed/word -> INT32 dp4a accumulate)
//       * INT16 (2x signed  16-bit packed/word -> INT32 dp2a accumulate)
//       * FP16  (IEEE-754 binary16 mul/add, 2x packed/word)
//       * BF16  (Brain Float16 mul/add, 2x packed/word)
//   - Fused activations: NONE, ReLU, LeakyReLU (x >>> 3), Clamp INT8, Hard-Sigmoid.
//   - Operations (NPU_CFG[2:0]):
//       0: GEMM, 1: VEC_ADD, 2: VEC_MUL, 3: DOT, 4: ACT, 5: MAX, 6: REQUANT
//   - Integrated snoop-coherent cache (CACHE_LINES words, write-through on C
//     writes, 1-cycle hit bypass for reused A/B tensor words during GEMM).
//
// MMIO Map (word-aligned offset within 0x0400_xxxx):
//   0x00: NPU_CTRL         (W b0=start, b2=irq_clr, b3=cache_inv; R b0=busy, b1=done, b2=irq)
//   0x04: NPU_CFG          ([2:0] op, [5:3] dtype, [8:6] act, [13:9] shift)
//   0x08: NPU_A_ADDR       (tensor A base)
//   0x0C: NPU_B_ADDR       (tensor B base)
//   0x10: NPU_C_ADDR       (tensor C base)
//   0x14: NPU_BIAS_ADDR    (optional bias base; 0 = disabled)
//   0x18: NPU_M            (rows or vector length in 32-bit words)
//   0x1C: NPU_N            (cols for GEMM)
//   0x20: NPU_K            (inner dim in packed 32-bit words)
//   0x24: NPU_RESULT       (scalar result for DOT/MAX, RO)
//   0x28: NPU_CYCLES       (cycles spent on last run, RO)
//   0x2C: NPU_MACS         (total MAC ops on last run, RO)
//   0x30: NPU_CACHE_HITS   (read cache hits on last run, RO)
//   0x34: NPU_CACHE_MISSES (read cache misses on last run, RO)
module birthday_npu #(
    parameter integer CACHE_LINES = 256,
    parameter integer TCM_WORDS   = 256 // 1 KiB local TCM (0x0400_1000..0x0400_13FF)
) (
    input  logic        clk,
    input  logic        rst_n,

    // Memory-mapped control/dispatch port (0x0400_00xx)
    input  logic        cmd_valid,
    input  logic        cmd_write,
    input  logic [7:0]  cmd_offset,
    input  logic [31:0] cmd_wdata,
    output logic [31:0] cmd_rdata,

    // Direct 1 KiB local TCM port (0x0400_1000..0x0400_13FF)
    input  logic        tcm_valid,
    input  logic        tcm_write,
    input  logic [9:0]  tcm_addr,
    input  logic [31:0] tcm_wdata,
    input  logic [3:0]  tcm_wstrb,
    output logic [31:0] tcm_rdata,

    // Unified shared memory master port
    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic        mem_req_write,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [3:0]  mem_req_wstrb,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata,

    // Snoop write-invalidate from APU crossbar (keeps NPU cache coherent with CPU/GPU)
    input  logic        snoop_inv_valid,
    input  logic [31:0] snoop_inv_addr,

    output logic        busy,
    output logic        done,
    output logic        irq_done
);
    localparam integer CIDX_W = (CACHE_LINES > 1) ? $clog2(CACHE_LINES) : 1;
    localparam integer CTAG_W = 32 - CIDX_W - 2;

    localparam logic [2:0] OP_GEMM    = 3'd0, OP_VEC_ADD = 3'd1, OP_VEC_MUL = 3'd2,
                           OP_DOT     = 3'd3, OP_ACT     = 3'd4, OP_MAX     = 3'd5,
                           OP_REQUANT = 3'd6;
    localparam logic [2:0] DT_INT8    = 3'd0, DT_UINT8   = 3'd1, DT_INT16   = 3'd2,
                           DT_FP16    = 3'd3, DT_BF16    = 3'd4;
    localparam logic [2:0] ACT_NONE   = 3'd0, ACT_RELU   = 3'd1, ACT_LEAKY  = 3'd2,
                           ACT_CLMP8  = 3'd3, ACT_HSIG   = 3'd4;

    typedef enum logic [2:0] {
        N_IDLE, N_RD_A, N_RD_B, N_RD_BIAS, N_COMPUTE, N_WR_C, N_FINISH
    } state_t;
    state_t state;

    // Compact integrated direct-mapped read cache (write-through on C stores)
    (* ram_style = "block" *) logic [31:0]       c_data [0:CACHE_LINES-1];
    (* ram_style = "block" *) logic [CTAG_W-1:0] c_tag  [0:CACHE_LINES-1];
    logic [CACHE_LINES-1:0]                      c_valid_q;

    // Integrated 1 KiB local TCM signals (0x0400_1000..0x0400_13FF)
    logic        cur_tcm_hit;
    logic [31:0] npu_tcm_rdata;
    logic        tcm_resp_unused;

    // MMIO registers
    logic [31:0] cfg_q, a_addr_q, b_addr_q, c_addr_q, bias_addr_q;
    logic [31:0] m_q, n_q, k_q;
    logic [31:0] result_q, cycles_q, macs_q, chits_q, cmiss_q;
    logic        busy_q, done_q, irq_pend_q, req_inflight_q;

    // Job state
    logic [31:0] mi_q, ni_q, ki_q;
    logic [31:0] a_val_q, b_val_q, acc_q, out_val_q;
    logic [15:0] fp_acc_q, fsum_t, bsum_t;
    logic [31:0] isum_t, new_max_t;

    logic [2:0]  op_f, dt_f, act_f;
    logic [4:0]  shift_f;
    logic        is_fp_dt, needs_b, is_scalar_op;
    assign op_f         = cfg_q[2:0];
    assign dt_f         = cfg_q[5:3];
    assign act_f        = cfg_q[8:6];
    assign shift_f      = cfg_q[13:9];
    assign is_fp_dt     = (dt_f == DT_FP16) || (dt_f == DT_BF16);
    assign needs_b      = (op_f != OP_ACT) && (op_f != OP_MAX) && (op_f != OP_REQUANT);
    assign is_scalar_op = (op_f == OP_DOT) || (op_f == OP_MAX);
    assign busy         = busy_q;
    assign done         = done_q;

    // Active memory address & cache lookup
    logic [31:0]       cur_addr;
    logic [CIDX_W-1:0] cur_idx, snp_idx;
    logic [CTAG_W-1:0] cur_tag;
    logic              cur_rd_state, cur_cache_hit;

    always_comb begin
        case (state)
            N_RD_A:    cur_addr = (op_f == OP_GEMM) ? (a_addr_q + ((mi_q * k_q + ki_q) << 2)) : (a_addr_q + (mi_q << 2));
            N_RD_B:    cur_addr = (op_f == OP_GEMM) ? (b_addr_q + ((ni_q * k_q + ki_q) << 2)) : (b_addr_q + (mi_q << 2));
            N_RD_BIAS: cur_addr = bias_addr_q + (ni_q << 2);
            N_WR_C:    cur_addr = (op_f == OP_GEMM) ? (c_addr_q + ((mi_q * n_q + ni_q) << 2))
                                                    : (is_scalar_op ? c_addr_q : (c_addr_q + (mi_q << 2)));
            default:   cur_addr = 32'd0;
        endcase
    end

    assign cur_idx       = cur_addr[CIDX_W+1:2];
    assign cur_tag       = cur_addr[31:CIDX_W+2];
    assign snp_idx       = snoop_inv_addr[CIDX_W+1:2];
    assign cur_rd_state  = (state == N_RD_A) || (state == N_RD_B) || (state == N_RD_BIAS);
    assign cur_cache_hit = cur_rd_state && !req_inflight_q && c_valid_q[cur_idx] && (c_tag[cur_idx] == cur_tag);

    // -------------------------------------------------------------------------
    // Synthesizable IEEE-754 FP16 & BF16 helpers
    // -------------------------------------------------------------------------
    function automatic logic [15:0] fp16_mul(input logic [15:0] a, input logic [15:0] b);
        logic sa, sb, sr;
        logic [4:0] ea, eb;
        logic [10:0] ma, mb;
        logic [21:0] prod;
        logic signed [7:0] es;
        begin
            sa = a[15]; ea = a[14:10]; ma = (ea == 5'd0) ? 11'd0 : {1'b1, a[9:0]};
            sb = b[15]; eb = b[14:10]; mb = (eb == 5'd0) ? 11'd0 : {1'b1, b[9:0]};
            sr = sa ^ sb;
            if ((ea == 5'd0) || (eb == 5'd0))      fp16_mul = {sr, 15'd0};
            else if ((ea == 5'h1F) || (eb == 5'h1F)) fp16_mul = {sr, 5'h1F, 10'd0};
            else begin
                prod = ma * mb;
                es   = $signed({3'b0, ea}) + $signed({3'b0, eb}) - 8'sd15 + (prod[21] ? 8'sd1 : 8'sd0);
                if (es <= 8'sd0)       fp16_mul = {sr, 15'd0};
                else if (es >= 8'sd31) fp16_mul = {sr, 5'h1F, 10'd0};
                else                   fp16_mul = {sr, es[4:0], prod[21] ? prod[20:11] : prod[19:10]};
            end
        end
    endfunction

    function automatic logic [15:0] fp16_add(input logic [15:0] a, input logic [15:0] b);
        logic sa, sb, sr, swap, nd;
        logic [4:0] ea, eb, eb1, es1, diff;
        logic [10:0] ma, mb, mn;
        logic [12:0] m1, m2, ms;
        logic signed [7:0] er;
        integer sh;
        begin
            sa = a[15]; ea = a[14:10]; ma = (ea == 5'd0) ? 11'd0 : {1'b1, a[9:0]};
            sb = b[15]; eb = b[14:10]; mb = (eb == 5'd0) ? 11'd0 : {1'b1, b[9:0]};
            if (ea == 5'd0)      fp16_add = b;
            else if (eb == 5'd0) fp16_add = a;
            else begin
                swap = (eb > ea) || ((eb == ea) && (mb > ma));
                eb1  = swap ? eb : ea; es1 = swap ? ea : eb; sr = swap ? sb : sa;
                m1   = {2'b00, swap ? mb : ma};
                m2   = {2'b00, swap ? ma : mb};
                diff = eb1 - es1;
                m2   = (diff > 5'd12) ? 13'd0 : (m2 >> diff);
                ms   = (sa == sb) ? (m1 + m2) : (m1 - m2);
                if (ms == 13'd0) fp16_add = 16'd0;
                else if (ms[11]) begin
                    er = $signed({3'b0, eb1}) + 8'sd1;
                    fp16_add = (er >= 8'sd31) ? {sr, 5'h1F, 10'd0} : {sr, er[4:0], ms[10:1]};
                end else begin
                    er = $signed({3'b0, eb1}); mn = ms[10:0]; nd = 1'b0;
                    for (sh = 0; sh < 11; sh = sh + 1) begin
                        if (!nd && !mn[10] && (er > 8'sd1)) begin mn = mn << 1; er = er - 8'sd1; end
                        else if (mn[10]) nd = 1'b1;
                    end
                    fp16_add = (!mn[10] || (er <= 8'sd0)) ? 16'd0 : {sr, er[4:0], mn[9:0]};
                end
            end
        end
    endfunction

    function automatic logic [15:0] bf16_mul(input logic [15:0] a, input logic [15:0] b);
        logic sa, sb, sr;
        logic [7:0] ea, eb, ma, mb;
        logic [15:0] prod;
        logic signed [9:0] es;
        begin
            sa = a[15]; ea = a[14:7]; ma = (ea == 8'd0) ? 8'd0 : {1'b1, a[6:0]};
            sb = b[15]; eb = b[14:7]; mb = (eb == 8'd0) ? 8'd0 : {1'b1, b[6:0]};
            sr = sa ^ sb;
            if ((ea == 8'd0) || (eb == 8'd0))       bf16_mul = {sr, 15'd0};
            else if ((ea == 8'hFF) || (eb == 8'hFF)) bf16_mul = {sr, 8'hFF, 7'd0};
            else begin
                prod = ma * mb;
                es   = $signed({2'b0, ea}) + $signed({2'b0, eb}) - 10'sd127 + (prod[15] ? 10'sd1 : 10'sd0);
                if (es <= 10'sd0)       bf16_mul = {sr, 15'd0};
                else if (es >= 10'sd255) bf16_mul = {sr, 8'hFF, 7'd0};
                else                    bf16_mul = {sr, es[7:0], prod[15] ? prod[14:8] : prod[13:7]};
            end
        end
    endfunction

    function automatic logic [15:0] bf16_add(input logic [15:0] a, input logic [15:0] b);
        logic sa, sb, sr, swap, nd;
        logic [7:0] ea, eb, eb1, es1, diff, ma, mb, mn;
        logic [9:0] m1, m2, ms;
        logic signed [9:0] er;
        integer sh;
        begin
            sa = a[15]; ea = a[14:7]; ma = (ea == 8'd0) ? 8'd0 : {1'b1, a[6:0]};
            sb = b[15]; eb = b[14:7]; mb = (eb == 8'd0) ? 8'd0 : {1'b1, b[6:0]};
            if (ea == 8'd0)      bf16_add = b;
            else if (eb == 8'd0) bf16_add = a;
            else begin
                swap = (eb > ea) || ((eb == ea) && (mb > ma));
                eb1  = swap ? eb : ea; es1 = swap ? ea : eb; sr = swap ? sb : sa;
                m1   = {2'b00, swap ? mb : ma};
                m2   = {2'b00, swap ? ma : mb};
                diff = eb1 - es1;
                m2   = (diff > 8'd9) ? 10'd0 : (m2 >> diff);
                ms   = (sa == sb) ? (m1 + m2) : (m1 - m2);
                if (ms == 10'd0) bf16_add = 16'd0;
                else if (ms[8]) begin
                    er = $signed({2'b0, eb1}) + 10'sd1;
                    bf16_add = (er >= 10'sd255) ? {sr, 8'hFF, 7'd0} : {sr, er[7:0], ms[7:1]};
                end else begin
                    er = $signed({2'b0, eb1}); mn = ms[7:0]; nd = 1'b0;
                    for (sh = 0; sh < 8; sh = sh + 1) begin
                        if (!nd && !mn[7] && (er > 10'sd1)) begin mn = mn << 1; er = er - 10'sd1; end
                        else if (mn[7]) nd = 1'b1;
                    end
                    bf16_add = (!mn[7] || (er <= 10'sd0)) ? 16'd0 : {sr, er[7:0], mn[6:0]};
                end
            end
        end
    endfunction

    function automatic logic [31:0] fp_add_sel(input logic [2:0] dt, input logic [15:0] a, input logic [15:0] b);
        logic [15:0] s;
        begin
            s = (dt == DT_FP16) ? fp16_add(a, b) : bf16_add(a, b);
            fp_add_sel = {16'd0, s};
        end
    endfunction

    function automatic logic [31:0] apply_act_i32(input logic [31:0] x, input logic [2:0] act, input logic [4:0] sh);
        logic signed [31:0] sx, rx;
        begin
            sx = $signed(x);
            case (act)
                ACT_RELU:  apply_act_i32 = sx[31] ? 32'd0 : x;
                ACT_LEAKY: apply_act_i32 = sx[31] ? $unsigned(sx >>> 3) : x;
                ACT_CLMP8: begin
                    rx = sx >>> sh;
                    apply_act_i32 = (rx > 32'sd127) ? 32'd127 : ((rx < -32'sd128) ? 32'hFFFF_FF80 : $unsigned(rx));
                end
                ACT_HSIG: begin
                    rx = sx + 32'sd64;
                    apply_act_i32 = (rx < 32'sd0) ? 32'd0 : ((rx > 32'sd127) ? 32'd127 : $unsigned(rx));
                end
                default: apply_act_i32 = x;
            endcase
        end
    endfunction

    // Packed MAC combinational engine
    logic signed [31:0] dp_int32, req_shifted;
    logic [15:0]        fp_dot_res;
    logic [31:0]        mac_inc;

    always_comb begin
        dp_int32    = 32'sd0;
        fp_dot_res  = 16'd0;
        mac_inc     = 32'd1;
        req_shifted = $signed(a_val_q) >>> shift_f;
        case (dt_f)
            DT_INT8: begin
                dp_int32 = ($signed(a_val_q[7:0])   * $signed(b_val_q[7:0]))   +
                           ($signed(a_val_q[15:8])  * $signed(b_val_q[15:8]))  +
                           ($signed(a_val_q[23:16]) * $signed(b_val_q[23:16])) +
                           ($signed(a_val_q[31:24]) * $signed(b_val_q[31:24]));
                mac_inc  = 32'd4;
            end
            DT_UINT8: begin
                dp_int32 = $signed({24'd0, a_val_q[7:0]})   * $signed({24'd0, b_val_q[7:0]})   +
                           $signed({24'd0, a_val_q[15:8]})  * $signed({24'd0, b_val_q[15:8]})  +
                           $signed({24'd0, a_val_q[23:16]}) * $signed({24'd0, b_val_q[23:16]}) +
                           $signed({24'd0, a_val_q[31:24]}) * $signed({24'd0, b_val_q[31:24]});
                mac_inc  = 32'd4;
            end
            DT_INT16: begin
                dp_int32 = ($signed(a_val_q[15:0])  * $signed(b_val_q[15:0])) +
                           ($signed(a_val_q[31:16]) * $signed(b_val_q[31:16]));
                mac_inc  = 32'd2;
            end
            DT_FP16: begin
                fp_dot_res = fp16_add(fp16_mul(a_val_q[15:0],  b_val_q[15:0]),
                                      fp16_mul(a_val_q[31:16], b_val_q[31:16]));
                mac_inc    = 32'd2;
            end
            DT_BF16: begin
                fp_dot_res = bf16_add(bf16_mul(a_val_q[15:0],  b_val_q[15:0]),
                                      bf16_mul(a_val_q[31:16], b_val_q[31:16]));
                mac_inc    = 32'd2;
            end
            default: begin
                dp_int32 = $signed(a_val_q) * $signed(b_val_q);
                mac_inc  = 32'd1;
            end
        endcase
    end

    // MMIO read mux
    always_comb begin
        case ({cmd_offset[7:2], 2'b00})
            8'h00:   cmd_rdata = {29'd0, irq_pend_q, done_q, busy_q};
            8'h04:   cmd_rdata = cfg_q;
            8'h08:   cmd_rdata = a_addr_q;
            8'h0C:   cmd_rdata = b_addr_q;
            8'h10:   cmd_rdata = c_addr_q;
            8'h14:   cmd_rdata = bias_addr_q;
            8'h18:   cmd_rdata = m_q;
            8'h1C:   cmd_rdata = n_q;
            8'h20:   cmd_rdata = k_q;
            8'h24:   cmd_rdata = result_q;
            8'h28:   cmd_rdata = cycles_q;
            8'h2C:   cmd_rdata = macs_q;
            8'h30:   cmd_rdata = chits_q;
            8'h34:   cmd_rdata = cmiss_q;
            default: cmd_rdata = 32'd0;
        endcase
    end

    // External memory request (only fires on read cache miss or non-TCM write-through C store)
    assign cur_tcm_hit   = (cur_addr[31:10] == 22'h010004); // 0x0400_1000 .. 0x0400_13FF

    birthday_tcm #(.WORDS(TCM_WORDS)) u_npu_tcm (
        .clk(clk), .rst_n(rst_n),
        .a_valid(tcm_valid),
        .a_write(tcm_write),
        .a_addr(tcm_addr),
        .a_wdata(tcm_wdata),
        .a_wstrb(tcm_wstrb),
        .a_resp_valid(tcm_resp_unused),
        .a_rdata(tcm_rdata),
        .b_valid(state == N_WR_C && cur_tcm_hit),
        .b_write(state == N_WR_C && cur_tcm_hit),
        .b_addr(cur_addr[9:0]),
        .b_wdata(out_val_q),
        .b_wstrb(4'b1111),
        .b_rdata_comb(npu_tcm_rdata)
    );
    assign mem_req_valid = !req_inflight_q && !cur_tcm_hit && ((cur_rd_state && !cur_cache_hit) || (state == N_WR_C));
    assign mem_req_write = (state == N_WR_C);
    assign mem_req_addr  = cur_addr;
    assign mem_req_wdata = out_val_q;
    assign mem_req_wstrb = (state == N_WR_C) ? 4'b1111 : 4'b0000;

    // Task helper for advancing write loop counters
    logic wr_done_now;
    assign wr_done_now = (state == N_WR_C) &&
                         (cur_tcm_hit ||
                          (mem_req_valid && mem_req_ready && mem_resp_valid) ||
                          (req_inflight_q && mem_resp_valid));

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= N_IDLE;
            c_valid_q      <= {CACHE_LINES{1'b0}};
            cfg_q          <= 32'd0;
            a_addr_q       <= 32'd0;
            b_addr_q       <= 32'd0;
            c_addr_q       <= 32'd0;
            bias_addr_q    <= 32'd0;
            m_q            <= 32'd0;
            n_q            <= 32'd0;
            k_q            <= 32'd0;
            result_q       <= 32'd0;
            cycles_q       <= 32'd0;
            macs_q         <= 32'd0;
            chits_q        <= 32'd0;
            cmiss_q        <= 32'd0;
            busy_q         <= 1'b0;
            done_q         <= 1'b0;
            irq_pend_q     <= 1'b0;
            irq_done       <= 1'b0;
            req_inflight_q <= 1'b0;
            mi_q           <= 32'd0;
            ni_q           <= 32'd0;
            ki_q           <= 32'd0;
            a_val_q        <= 32'd0;
            b_val_q        <= 32'd0;
            acc_q          <= 32'd0;
            fp_acc_q       <= 16'd0;
            out_val_q      <= 32'd0;
        end else begin
            irq_done <= 1'b0;
            if (busy_q) cycles_q <= cycles_q + 32'd1;

            // Snoop invalidation keeps NPU cache coherent with CPU & GPU writes
            if (snoop_inv_valid)
                c_valid_q[snp_idx] <= 1'b0;

            // Track memory request handshake
            if (mem_req_valid && mem_req_ready && !mem_resp_valid)
                req_inflight_q <= 1'b1;
            else if (req_inflight_q && mem_resp_valid)
                req_inflight_q <= 1'b0;

            // MMIO writes
            if (cmd_valid && cmd_write) begin
                case ({cmd_offset[7:2], 2'b00})
                    8'h00: begin
                        if (cmd_wdata[2]) irq_pend_q <= 1'b0;
                        if (cmd_wdata[3]) c_valid_q  <= {CACHE_LINES{1'b0}};
                        if (cmd_wdata[0] && !busy_q && (m_q != 32'd0)) begin
                            busy_q         <= 1'b1;
                            done_q         <= 1'b0;
                            irq_pend_q     <= 1'b0;
                            req_inflight_q <= 1'b0;
                            cycles_q       <= 32'd0;
                            macs_q         <= 32'd0;
                            chits_q        <= 32'd0;
                            cmiss_q        <= 32'd0;
                            result_q       <= 32'd0;
                            mi_q <= 32'd0; ni_q <= 32'd0; ki_q <= 32'd0;
                            acc_q <= 32'd0; fp_acc_q <= 16'd0;
                            state <= N_RD_A;
                        end
                    end
                    8'h04: cfg_q       <= cmd_wdata;
                    8'h08: a_addr_q    <= cmd_wdata;
                    8'h0C: b_addr_q    <= cmd_wdata;
                    8'h10: c_addr_q    <= cmd_wdata;
                    8'h14: bias_addr_q <= cmd_wdata;
                    8'h18: m_q         <= cmd_wdata;
                    8'h1C: n_q         <= cmd_wdata;
                    8'h20: k_q         <= cmd_wdata;
                    default: ;
                endcase
            end

            case (state)
                N_IDLE: ;

                N_RD_A: begin
                    if (cur_tcm_hit) begin
                        a_val_q <= npu_tcm_rdata;
                        if (needs_b) state <= N_RD_B;
                        else         state <= N_COMPUTE;
                    end else if (cur_cache_hit) begin
                        a_val_q <= c_data[cur_idx];
                        chits_q <= chits_q + 32'd1;
                        if (needs_b) state <= N_RD_B;
                        else         state <= N_COMPUTE;
                    end else if ((mem_req_valid && mem_req_ready && mem_resp_valid) || (req_inflight_q && mem_resp_valid)) begin
                        a_val_q            <= mem_resp_rdata;
                        cmiss_q            <= cmiss_q + 32'd1;
                        if (!mem_resp_err && !(snoop_inv_valid && (snp_idx == cur_idx))) begin
                            c_data[cur_idx]    <= mem_resp_rdata;
                            c_tag[cur_idx]     <= cur_tag;
                            c_valid_q[cur_idx] <= 1'b1;
                        end
                        if (needs_b) state <= N_RD_B;
                        else         state <= N_COMPUTE;
                    end
                end

                N_RD_B: begin
                    if (cur_tcm_hit) begin
                        b_val_q <= npu_tcm_rdata;
                        state   <= N_COMPUTE;
                    end else if (cur_cache_hit) begin
                        b_val_q <= c_data[cur_idx];
                        chits_q <= chits_q + 32'd1;
                        state   <= N_COMPUTE;
                    end else if ((mem_req_valid && mem_req_ready && mem_resp_valid) || (req_inflight_q && mem_resp_valid)) begin
                        b_val_q            <= mem_resp_rdata;
                        cmiss_q            <= cmiss_q + 32'd1;
                        if (!mem_resp_err && !(snoop_inv_valid && (snp_idx == cur_idx))) begin
                            c_data[cur_idx]    <= mem_resp_rdata;
                            c_tag[cur_idx]     <= cur_tag;
                            c_valid_q[cur_idx] <= 1'b1;
                        end
                        state <= N_COMPUTE;
                    end
                end

                N_RD_BIAS: begin
                    if (cur_tcm_hit) begin
                        if (is_fp_dt) begin
                            bsum_t = (dt_f == DT_FP16) ? fp16_add(fp_acc_q, npu_tcm_rdata[15:0])
                                                       : bf16_add(fp_acc_q, npu_tcm_rdata[15:0]);
                            out_val_q <= {16'd0, ((act_f == ACT_RELU) && bsum_t[15]) ? 16'd0 : bsum_t};
                        end else begin
                            out_val_q <= apply_act_i32(acc_q + npu_tcm_rdata, act_f, shift_f);
                        end
                        state <= N_WR_C;
                    end else if (cur_cache_hit) begin
                        chits_q <= chits_q + 32'd1;
                        if (is_fp_dt) begin
                            bsum_t = (dt_f == DT_FP16) ? fp16_add(fp_acc_q, c_data[cur_idx][15:0])
                                                       : bf16_add(fp_acc_q, c_data[cur_idx][15:0]);
                            out_val_q <= {16'd0, ((act_f == ACT_RELU) && bsum_t[15]) ? 16'd0 : bsum_t};
                        end else begin
                            out_val_q <= apply_act_i32(acc_q + c_data[cur_idx], act_f, shift_f);
                        end
                        state <= N_WR_C;
                    end else if ((mem_req_valid && mem_req_ready && mem_resp_valid) || (req_inflight_q && mem_resp_valid)) begin
                        cmiss_q <= cmiss_q + 32'd1;
                        if (!mem_resp_err && !(snoop_inv_valid && (snp_idx == cur_idx))) begin
                            c_data[cur_idx]    <= mem_resp_rdata;
                            c_tag[cur_idx]     <= cur_tag;
                            c_valid_q[cur_idx] <= 1'b1;
                        end
                        if (is_fp_dt) begin
                            bsum_t = (dt_f == DT_FP16) ? fp16_add(fp_acc_q, mem_resp_rdata[15:0])
                                                       : bf16_add(fp_acc_q, mem_resp_rdata[15:0]);
                            out_val_q <= {16'd0, ((act_f == ACT_RELU) && bsum_t[15]) ? 16'd0 : bsum_t};
                        end else begin
                            out_val_q <= apply_act_i32(acc_q + mem_resp_rdata, act_f, shift_f);
                        end
                        state <= N_WR_C;
                    end
                end

                N_COMPUTE: begin
                    case (op_f)
                        OP_GEMM: begin
                            macs_q <= macs_q + mac_inc;
                            if (is_fp_dt) begin
                                fsum_t   = (dt_f == DT_FP16) ? fp16_add(fp_acc_q, fp_dot_res)
                                                             : bf16_add(fp_acc_q, fp_dot_res);
                                fp_acc_q <= fsum_t;
                            end else begin
                                acc_q <= acc_q + dp_int32;
                            end
                            if ((ki_q + 32'd1) < k_q) begin
                                ki_q  <= ki_q + 32'd1;
                                state <= N_RD_A;
                            end else if (bias_addr_q != 32'd0) begin
                                state <= N_RD_BIAS;
                            end else if (is_fp_dt) begin
                                out_val_q <= {16'd0, ((act_f == ACT_RELU) && fsum_t[15]) ? 16'd0 : fsum_t};
                                state     <= N_WR_C;
                            end else begin
                                out_val_q <= apply_act_i32(acc_q + dp_int32, act_f, shift_f);
                                state     <= N_WR_C;
                            end
                        end

                        OP_DOT: begin
                            macs_q <= macs_q + mac_inc;
                            if (is_fp_dt) begin
                                fsum_t   = (dt_f == DT_FP16) ? fp16_add(fp_acc_q, fp_dot_res)
                                                             : bf16_add(fp_acc_q, fp_dot_res);
                                fp_acc_q <= fsum_t;
                                if ((mi_q + 32'd1) < m_q) begin
                                    mi_q <= mi_q + 32'd1; state <= N_RD_A;
                                end else begin
                                    result_q  <= {16'd0, ((act_f == ACT_RELU) && fsum_t[15]) ? 16'd0 : fsum_t};
                                    out_val_q <= {16'd0, ((act_f == ACT_RELU) && fsum_t[15]) ? 16'd0 : fsum_t};
                                    state     <= N_WR_C;
                                end
                            end else begin
                                isum_t = acc_q + dp_int32;
                                acc_q <= isum_t;
                                if ((mi_q + 32'd1) < m_q) begin
                                    mi_q <= mi_q + 32'd1; state <= N_RD_A;
                                end else begin
                                    result_q  <= apply_act_i32(isum_t, act_f, shift_f);
                                    out_val_q <= apply_act_i32(isum_t, act_f, shift_f);
                                    state     <= N_WR_C;
                                end
                            end
                        end

                        OP_VEC_ADD: begin
                            macs_q    <= macs_q + 32'd1;
                            out_val_q <= is_fp_dt ? fp_add_sel(dt_f, a_val_q[15:0], b_val_q[15:0])
                                                  : apply_act_i32(a_val_q + b_val_q, act_f, shift_f);
                            state     <= N_WR_C;
                        end

                        OP_VEC_MUL: begin
                            macs_q    <= macs_q + 32'd1;
                            out_val_q <= (dt_f == DT_FP16) ? {16'd0, fp16_mul(a_val_q[15:0], b_val_q[15:0])}
                                       : ((dt_f == DT_BF16) ? {16'd0, bf16_mul(a_val_q[15:0], b_val_q[15:0])}
                                                            : apply_act_i32($signed(a_val_q) * $signed(b_val_q), act_f, shift_f));
                            state     <= N_WR_C;
                        end

                        OP_ACT: begin
                            out_val_q <= apply_act_i32(a_val_q, act_f, shift_f);
                            state     <= N_WR_C;
                        end

                        OP_MAX: begin
                            new_max_t = ((mi_q == 32'd0) || ($signed(a_val_q) > $signed(acc_q))) ? a_val_q : acc_q;
                            acc_q    <= new_max_t;
                            result_q <= new_max_t;
                            if ((mi_q + 32'd1) < m_q) begin
                                mi_q <= mi_q + 32'd1; state <= N_RD_A;
                            end else begin
                                out_val_q <= new_max_t; state <= N_WR_C;
                            end
                        end

                        OP_REQUANT: begin
                            out_val_q <= (req_shifted > 32'sd127) ? 32'd127
                                       : ((req_shifted < -32'sd128) ? 32'hFFFF_FF80 : $unsigned(req_shifted));
                            state     <= N_WR_C;
                        end

                        default: state <= N_FINISH;
                    endcase
                end

                N_WR_C: begin
                    if (wr_done_now) begin
                        // Write-through cache update if line is resident
                        if (c_valid_q[cur_idx] && (c_tag[cur_idx] == cur_tag))
                            c_data[cur_idx] <= out_val_q;
                        if (op_f == OP_GEMM) begin
                            ki_q <= 32'd0; acc_q <= 32'd0; fp_acc_q <= 16'd0;
                            if ((ni_q + 32'd1) < n_q) begin ni_q <= ni_q + 32'd1; state <= N_RD_A; end
                            else if ((mi_q + 32'd1) < m_q) begin ni_q <= 32'd0; mi_q <= mi_q + 32'd1; state <= N_RD_A; end
                            else state <= N_FINISH;
                        end else if (is_scalar_op) begin
                            state <= N_FINISH;
                        end else if ((mi_q + 32'd1) < m_q) begin
                            mi_q <= mi_q + 32'd1; state <= N_RD_A;
                        end else begin
                            state <= N_FINISH;
                        end
                    end
                end

                N_FINISH: begin
                    busy_q <= 1'b0; done_q <= 1'b1; irq_pend_q <= 1'b1; irq_done <= 1'b1;
                    state  <= N_IDLE;
                end

                default: state <= N_IDLE;
            endcase
        end
    end
endmodule
