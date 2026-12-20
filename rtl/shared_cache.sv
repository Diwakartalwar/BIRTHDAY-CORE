`timescale 1ns/1ps
// Parameterized 2-way set-associative shared cache for L2 and L3 / APU LLC.
//
// Features:
//   - 2-way set-associative with per-set 1-bit LRU replacement.
//   - Synchronous-read/write data & tag arrays (ram_style = "block") for BRAM.
//   - Configurable WRITE_BACK mode:
//       * WRITE_BACK = 0 (L2): write-through to L3 so CPU writes are immediately
//         visible to GPU via the shared L3/APU LLC.
//       * WRITE_BACK = 1 (L3): write-back + write-allocate with dirty tracking
//         to absorb CPU + GPU traffic before external DRAM/SRAM.
//   - Only caches RAM range (addr[31:28] == 4'h0); MMIO/error regions bypass.
//   - Snoop-invalidate port for cross-agent coherency (e.g. GPU writes -> L2).
//   - Built-in performance counters: hit_cnt, miss_cnt, wb_cnt.
module shared_cache #(
    parameter integer SETS       = 1024, // 2 ways * SETS * 4 bytes (e.g. 1024 -> 8 KiB, 8192 -> 64 KiB)
    parameter integer WRITE_BACK = 1
) (
    input  logic        clk,
    input  logic        rst_n,

    // Upstream request/response (from crossbar / CPU cluster / APU xbar)
    input  logic        req_valid,
    output logic        req_ready,
    input  logic        req_write,
    input  logic [31:0] req_addr,
    input  logic [31:0] req_wdata,
    input  logic [3:0]  req_wstrb,
    output logic        resp_valid,
    output logic        resp_err,
    output logic [31:0] resp_rdata,

    // Coherency snoop-invalidate input
    input  logic        snoop_inv_valid,
    input  logic [31:0] snoop_inv_addr,

    // Downstream backing-memory / next-level cache port
    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic        mem_req_write,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [3:0]  mem_req_wstrb,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata,

    // Observability counters
    output logic [31:0] hit_cnt,
    output logic [31:0] miss_cnt,
    output logic [31:0] wb_cnt
);
    localparam integer INDEX_W = $clog2(SETS);
    localparam integer TAG_W   = 32 - INDEX_W - 2;
    localparam logic   EN_WB   = (WRITE_BACK != 0);

    // 2 ways of data & tag arrays (no reset for BRAM inference)
    (* ram_style = "block" *) logic [31:0]      data0_arr [0:SETS-1];
    (* ram_style = "block" *) logic [31:0]      data1_arr [0:SETS-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag0_arr  [0:SETS-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag1_arr  [0:SETS-1];

    logic [SETS-1:0] valid0_q, valid1_q;
    logic [SETS-1:0] dirty0_q, dirty1_q;
    logic [SETS-1:0] lru_q; // 0 = way0 is LRU (evict next), 1 = way1 is LRU

    typedef enum logic [2:0] {
        IDLE,
        LOOKUP,
        WB_SEND,
        WB_WAIT,
        MISS_SEND,
        MISS_WAIT,
        WT_SEND,
        WT_WAIT
    } state_t;
    state_t state;

    logic [31:0]        addr_q, wdata_q;
    logic               write_q, cacheable_q;
    logic [3:0]         wstrb_q;
    logic [INDEX_W-1:0] index_q;
    logic [TAG_W-1:0]   tag_q;
    logic               victim_way_q;
    logic [31:0]        wb_addr_q, wb_data_q;

    logic [INDEX_W-1:0] req_index;
    logic [31:0]        d0_q, d1_q;
    logic [TAG_W-1:0]   t0_q, t1_q;
    logic               hit0, hit1, hit, hit_way;
    logic               victim_way, victim_dirty;
    logic [31:0]        merged_fill;
    logic               resp_valid_q, resp_err_q;
    logic [31:0]        resp_rdata_q;
    logic               ram_rd_en;
    integer             k;

    assign req_index    = req_addr[INDEX_W+1:2];
    assign hit0         = cacheable_q && valid0_q[index_q] && (t0_q == tag_q);
    assign hit1         = cacheable_q && valid1_q[index_q] && (t1_q == tag_q);
    assign hit          = hit0 || hit1;
    assign hit_way      = hit1;
    assign victim_way   = !valid0_q[index_q] ? 1'b0 :
                          (!valid1_q[index_q] ? 1'b1 : lru_q[index_q]);
    assign victim_dirty = EN_WB && (victim_way ? (valid1_q[index_q] && dirty1_q[index_q])
                                               : (valid0_q[index_q] && dirty0_q[index_q]));

    // Merge incoming fill data with pending write bytes (for write-back write-allocate)
    always_comb begin
        merged_fill = mem_resp_rdata;
        if (write_q && EN_WB) begin
            for (k = 0; k < 4; k = k + 1)
                if (wstrb_q[k])
                    merged_fill[k*8 +: 8] = wdata_q[k*8 +: 8];
        end
    end

    assign ram_rd_en  = (state == IDLE) && req_valid;
    assign req_ready  = (state == IDLE);
    assign resp_valid = resp_valid_q;
    assign resp_err   = resp_err_q;
    assign resp_rdata = resp_rdata_q;

    // Downstream request mux
    always_comb begin
        mem_req_valid = 1'b0;
        mem_req_write = 1'b0;
        mem_req_addr  = {addr_q[31:2], 2'b00};
        mem_req_wdata = wdata_q;
        mem_req_wstrb = wstrb_q;

        case (state)
            WB_SEND: begin
                mem_req_valid = 1'b1;
                mem_req_write = 1'b1;
                mem_req_addr  = wb_addr_q;
                mem_req_wdata = wb_data_q;
                mem_req_wstrb = 4'b1111;
            end
            MISS_SEND: begin
                mem_req_valid = 1'b1;
                mem_req_write = 1'b0;
                mem_req_addr  = {addr_q[31:2], 2'b00};
                mem_req_wdata = 32'd0;
                mem_req_wstrb = 4'b0000;
            end
            WT_SEND: begin
                mem_req_valid = 1'b1;
                mem_req_write = 1'b1;
                mem_req_addr  = {addr_q[31:2], 2'b00};
                mem_req_wdata = wdata_q;
                mem_req_wstrb = wstrb_q;
            end
            default: ;
        endcase
    end

    // Synchronous array read & write
    always_ff @(posedge clk) begin
        if (ram_rd_en) begin
            d0_q <= data0_arr[req_index];
            d1_q <= data1_arr[req_index];
            t0_q <= tag0_arr[req_index];
            t1_q <= tag1_arr[req_index];
        end

        // Write hit update
        if ((state == LOOKUP) && write_q && hit) begin
            if (!hit_way) begin
                for (k = 0; k < 4; k = k + 1)
                    if (wstrb_q[k])
                        data0_arr[index_q][k*8 +: 8] <= wdata_q[k*8 +: 8];
            end else begin
                for (k = 0; k < 4; k = k + 1)
                    if (wstrb_q[k])
                        data1_arr[index_q][k*8 +: 8] <= wdata_q[k*8 +: 8];
            end
        end

        // Fill on miss completion
        if (cacheable_q &&
            (((state == MISS_SEND) && mem_req_ready && mem_resp_valid && !mem_resp_err) ||
             ((state == MISS_WAIT) && mem_resp_valid && !mem_resp_err))) begin
            if (!victim_way_q) begin
                tag0_arr[index_q]  <= tag_q;
                data0_arr[index_q] <= merged_fill;
            end else begin
                tag1_arr[index_q]  <= tag_q;
                data1_arr[index_q] <= merged_fill;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            valid0_q     <= {SETS{1'b0}};
            valid1_q     <= {SETS{1'b0}};
            dirty0_q     <= {SETS{1'b0}};
            dirty1_q     <= {SETS{1'b0}};
            lru_q        <= {SETS{1'b0}};
            addr_q       <= 32'd0;
            wdata_q      <= 32'd0;
            wstrb_q      <= 4'd0;
            write_q      <= 1'b0;
            cacheable_q  <= 1'b0;
            index_q      <= '0;
            tag_q        <= '0;
            victim_way_q <= 1'b0;
            wb_addr_q    <= 32'd0;
            wb_data_q    <= 32'd0;
            resp_valid_q <= 1'b0;
            resp_err_q   <= 1'b0;
            resp_rdata_q <= 32'd0;
            hit_cnt      <= 32'd0;
            miss_cnt     <= 32'd0;
            wb_cnt       <= 32'd0;
        end else begin
            resp_valid_q <= 1'b0;
            resp_err_q   <= 1'b0;

            case (state)
                IDLE: begin
                    if (req_valid) begin
                        addr_q      <= req_addr;
                        wdata_q     <= req_wdata;
                        wstrb_q     <= req_wstrb;
                        write_q     <= req_write;
                        cacheable_q <= (req_addr[31:28] == 4'h0);
                        index_q     <= req_index;
                        tag_q       <= req_addr[31:INDEX_W+2];
                        state       <= LOOKUP;
                    end
                end
                LOOKUP: begin
                    if (!cacheable_q) begin
                        if (write_q) state <= WT_SEND;
                        else         state <= MISS_SEND;
                    end else if (hit) begin
                        hit_cnt        <= hit_cnt + 32'd1;
                        lru_q[index_q] <= ~hit_way;
                        if (write_q) begin
                            if (EN_WB) begin
                                if (!hit_way) dirty0_q[index_q] <= 1'b1;
                                else          dirty1_q[index_q] <= 1'b1;
                                resp_valid_q <= 1'b1;
                                resp_rdata_q <= 32'd0;
                                state        <= IDLE;
                            end else begin
                                state <= WT_SEND;
                            end
                        end else begin
                            resp_valid_q <= 1'b1;
                            resp_rdata_q <= hit_way ? d1_q : d0_q;
                            state        <= IDLE;
                        end
                    end else begin
                        miss_cnt <= miss_cnt + 32'd1;
                        if (write_q && !EN_WB) begin
                            // Write-through no-write-allocate on miss
                            state <= WT_SEND;
                        end else begin
                            victim_way_q <= victim_way;
                            if (victim_dirty) begin
                                wb_addr_q <= victim_way ? {t1_q, index_q, 2'b00} : {t0_q, index_q, 2'b00};
                                wb_data_q <= victim_way ? d1_q : d0_q;
                                wb_cnt    <= wb_cnt + 32'd1;
                                state     <= WB_SEND;
                            end else begin
                                state <= MISS_SEND;
                            end
                        end
                    end
                end
                WB_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (!victim_way_q) dirty0_q[index_q] <= 1'b0;
                            else               dirty1_q[index_q] <= 1'b0;
                            state <= MISS_SEND;
                        end else begin
                            state <= WB_WAIT;
                        end
                    end
                end
                WB_WAIT: begin
                    if (mem_resp_valid) begin
                        if (!victim_way_q) dirty0_q[index_q] <= 1'b0;
                        else               dirty1_q[index_q] <= 1'b0;
                        state <= MISS_SEND;
                    end
                end
                MISS_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (cacheable_q && !mem_resp_err) begin
                                if (!victim_way_q) begin
                                    valid0_q[index_q] <= 1'b1;
                                    dirty0_q[index_q] <= write_q && EN_WB;
                                end else begin
                                    valid1_q[index_q] <= 1'b1;
                                    dirty1_q[index_q] <= write_q && EN_WB;
                                end
                                lru_q[index_q] <= ~victim_way_q;
                            end
                            resp_valid_q <= 1'b1;
                            resp_err_q   <= mem_resp_err;
                            resp_rdata_q <= write_q ? 32'd0 : mem_resp_rdata;
                            state        <= IDLE;
                        end else begin
                            state <= MISS_WAIT;
                        end
                    end
                end
                MISS_WAIT: begin
                    if (mem_resp_valid) begin
                        if (cacheable_q && !mem_resp_err) begin
                            if (!victim_way_q) begin
                                valid0_q[index_q] <= 1'b1;
                                dirty0_q[index_q] <= write_q && EN_WB;
                            end else begin
                                valid1_q[index_q] <= 1'b1;
                                dirty1_q[index_q] <= write_q && EN_WB;
                            end
                            lru_q[index_q] <= ~victim_way_q;
                        end
                        resp_valid_q <= 1'b1;
                        resp_err_q   <= mem_resp_err;
                        resp_rdata_q <= write_q ? 32'd0 : mem_resp_rdata;
                        state        <= IDLE;
                    end
                end
                WT_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            resp_valid_q <= 1'b1;
                            resp_err_q   <= mem_resp_err;
                            resp_rdata_q <= 32'd0;
                            state        <= IDLE;
                        end else begin
                            state <= WT_WAIT;
                        end
                    end
                end
                WT_WAIT: begin
                    if (mem_resp_valid) begin
                        resp_valid_q <= 1'b1;
                        resp_err_q   <= mem_resp_err;
                        resp_rdata_q <= 32'd0;
                        state        <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase

            // Snoop invalidation takes priority over simultaneous fill
            if (snoop_inv_valid) begin
                valid0_q[snoop_inv_addr[INDEX_W+1:2]] <= 1'b0;
                valid1_q[snoop_inv_addr[INDEX_W+1:2]] <= 1'b0;
                dirty0_q[snoop_inv_addr[INDEX_W+1:2]] <= 1'b0;
                dirty1_q[snoop_inv_addr[INDEX_W+1:2]] <= 1'b0;
            end
        end
    end
endmodule
