`timescale 1ns/1ps
// Parameterized direct-mapped cache with:
//   - Synchronous-read/write arrays (ram_style = "block") for BRAM inference.
//   - 1-cycle back-to-back read hits in LOOKUP.
//   - Write-invalidate snoop port (snoop_inv_valid / snoop_inv_addr).
//   - Bypass / atomic passthrough (req_bypass, req_is_lr, req_is_sc, req_lock).
//   - Optional multi-entry posted write FIFO (default 8 entries) for RAM stores
//     (addr[31:28] == 4'h0) when !READ_ONLY && POSTED_STORE != 0. MMIO,
//     error-inject, and atomic accesses drain the FIFO first and stay strictly
//     synchronous.
//   - Optional sequential next-line I-cache prefetch for RAM (addr[31:28] == 4'h0)
//     when READ_ONLY != 0 && PREFETCH != 0.
module direct_mapped_cache #(
    parameter integer LINES        = 256,
    parameter integer READ_ONLY    = 0,
    parameter integer POSTED_STORE = 1,
    parameter integer WB_DEPTH     = 8,
    parameter integer PREFETCH     = 0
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
    input  logic        invalidate,
    input  logic        snoop_inv_valid,
    input  logic [31:0] snoop_inv_addr,
    output logic        resp_valid,
    output logic        resp_err,
    output logic [31:0] resp_rdata,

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
    localparam integer WB_PW   = (WB_DEPTH > 1) ? $clog2(WB_DEPTH) : 1;
    localparam integer WB_CW   = $clog2(WB_DEPTH + 1);
    localparam logic   IS_RO   = (READ_ONLY != 0);
    localparam logic   EN_POST = (POSTED_STORE != 0) && !IS_RO;
    localparam logic   EN_PF   = (PREFETCH != 0) && IS_RO;

    (* ram_style = "block" *) logic [31:0]      data_array [0:LINES-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag_array  [0:LINES-1];
    logic [LINES-1:0]                           valid_array;

    typedef enum logic [2:0] {IDLE, LOOKUP, MISS_SEND, MISS_WAIT, STORE_SEND, STORE_WAIT, PF_WAIT} state_t;
    state_t state;

    logic [31:0]        addr_q, wdata_q;
    logic               write_q, bypass_q, is_lr_q, is_sc_q;
    logic [3:0]         wstrb_q;
    logic [INDEX_W-1:0] index_q;
    logic [TAG_W-1:0]   tag_q;

    // Multi-entry posted write FIFO (D-cache only, default 8 entries)
    logic [31:0]        wb_addr_q  [0:WB_DEPTH-1];
    logic [31:0]        wb_wdata_q [0:WB_DEPTH-1];
    logic [3:0]         wb_wstrb_q [0:WB_DEPTH-1];
    logic [WB_PW-1:0]   wb_rd_ptr_q, wb_wr_ptr_q;
    logic [WB_CW-1:0]   wb_count_q;
    logic               wb_sent_q;
    logic               wb_empty, wb_full;
    logic               wb_enq, wb_deq;
    logic               store_postable;
    logic               wb_drive_mem;

    // 1-entry sequential next-line prefetch (I-cache only)
    logic               pf_pend_q, pf_abort_q;
    logic [31:0]        pf_addr_q;
    logic [INDEX_W-1:0] pf_index_q;
    logic [TAG_W-1:0]   pf_tag_q;
    logic               pf_fire;
    logic [31:0]        pf_next_addr;

    logic [INDEX_W-1:0] req_index;
    logic [31:0]        data_rdata_q;
    logic [TAG_W-1:0]   tag_rdata_q;
    logic               hit;

    logic [31:0]        resp_rdata_q;
    logic               resp_valid_q, resp_err_q;

    logic               ram_rd_en;
    logic               tag_wr_en;
    logic [INDEX_W-1:0] wr_index;
    logic [TAG_W-1:0]   wr_tag;
    logic [3:0]         data_wr_be;
    logic [31:0]        data_wr_data;
    integer k;
    integer wbi;

    assign req_index      = req_addr[INDEX_W+1:2];
    assign hit            = !bypass_q && valid_array[index_q] && (tag_rdata_q == tag_q);
    assign wb_empty       = (wb_count_q == '0);
    assign wb_full        = (wb_count_q == WB_DEPTH[WB_CW-1:0]);
    assign store_postable = EN_POST && !bypass_q && (addr_q[31:28] == 4'h0);
    assign wb_drive_mem   = EN_POST && !wb_empty && !wb_sent_q &&
                            ((state == IDLE) || (state == LOOKUP));
    assign pf_next_addr   = {addr_q[31:2], 2'b00} + 32'd4;
    assign pf_fire        = EN_PF && (state == IDLE) && !req_valid &&
                            pf_pend_q && !invalidate && (pf_addr_q[31:28] == 4'h0) &&
                            !valid_array[pf_index_q];

    logic               posted_wr_ok;
    assign posted_wr_ok = (state == LOOKUP) && write_q && store_postable && !wb_full &&
                          (!req_valid || (req_index != index_q));

    assign req_ready  = (state == IDLE) ||
                        ((state == LOOKUP) && !write_q && !bypass_q && hit) ||
                        posted_wr_ok;
    assign resp_valid = resp_valid_q ||
                        ((state == LOOKUP) && !write_q && !bypass_q && hit) ||
                        ((state == LOOKUP) && write_q && store_postable && !wb_full);
    assign resp_err   = resp_valid_q ? resp_err_q : 1'b0;
    assign resp_rdata = resp_valid ?
                        (resp_valid_q ? resp_rdata_q : (write_q ? 32'b0 : data_rdata_q))
                        : 32'b0;

    // Backing-memory request mux: foreground miss/store, posted write FIFO drain, or I-cache prefetch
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
        ram_rd_en    = req_ready && req_valid;
        tag_wr_en    = 1'b0;
        wr_index     = index_q;
        wr_tag       = tag_q;
        data_wr_be   = 4'b0000;
        data_wr_data = 32'b0;
        wb_enq       = 1'b0;
        wb_deq       = 1'b0;

        if (EN_POST && !wb_empty) begin
            if ((wb_drive_mem && mem_req_ready && mem_resp_valid) ||
                (wb_sent_q && mem_resp_valid))
                wb_deq = 1'b1;
        end

        if ((state == LOOKUP) && write_q && store_postable && !wb_full) begin
            wb_enq = 1'b1;
        end

        if (!bypass_q &&
            (((state == MISS_SEND) && mem_req_ready && mem_resp_valid && !mem_resp_err) ||
             ((state == MISS_WAIT) && mem_resp_valid && !mem_resp_err))) begin
            tag_wr_en    = 1'b1;
            data_wr_be   = 4'b1111;
            data_wr_data = mem_resp_rdata;
        end else if ((((state == IDLE) && pf_fire && mem_req_ready && mem_resp_valid) ||
                      ((state == PF_WAIT) && mem_resp_valid && !pf_abort_q)) &&
                     !mem_resp_err && !invalidate) begin
            tag_wr_en    = 1'b1;
            wr_index     = pf_index_q;
            wr_tag       = pf_tag_q;
            data_wr_be   = 4'b1111;
            data_wr_data = mem_resp_rdata;
        end else if ((state == LOOKUP) && write_q && !bypass_q && hit && !IS_RO &&
                     ((store_postable && !wb_full) || (!store_postable && wb_empty))) begin
            data_wr_be   = wstrb_q;
            data_wr_data = wdata_q;
        end
    end

    // Synchronous-read, synchronous-write memories (no reset) for block RAM inference
    always_ff @(posedge clk) begin
        if (ram_rd_en) begin
            data_rdata_q <= data_array[req_index];
            tag_rdata_q  <= tag_array[req_index];
        end
        if (tag_wr_en) begin
            tag_array[wr_index] <= wr_tag;
        end
        for (k = 0; k < 4; k = k + 1) begin
            if (data_wr_be[k])
                data_array[wr_index][k*8 +: 8] <= data_wr_data[k*8 +: 8];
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
            valid_array  <= {LINES{1'b0}};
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

            // Posted write FIFO enqueue / drain pointer management
            if (EN_POST) begin
                if (wb_drive_mem && mem_req_ready && !mem_resp_valid)
                    wb_sent_q <= 1'b1;
                if (wb_deq) begin
                    wb_sent_q   <= 1'b0;
                    wb_rd_ptr_q <= wb_rd_ptr_q + {{(WB_PW-1){1'b0}}, 1'b1};
                end
                if (wb_enq) begin
                    wb_addr_q[wb_wr_ptr_q]  <= {addr_q[31:2], 2'b00};
                    wb_wdata_q[wb_wr_ptr_q] <= wdata_q;
                    wb_wstrb_q[wb_wr_ptr_q] <= wstrb_q;
                    wb_wr_ptr_q             <= wb_wr_ptr_q + {{(WB_PW-1){1'b0}}, 1'b1};
                end
                case ({wb_enq, wb_deq})
                    2'b10:   wb_count_q <= wb_count_q + {{(WB_CW-1){1'b0}}, 1'b1};
                    2'b01:   wb_count_q <= wb_count_q - {{(WB_CW-1){1'b0}}, 1'b1};
                    default: wb_count_q <= wb_count_q;
                endcase
            end

            case (state)
                IDLE: begin
                    if (req_valid) begin
                        addr_q   <= req_addr;
                        write_q  <= req_write && !IS_RO;
                        bypass_q <= req_bypass && !IS_RO;
                        is_lr_q  <= req_is_lr && !IS_RO;
                        is_sc_q  <= req_is_sc && !IS_RO;
                        wdata_q  <= req_wdata;
                        wstrb_q  <= req_wstrb;
                        index_q  <= req_index;
                        tag_q    <= req_addr[31:INDEX_W+2];
                        state    <= LOOKUP;
                    end else if (pf_fire) begin
                        pf_pend_q <= 1'b0;
                        if (mem_req_ready) begin
                            if (mem_resp_valid) begin
                                if (!mem_resp_err && !invalidate)
                                    valid_array[pf_index_q] <= 1'b1;
                            end else begin
                                pf_abort_q <= 1'b0;
                                state      <= PF_WAIT;
                            end
                        end
                    end
                end
                LOOKUP: begin
                    if (write_q) begin
                        if (store_postable) begin
                            // 1-cycle posted store completion! Accept next request immediately if no RAW index conflict
                            if (!wb_full) begin
                                if (posted_wr_ok && req_valid) begin
                                    addr_q   <= req_addr;
                                    write_q  <= req_write && !IS_RO;
                                    bypass_q <= req_bypass && !IS_RO;
                                    is_lr_q  <= req_is_lr && !IS_RO;
                                    is_sc_q  <= req_is_sc && !IS_RO;
                                    wdata_q  <= req_wdata;
                                    wstrb_q  <= req_wstrb;
                                    index_q  <= req_index;
                                    tag_q    <= req_addr[31:INDEX_W+2];
                                    state    <= LOOKUP;
                                end else begin
                                    state <= IDLE;
                                end
                            end
                        end else if (wb_empty) begin
                            // Synchronous store / atomic / MMIO: drain FIFO first
                            if (bypass_q)
                                valid_array[index_q] <= 1'b0;
                            state <= STORE_SEND;
                        end
                    end else if (!bypass_q && hit) begin
                        if (req_valid) begin
                            addr_q   <= req_addr;
                            write_q  <= req_write && !IS_RO;
                            bypass_q <= req_bypass && !IS_RO;
                            is_lr_q  <= req_is_lr && !IS_RO;
                            is_sc_q  <= req_is_sc && !IS_RO;
                            wdata_q  <= req_wdata;
                            wstrb_q  <= req_wstrb;
                            index_q  <= req_index;
                            tag_q    <= req_addr[31:INDEX_W+2];
                            state    <= LOOKUP;
                        end else begin
                            state <= IDLE;
                        end
                    end else if (wb_empty) begin
                        // Drain FIFO before issuing a read miss or atomic load
                        state <= MISS_SEND;
                    end
                end
                MISS_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (!mem_resp_err && !bypass_q) begin
                                valid_array[index_q] <= 1'b1;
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
                            valid_array[index_q] <= 1'b1;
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
                        if (!mem_resp_err && !pf_abort_q && !invalidate)
                            valid_array[pf_index_q] <= 1'b1;
                        pf_abort_q <= 1'b0;
                        state      <= IDLE;
                    end
                end
                STORE_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (mem_resp_err || bypass_q)
                                valid_array[index_q] <= 1'b0;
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
                        if (mem_resp_err || bypass_q)
                            valid_array[index_q] <= 1'b0;
                        resp_rdata_q <= is_sc_q ? mem_resp_rdata : 32'b0;
                        resp_err_q   <= mem_resp_err;
                        resp_valid_q <= 1'b1;
                        state        <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase

            // Snoop invalidation takes priority over simultaneous fill
            if (snoop_inv_valid && !IS_RO) begin
                valid_array[snoop_inv_addr[INDEX_W+1:2]] <= 1'b0;
            end
            if (invalidate) begin
                valid_array <= {LINES{1'b0}};
                pf_pend_q   <= 1'b0;
                if (state == PF_WAIT)
                    pf_abort_q <= 1'b1;
            end
        end
    end

`ifndef SYNTHESIS
    initial begin
        if ((LINES < 2) || ((LINES & (LINES-1)) != 0))
            $error("LINES must be a power of two and >= 2");
        if ((WB_DEPTH < 2) || ((WB_DEPTH & (WB_DEPTH-1)) != 0))
            $error("WB_DEPTH must be a power of two and >= 2");
    end
`endif
endmodule
