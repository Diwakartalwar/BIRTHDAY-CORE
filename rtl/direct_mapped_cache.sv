`timescale 1ns/1ps
// Parameterized direct-mapped cache with even/odd word banks:
//   - Synchronous-read/write arrays (ram_style = "block") for BRAM inference.
//   - 1-cycle back-to-back read hits & 1-cycle back-to-back posted stores.
//   - DUAL_RD (I-cache): fetches addr and addr+4 in 1 cycle (resp_valid2/rdata2).
//   - DUAL_RW (D-cache): executes two opposite-bank RAM loads/stores
//     ((L,L), (S,S), (L,S), (S,L)) in 1 cycle! Port 1 falls back cleanly
//     (resp_valid2=0) on miss, same-bank, or FIFO pressure for core replay.
//   - Write-invalidate snoop port, bypass/atomic passthrough, 8-entry posted
//     write FIFO, and sequential I-cache prefetch.
module direct_mapped_cache #(
    parameter integer LINES        = 256,
    parameter integer READ_ONLY    = 0,
    parameter integer POSTED_STORE = 1,
    parameter integer WB_DEPTH     = 8,
    parameter integer PREFETCH     = 0,
    parameter integer DUAL_RD      = 0,
    parameter integer DUAL_RW      = 0
) (
    input  logic        clk,
    input  logic        rst_n,

    input  logic        req_valid,
    output logic        req_ready,
    input  logic        req_write,
    input  logic [31:0] req_addr,
    input  logic [31:0] req_wdata,
    input  logic [3:0]  req_wstrb,
    input  logic        req_bypass,
    input  logic        req_is_lr,
    input  logic        req_is_sc,
    input  logic        req_lock,
    // Optional second D-cache request (used when DUAL_RW != 0)
    input  logic        req_valid2,
    input  logic        req_write2,
    input  logic [31:0] req_addr2,
    input  logic [31:0] req_wdata2,
    input  logic [3:0]  req_wstrb2,

    input  logic        invalidate,
    input  logic        snoop_inv_valid,
    input  logic [31:0] snoop_inv_addr,
    output logic        resp_valid,
    output logic        resp_err,
    output logic [31:0] resp_rdata,
    output logic        resp_valid2,
    output logic [31:0] resp_rdata2,

    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic        mem_req_write,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [3:0]  mem_req_wstrb,
    output logic        mem_req_is_lr,
    output logic        mem_req_is_sc,
    output logic        mem_req_lock,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata
);
    localparam integer INDEX_W = $clog2(LINES);
    localparam integer TAG_W   = 32 - INDEX_W - 2;
    localparam integer HALF_L  = LINES / 2;
    localparam integer HIDX_W  = (HALF_L > 1) ? $clog2(HALF_L) : 1;
    localparam integer WB_PW   = (WB_DEPTH > 1) ? $clog2(WB_DEPTH) : 1;
    localparam integer WB_CW   = $clog2(WB_DEPTH + 1);
    localparam logic   IS_RO   = (READ_ONLY != 0);
    localparam logic   EN_POST = (POSTED_STORE != 0) && !IS_RO;
    localparam logic   EN_PF   = (PREFETCH != 0) && IS_RO;
    localparam logic   EN_DUAL = (DUAL_RD != 0) && IS_RO;
    localparam logic   EN_DRW  = (DUAL_RW != 0) && !IS_RO;

    (* ram_style = "block" *) logic [31:0]      data_even [0:HALF_L-1];
    (* ram_style = "block" *) logic [31:0]      data_odd  [0:HALF_L-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag_even  [0:HALF_L-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag_odd   [0:HALF_L-1];
    // Mirrored read copy for conflict-free dual-load (L,L) in DUAL_RW mode
    (* ram_style = "block" *) logic [31:0]      data_p1   [0:LINES-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag_p1    [0:LINES-1];
    logic [HALF_L-1:0]                          valid_even;
    logic [HALF_L-1:0]                          valid_odd;

    typedef enum logic [2:0] {IDLE, LOOKUP, MISS_SEND, MISS_WAIT, STORE_SEND, STORE_WAIT, PF_WAIT} state_t;
    state_t state;

    logic [31:0]        addr_q, wdata_q;
    logic               write_q, bypass_q, is_lr_q, is_sc_q;
    logic [3:0]         wstrb_q;
    logic [INDEX_W-1:0] index_q;
    logic [TAG_W-1:0]   tag_q;
    logic [HIDX_W-1:0]  even_idx_q, odd_idx_q;
    logic               odd0_q;
    logic [HIDX_W-1:0]  idx1_q;
    logic [TAG_W-1:0]   tag1_q;

    // Second port latched metadata (for DUAL_RW)
    logic               dual_q, dual_ll_q, write2_q;
    logic [31:0]        addr2_q, wdata2_q;
    logic [3:0]         wstrb2_q;
    logic [INDEX_W-1:0] index2_q;

    // Multi-entry posted write FIFO
    logic [31:0]        wb_addr_q  [0:WB_DEPTH-1];
    logic [31:0]        wb_wdata_q [0:WB_DEPTH-1];
    logic [3:0]         wb_wstrb_q [0:WB_DEPTH-1];
    logic [WB_PW-1:0]   wb_rd_ptr_q, wb_wr_ptr_q, wb_wr_next;
    logic [WB_CW-1:0]   wb_count_q;
    logic               wb_sent_q;
    logic               wb_empty, wb_full, wb_has2;
    logic               wb_enq0, wb_enq1, wb_deq;
    logic               store_postable, store2_postable;
    logic               wb_drive_mem;
    logic               p0_ok, p1_ok;
    logic               posted_wr_ok, dual_btb_ok;

    // Sequential next-line prefetch (I-cache only)
    logic               pf_pend_q, pf_abort_q;
    logic [31:0]        pf_addr_q;
    logic [INDEX_W-1:0] pf_index_q;
    logic [TAG_W-1:0]   pf_tag_q;
    logic               pf_fire;
    logic [31:0]        pf_next_addr;

    logic [INDEX_W-1:0] req_index, req_index2;
    logic [31:0]        req_addr_p1_eff;
    logic [HIDX_W-1:0]  req_row0, req_row1, req_even_idx, req_odd_idx;
    logic               req_odd0, req_dual_ll, req_dual_ok;
    logic [31:0]        data_even_q, data_odd_q, data_p1_q;
    logic [TAG_W-1:0]   tag_even_q, tag_odd_q, tag_p1_q;
    logic [31:0]        data_rdata0, data_rdata1;
    logic [TAG_W-1:0]   tag_rdata0, tag_rdata1;
    logic               valid0, valid1;
    logic               hit, hit2_rd, hit2_ic;

    logic [31:0]        resp_rdata_q;
    logic               resp_valid_q, resp_err_q;

    logic               ram_rd_en;
    logic               tag_wr_en;
    logic [INDEX_W-1:0] wr_index;
    logic [TAG_W-1:0]   wr_tag;
    logic [3:0]         data_wr_be0, data_wr_be1;
    logic [31:0]        data_wr_data0, data_wr_data1;
    logic               p0_wr_hit_en, p1_wr_hit_en;
    logic               even_wr_en, odd_wr_en;
    logic [3:0]         even_wr_be, odd_wr_be;
    logic [31:0]        even_wr_data, odd_wr_data;
    logic [HIDX_W-1:0]  even_wr_row, odd_wr_row;
    integer k;
    integer wbi;

    assign req_dual_ll     = EN_DRW && req_valid2 && !req_write && !req_write2 && !req_bypass &&
                             (req_addr[31:28] == 4'h0) && (req_addr2[31:28] == 4'h0);
    assign req_dual_ok     = req_dual_ll ||
                             (EN_DRW && req_valid2 && !req_bypass && (req_addr[2] != req_addr2[2]) &&
                              (req_addr[31:28] == 4'h0) && (req_addr2[31:28] == 4'h0));
    assign req_index       = req_addr[INDEX_W+1:2];
    assign req_index2      = req_addr2[INDEX_W+1:2];
    assign req_addr_p1_eff = req_dual_ok ? {req_addr2[31:2], 2'b00} : ({req_addr[31:2], 2'b00} + 32'd4);
    assign req_odd0        = req_addr[2];
    assign req_row0        = req_addr[INDEX_W+1:3];
    assign req_row1        = req_addr_p1_eff[INDEX_W+1:3];
    assign req_even_idx    = req_odd0 ? req_row1 : req_row0;
    assign req_odd_idx     = req_odd0 ? req_row0 : req_row1;

    assign data_rdata0 = odd0_q ? data_odd_q  : data_even_q;
    assign tag_rdata0  = odd0_q ? tag_odd_q   : tag_even_q;
    assign valid0      = odd0_q ? valid_odd[odd_idx_q] : valid_even[even_idx_q];

    assign data_rdata1 = (EN_DRW && dual_ll_q) ? data_p1_q : (odd0_q ? data_even_q : data_odd_q);
    assign tag_rdata1  = (EN_DRW && dual_ll_q) ? tag_p1_q  : (odd0_q ? tag_even_q  : tag_odd_q);
    assign valid1      = (EN_DRW && dual_ll_q)
                         ? (index2_q[0] ? valid_odd[index2_q[INDEX_W-1:1]] : valid_even[index2_q[INDEX_W-1:1]])
                         : (odd0_q ? valid_even[idx1_q] : valid_odd[idx1_q]);

    assign hit     = !bypass_q && valid0 && (tag_rdata0 == tag_q);
    assign hit2_rd = !bypass_q && valid1 && (tag_rdata1 == tag1_q);
    assign hit2_ic = EN_DUAL && hit && hit2_rd;

    assign wb_empty        = (wb_count_q == '0);
    assign wb_full         = (wb_count_q == WB_DEPTH[WB_CW-1:0]);
    assign wb_has2         = (wb_count_q <= (WB_DEPTH[WB_CW-1:0] - {{(WB_CW-2){1'b0}}, 2'd2}));
    assign wb_wr_next      = wb_wr_ptr_q + {{(WB_PW-1){1'b0}}, 1'b1};
    assign store_postable  = EN_POST && !bypass_q && (addr_q[31:28] == 4'h0);
    assign store2_postable = EN_POST && dual_q && !bypass_q && (addr2_q[31:28] == 4'h0);
    assign wb_drive_mem    = EN_POST && !wb_empty && !wb_sent_q &&
                             ((state == IDLE) || (state == LOOKUP));
    assign pf_next_addr    = {addr_q[31:2], 2'b00} + 32'd4;
    assign pf_fire         = EN_PF && (state == IDLE) && !req_valid &&
                             pf_pend_q && !invalidate && (pf_addr_q[31:28] == 4'h0) &&
                             !(pf_index_q[0] ? valid_odd[pf_index_q[INDEX_W-1:1]]
                                             : valid_even[pf_index_q[INDEX_W-1:1]]);

    // Independent port completion status in LOOKUP
    assign p0_ok = (state == LOOKUP) && (write_q ? (store_postable && !wb_full) : (!bypass_q && hit));
    assign p1_ok = (state == LOOKUP) && dual_q &&
                   (write2_q ? (store2_postable && (write_q ? wb_has2 : !wb_full)) : hit2_rd);

    assign posted_wr_ok = (state == LOOKUP) && write_q && store_postable && !wb_full && !dual_q &&
                          (!req_valid || ((req_index != index_q) && (!req_dual_ll || (req_index2 != index_q))));
    assign dual_btb_ok  = (state == LOOKUP) && dual_q && p0_ok && p1_ok &&
                          ((!write_q && !write2_q) || !req_valid ||
                           ((!p0_wr_hit_en && !p1_wr_hit_en) ||
                            (((even_wr_be == 4'b0) || (req_even_idx != even_wr_row)) &&
                             ((odd_wr_be  == 4'b0) || (req_odd_idx  != odd_wr_row)) &&
                             (!req_dual_ll || ((!p0_wr_hit_en || (req_index2 != index_q)) &&
                                               (!p1_wr_hit_en || (req_index2 != index2_q)))))));

    assign req_ready   = (state == IDLE) ||
                         ((state == LOOKUP) && !write_q && !bypass_q && hit && !dual_q) ||
                         posted_wr_ok || dual_btb_ok;
    assign resp_valid  = resp_valid_q || p0_ok;
    assign resp_err    = resp_valid_q ? resp_err_q : 1'b0;
    assign resp_rdata  = resp_valid ?
                         (resp_valid_q ? resp_rdata_q : (write_q ? 32'b0 : data_rdata0))
                         : 32'b0;
    assign resp_valid2 = !resp_valid_q && (state == LOOKUP) &&
                         (EN_DUAL ? (!write_q && !bypass_q && hit2_ic) : (p0_ok && p1_ok));
    assign resp_rdata2 = (resp_valid2 && !(EN_DRW && write2_q)) ? data_rdata1 : 32'b0;

    // Backing-memory request mux
    always_comb begin
        mem_req_valid = 1'b0;
        mem_req_write = 1'b0;
        mem_req_addr  = {addr_q[31:2], 2'b00};
        mem_req_wdata = wdata_q;
        mem_req_wstrb = wstrb_q;
        mem_req_is_lr = 1'b0;
        mem_req_is_sc = 1'b0;
        mem_req_lock  = !IS_RO && req_lock;

        if ((state == MISS_SEND) || (state == STORE_SEND)) begin
            mem_req_valid = 1'b1;
            mem_req_write = (state == STORE_SEND);
            mem_req_is_lr = (state == MISS_SEND) && is_lr_q && !IS_RO;
            mem_req_is_sc = (state == STORE_SEND) && is_sc_q && !IS_RO;
        end else if (wb_drive_mem) begin
            mem_req_valid = 1'b1;
            mem_req_write = 1'b1;
            mem_req_addr  = wb_addr_q[wb_rd_ptr_q];
            mem_req_wdata = wb_wdata_q[wb_rd_ptr_q];
            mem_req_wstrb = wb_wstrb_q[wb_rd_ptr_q];
        end else if (pf_fire) begin
            mem_req_valid = 1'b1;
            mem_req_write = 1'b0;
            mem_req_addr  = {pf_addr_q[31:2], 2'b00};
            mem_req_wdata = 32'b0;
            mem_req_wstrb = 4'b0000;
        end
    end

    always_comb begin
        ram_rd_en     = req_ready && req_valid;
        tag_wr_en     = 1'b0;
        wr_index      = index_q;
        wr_tag        = tag_q;
        data_wr_be0   = 4'b0000;
        data_wr_data0 = 32'b0;
        data_wr_be1   = 4'b0000;
        data_wr_data1 = 32'b0;
        p0_wr_hit_en  = 1'b0;
        p1_wr_hit_en  = 1'b0;
        wb_enq0       = 1'b0;
        wb_enq1       = 1'b0;
        wb_deq        = 1'b0;

        if (EN_POST && !wb_empty) begin
            if ((wb_drive_mem && mem_req_ready && mem_resp_valid) ||
                (wb_sent_q && mem_resp_valid))
                wb_deq = 1'b1;
        end

        if (p0_ok && write_q && store_postable)
            wb_enq0 = 1'b1;
        if (p0_ok && p1_ok && write2_q && store2_postable)
            wb_enq1 = 1'b1;

        if (!bypass_q &&
            (((state == MISS_SEND) && mem_req_ready && mem_resp_valid && !mem_resp_err) ||
             ((state == MISS_WAIT) && mem_resp_valid && !mem_resp_err))) begin
            tag_wr_en     = 1'b1;
            data_wr_be0   = 4'b1111;
            data_wr_data0 = mem_resp_rdata;
        end else if ((((state == IDLE) && pf_fire && mem_req_ready && mem_resp_valid) ||
                      ((state == PF_WAIT) && mem_resp_valid && !pf_abort_q)) &&
                     !mem_resp_err && !invalidate) begin
            tag_wr_en     = 1'b1;
            wr_index      = pf_index_q;
            wr_tag        = pf_tag_q;
            data_wr_be0   = 4'b1111;
            data_wr_data0 = mem_resp_rdata;
        end else if ((state == LOOKUP) && !IS_RO) begin
            if (write_q && !bypass_q && hit && ((store_postable && !wb_full) || (!store_postable && wb_empty))) begin
                p0_wr_hit_en  = 1'b1;
                data_wr_be0   = wstrb_q;
                data_wr_data0 = wdata_q;
            end
            if (p0_ok && p1_ok && write2_q && !bypass_q && hit2_rd) begin
                p1_wr_hit_en  = 1'b1;
                data_wr_be1   = wstrb2_q;
                data_wr_data1 = wdata2_q;
            end
        end

        // Route writes to even/odd banks (guaranteed non-conflicting when dual_q)
        even_wr_en   = 1'b0; odd_wr_en   = 1'b0;
        even_wr_be   = 4'b0; odd_wr_be   = 4'b0;
        even_wr_data = 32'b0; odd_wr_data = 32'b0;
        even_wr_row  = wr_index[INDEX_W-1:1];
        odd_wr_row   = wr_index[INDEX_W-1:1];

        if (tag_wr_en) begin
            if (!wr_index[0]) begin
                even_wr_en = 1'b1; even_wr_be = data_wr_be0; even_wr_data = data_wr_data0;
            end else begin
                odd_wr_en  = 1'b1; odd_wr_be  = data_wr_be0; odd_wr_data  = data_wr_data0;
            end
        end else begin
            if (p0_wr_hit_en) begin
                if (!odd0_q) begin
                    even_wr_be = data_wr_be0; even_wr_data = data_wr_data0; even_wr_row = even_idx_q;
                end else begin
                    odd_wr_be  = data_wr_be0; odd_wr_data  = data_wr_data0; odd_wr_row  = odd_idx_q;
                end
            end
            if (p1_wr_hit_en) begin
                if (odd0_q) begin
                    even_wr_be = data_wr_be1; even_wr_data = data_wr_data1; even_wr_row = idx1_q;
                end else begin
                    odd_wr_be  = data_wr_be1; odd_wr_data  = data_wr_data1; odd_wr_row  = idx1_q;
                end
            end
        end
    end

    // Synchronous-read, synchronous-write even/odd banks (no reset for BRAM inference)
    always_ff @(posedge clk) begin
        if (ram_rd_en) begin
            data_even_q <= data_even[req_even_idx];
            tag_even_q  <= tag_even[req_even_idx];
            data_odd_q  <= data_odd[req_odd_idx];
            tag_odd_q   <= tag_odd[req_odd_idx];
            if (EN_DRW) begin
                data_p1_q <= data_p1[req_index2];
                tag_p1_q  <= tag_p1[req_index2];
            end
        end
        if (even_wr_en) tag_even[even_wr_row] <= wr_tag;
        if (odd_wr_en)  tag_odd[odd_wr_row]   <= wr_tag;
        for (k = 0; k < 4; k = k + 1) begin
            if (even_wr_be[k]) data_even[even_wr_row][k*8 +: 8] <= even_wr_data[k*8 +: 8];
            if (odd_wr_be[k])  data_odd[odd_wr_row][k*8 +: 8]   <= odd_wr_data[k*8 +: 8];
        end
        if (EN_DRW) begin
            if (tag_wr_en) begin
                tag_p1[wr_index] <= wr_tag;
                for (k = 0; k < 4; k = k + 1)
                    if (data_wr_be0[k]) data_p1[wr_index][k*8 +: 8] <= data_wr_data0[k*8 +: 8];
            end else begin
                if (p0_wr_hit_en) begin
                    for (k = 0; k < 4; k = k + 1)
                        if (data_wr_be0[k]) data_p1[index_q][k*8 +: 8] <= data_wr_data0[k*8 +: 8];
                end
                if (p1_wr_hit_en) begin
                    for (k = 0; k < 4; k = k + 1)
                        if (data_wr_be1[k]) data_p1[index2_q][k*8 +: 8] <= data_wr_data1[k*8 +: 8];
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            resp_valid_q <= 1'b0;
            resp_err_q   <= 1'b0;
            resp_rdata_q <= 32'b0;
            addr_q       <= 32'b0;
            write_q      <= 1'b0;
            bypass_q     <= 1'b0;
            is_lr_q      <= 1'b0;
            is_sc_q      <= 1'b0;
            wdata_q      <= 32'b0;
            wstrb_q      <= 4'b0;
            index_q      <= '0;
            tag_q        <= '0;
            even_idx_q   <= '0;
            odd_idx_q    <= '0;
            odd0_q       <= 1'b0;
            idx1_q       <= '0;
            tag1_q       <= '0;
            dual_q       <= 1'b0;
            dual_ll_q    <= 1'b0;
            write2_q     <= 1'b0;
            addr2_q      <= 32'b0;
            wdata2_q     <= 32'b0;
            wstrb2_q     <= 4'b0;
            index2_q     <= '0;
            valid_even   <= {HALF_L{1'b0}};
            valid_odd    <= {HALF_L{1'b0}};
            wb_rd_ptr_q  <= '0;
            wb_wr_ptr_q  <= '0;
            wb_count_q   <= '0;
            wb_sent_q    <= 1'b0;
            for (wbi = 0; wbi < WB_DEPTH; wbi = wbi + 1) begin
                wb_addr_q[wbi]  <= 32'b0;
                wb_wdata_q[wbi] <= 32'b0;
                wb_wstrb_q[wbi] <= 4'b0;
            end
            pf_pend_q    <= 1'b0;
            pf_abort_q   <= 1'b0;
            pf_addr_q    <= 32'b0;
            pf_index_q   <= '0;
            pf_tag_q     <= '0;
        end else begin
            resp_valid_q <= 1'b0;
            resp_err_q   <= 1'b0;

            if (EN_POST) begin
                if (wb_drive_mem && mem_req_ready && !mem_resp_valid)
                    wb_sent_q <= 1'b1;
                if (wb_deq) begin
                    wb_sent_q   <= 1'b0;
                    wb_rd_ptr_q <= wb_rd_ptr_q + {{(WB_PW-1){1'b0}}, 1'b1};
                end
                if (wb_enq0 && wb_enq1) begin
                    wb_addr_q[wb_wr_ptr_q]  <= {addr_q[31:2], 2'b00};
                    wb_wdata_q[wb_wr_ptr_q] <= wdata_q;
                    wb_wstrb_q[wb_wr_ptr_q] <= wstrb_q;
                    wb_addr_q[wb_wr_next]   <= {addr2_q[31:2], 2'b00};
                    wb_wdata_q[wb_wr_next]  <= wdata2_q;
                    wb_wstrb_q[wb_wr_next]  <= wstrb2_q;
                    wb_wr_ptr_q             <= wb_wr_next + {{(WB_PW-1){1'b0}}, 1'b1};
                end else if (wb_enq0) begin
                    wb_addr_q[wb_wr_ptr_q]  <= {addr_q[31:2], 2'b00};
                    wb_wdata_q[wb_wr_ptr_q] <= wdata_q;
                    wb_wstrb_q[wb_wr_ptr_q] <= wstrb_q;
                    wb_wr_ptr_q             <= wb_wr_next;
                end else if (wb_enq1) begin
                    wb_addr_q[wb_wr_ptr_q]  <= {addr2_q[31:2], 2'b00};
                    wb_wdata_q[wb_wr_ptr_q] <= wdata2_q;
                    wb_wstrb_q[wb_wr_ptr_q] <= wstrb2_q;
                    wb_wr_ptr_q             <= wb_wr_next;
                end
                wb_count_q <= wb_count_q +
                              (wb_enq0 ? {{(WB_CW-1){1'b0}}, 1'b1} : '0) +
                              (wb_enq1 ? {{(WB_CW-1){1'b0}}, 1'b1} : '0) -
                              (wb_deq  ? {{(WB_CW-1){1'b0}}, 1'b1} : '0);
            end

            case (state)
                IDLE: begin
                    if (req_valid) begin
                        addr_q     <= req_addr;
                        write_q    <= req_write && !IS_RO;
                        bypass_q   <= req_bypass && !IS_RO;
                        is_lr_q    <= req_is_lr && !IS_RO;
                        is_sc_q    <= req_is_sc && !IS_RO;
                        wdata_q    <= req_wdata;
                        wstrb_q    <= req_wstrb;
                        index_q    <= req_index;
                        tag_q      <= req_addr[31:INDEX_W+2];
                        even_idx_q <= req_even_idx;
                        odd_idx_q  <= req_odd_idx;
                        odd0_q     <= req_odd0;
                        idx1_q     <= req_row1;
                        tag1_q     <= req_addr_p1_eff[31:INDEX_W+2];
                        dual_q     <= req_dual_ok;
                        dual_ll_q  <= req_dual_ll;
                        write2_q   <= req_write2;
                        addr2_q    <= req_addr2;
                        wdata2_q   <= req_wdata2;
                        wstrb2_q   <= req_wstrb2;
                        index2_q   <= req_index2;
                        state      <= LOOKUP;
                    end else if (pf_fire) begin
                        pf_pend_q <= 1'b0;
                        if (mem_req_ready) begin
                            if (mem_resp_valid) begin
                                if (!mem_resp_err && !invalidate) begin
                                    if (!pf_index_q[0]) valid_even[pf_index_q[INDEX_W-1:1]] <= 1'b1;
                                    else                valid_odd[pf_index_q[INDEX_W-1:1]]  <= 1'b1;
                                end
                            end else begin
                                pf_abort_q <= 1'b0;
                                state      <= PF_WAIT;
                            end
                        end
                    end
                end
                LOOKUP: begin
                    if (dual_q) begin
                        if (p0_ok) begin
                            if (dual_btb_ok && req_valid) begin
                                addr_q     <= req_addr;
                                write_q    <= req_write && !IS_RO;
                                bypass_q   <= req_bypass && !IS_RO;
                                is_lr_q    <= req_is_lr && !IS_RO;
                                is_sc_q    <= req_is_sc && !IS_RO;
                                wdata_q    <= req_wdata;
                                wstrb_q    <= req_wstrb;
                                index_q    <= req_index;
                                tag_q      <= req_addr[31:INDEX_W+2];
                                even_idx_q <= req_even_idx;
                                odd_idx_q  <= req_odd_idx;
                                odd0_q     <= req_odd0;
                                idx1_q     <= req_row1;
                                tag1_q     <= req_addr_p1_eff[31:INDEX_W+2];
                                dual_q     <= req_dual_ok;
                                dual_ll_q  <= req_dual_ll;
                                write2_q   <= req_write2;
                                addr2_q    <= req_addr2;
                                wdata2_q   <= req_wdata2;
                                wstrb2_q   <= req_wstrb2;
                                index2_q   <= req_index2;
                                state      <= LOOKUP;
                            end else begin
                                dual_q <= 1'b0;
                                state  <= IDLE;
                            end
                        end else if (write_q && !store_postable && wb_empty) begin
                            dual_q <= 1'b0;
                            if (bypass_q) begin
                                if (!index_q[0]) valid_even[index_q[INDEX_W-1:1]] <= 1'b0;
                                else             valid_odd[index_q[INDEX_W-1:1]]  <= 1'b0;
                            end
                            state <= STORE_SEND;
                        end else if (!write_q && !hit && wb_empty) begin
                            dual_q <= 1'b0;
                            state  <= MISS_SEND;
                        end
                    end else if (write_q) begin
                        if (store_postable) begin
                            if (!wb_full) begin
                                if (posted_wr_ok && req_valid) begin
                                    addr_q     <= req_addr;
                                    write_q    <= req_write && !IS_RO;
                                    bypass_q   <= req_bypass && !IS_RO;
                                    is_lr_q    <= req_is_lr && !IS_RO;
                                    is_sc_q    <= req_is_sc && !IS_RO;
                                    wdata_q    <= req_wdata;
                                    wstrb_q    <= req_wstrb;
                                    index_q    <= req_index;
                                    tag_q      <= req_addr[31:INDEX_W+2];
                                    even_idx_q <= req_even_idx;
                                    odd_idx_q  <= req_odd_idx;
                                    odd0_q     <= req_odd0;
                                    idx1_q     <= req_row1;
                                    tag1_q     <= req_addr_p1_eff[31:INDEX_W+2];
                                    dual_q     <= req_dual_ok;
                                    dual_ll_q  <= req_dual_ll;
                                    write2_q   <= req_write2;
                                    addr2_q    <= req_addr2;
                                    wdata2_q   <= req_wdata2;
                                    wstrb2_q   <= req_wstrb2;
                                    index2_q   <= req_index2;
                                    state      <= LOOKUP;
                                end else begin
                                    state <= IDLE;
                                end
                            end
                        end else if (wb_empty) begin
                            if (bypass_q) begin
                                if (!index_q[0]) valid_even[index_q[INDEX_W-1:1]] <= 1'b0;
                                else             valid_odd[index_q[INDEX_W-1:1]]  <= 1'b0;
                            end
                            state <= STORE_SEND;
                        end
                    end else if (!bypass_q && hit) begin
                        if (req_valid) begin
                            addr_q     <= req_addr;
                            write_q    <= req_write && !IS_RO;
                            bypass_q   <= req_bypass && !IS_RO;
                            is_lr_q    <= req_is_lr && !IS_RO;
                            is_sc_q    <= req_is_sc && !IS_RO;
                            wdata_q    <= req_wdata;
                            wstrb_q    <= req_wstrb;
                            index_q    <= req_index;
                            tag_q      <= req_addr[31:INDEX_W+2];
                            even_idx_q <= req_even_idx;
                            odd_idx_q  <= req_odd_idx;
                            odd0_q     <= req_odd0;
                            idx1_q     <= req_row1;
                            tag1_q     <= req_addr_p1_eff[31:INDEX_W+2];
                            dual_q     <= req_dual_ok;
                            dual_ll_q  <= req_dual_ll;
                            write2_q   <= req_write2;
                            addr2_q    <= req_addr2;
                            wdata2_q   <= req_wdata2;
                            wstrb2_q   <= req_wstrb2;
                            index2_q   <= req_index2;
                            state      <= LOOKUP;
                        end else begin
                            state <= IDLE;
                        end
                    end else if (wb_empty) begin
                        state <= MISS_SEND;
                    end
                end
                MISS_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (!mem_resp_err && !bypass_q) begin
                                if (!index_q[0]) valid_even[index_q[INDEX_W-1:1]] <= 1'b1;
                                else             valid_odd[index_q[INDEX_W-1:1]]  <= 1'b1;
                                if (EN_PF && (addr_q[31:28] == 4'h0)) begin
                                    pf_pend_q  <= 1'b1;
                                    pf_addr_q  <= pf_next_addr;
                                    pf_index_q <= pf_next_addr[INDEX_W+1:2];
                                    pf_tag_q   <= pf_next_addr[31:INDEX_W+2];
                                end
                            end
                            resp_rdata_q <= mem_resp_rdata;
                            resp_err_q   <= mem_resp_err;
                            resp_valid_q <= 1'b1;
                            state        <= IDLE;
                        end else begin
                            state <= MISS_WAIT;
                        end
                    end
                end
                MISS_WAIT: begin
                    if (mem_resp_valid) begin
                        if (!mem_resp_err && !bypass_q) begin
                            if (!index_q[0]) valid_even[index_q[INDEX_W-1:1]] <= 1'b1;
                            else             valid_odd[index_q[INDEX_W-1:1]]  <= 1'b1;
                            if (EN_PF && (addr_q[31:28] == 4'h0)) begin
                                pf_pend_q  <= 1'b1;
                                pf_addr_q  <= pf_next_addr;
                                pf_index_q <= pf_next_addr[INDEX_W+1:2];
                                pf_tag_q   <= pf_next_addr[31:INDEX_W+2];
                            end
                        end
                        resp_rdata_q <= mem_resp_rdata;
                        resp_err_q   <= mem_resp_err;
                        resp_valid_q <= 1'b1;
                        state        <= IDLE;
                    end
                end
                PF_WAIT: begin
                    if (invalidate)
                        pf_abort_q <= 1'b1;
                    if (mem_resp_valid) begin
                        if (!mem_resp_err && !pf_abort_q && !invalidate) begin
                            if (!pf_index_q[0]) valid_even[pf_index_q[INDEX_W-1:1]] <= 1'b1;
                            else                valid_odd[pf_index_q[INDEX_W-1:1]]  <= 1'b1;
                        end
                        pf_abort_q <= 1'b0;
                        state      <= IDLE;
                    end
                end
                STORE_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (mem_resp_err || bypass_q) begin
                                if (!index_q[0]) valid_even[index_q[INDEX_W-1:1]] <= 1'b0;
                                else             valid_odd[index_q[INDEX_W-1:1]]  <= 1'b0;
                            end
                            resp_rdata_q <= is_sc_q ? mem_resp_rdata : 32'b0;
                            resp_err_q   <= mem_resp_err;
                            resp_valid_q <= 1'b1;
                            state        <= IDLE;
                        end else begin
                            state <= STORE_WAIT;
                        end
                    end
                end
                STORE_WAIT: begin
                    if (mem_resp_valid) begin
                        if (mem_resp_err || bypass_q) begin
                            if (!index_q[0]) valid_even[index_q[INDEX_W-1:1]] <= 1'b0;
                            else             valid_odd[index_q[INDEX_W-1:1]]  <= 1'b0;
                        end
                        resp_rdata_q <= is_sc_q ? mem_resp_rdata : 32'b0;
                        resp_err_q   <= mem_resp_err;
                        resp_valid_q <= 1'b1;
                        state        <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase

            if (snoop_inv_valid && !IS_RO) begin
                if (!snoop_inv_addr[2])
                    valid_even[snoop_inv_addr[INDEX_W+1:3]] <= 1'b0;
                else
                    valid_odd[snoop_inv_addr[INDEX_W+1:3]]  <= 1'b0;
            end
            if (invalidate) begin
                valid_even <= {HALF_L{1'b0}};
                valid_odd  <= {HALF_L{1'b0}};
                pf_pend_q  <= 1'b0;
                if (state == PF_WAIT)
                    pf_abort_q <= 1'b1;
            end
        end
    end

`ifndef SYNTHESIS
    initial begin
        if ((LINES < 4) || ((LINES & (LINES-1)) != 0))
            $error("LINES must be a power of two and >= 4");
        if ((WB_DEPTH < 2) || ((WB_DEPTH & (WB_DEPTH-1)) != 0))
            $error("WB_DEPTH must be a power of two and >= 2");
    end
`endif
endmodule
