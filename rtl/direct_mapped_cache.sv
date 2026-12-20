`timescale 1ns/1ps
module direct_mapped_cache #(
    parameter integer LINES = 256,
    parameter integer READ_ONLY = 0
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

    (* ram_style = "block" *) logic [31:0]      data_array [0:LINES-1];
    (* ram_style = "block" *) logic [TAG_W-1:0] tag_array  [0:LINES-1];
    logic [LINES-1:0]                           valid_array;

    typedef enum logic [2:0] {IDLE, LOOKUP, MISS_SEND, MISS_WAIT, STORE_SEND, STORE_WAIT} state_t;
    state_t state;

    logic [31:0]        addr_q, wdata_q;
    logic               write_q, bypass_q, is_lr_q, is_sc_q;
    logic [3:0]         wstrb_q;
    logic [INDEX_W-1:0] index_q;
    logic [TAG_W-1:0]   tag_q;

    logic [INDEX_W-1:0] req_index;
    logic [31:0]        data_rdata_q;
    logic [TAG_W-1:0]   tag_rdata_q;
    logic               hit;

    logic [31:0]        resp_rdata_q;
    logic               resp_valid_q, resp_err_q;

    logic               ram_rd_en;
    logic               tag_wr_en;
    logic [3:0]         data_wr_be;
    logic [31:0]        data_wr_data;
    integer k;

    assign req_index     = req_addr[INDEX_W+1:2];
    assign hit           = !bypass_q && valid_array[index_q] && (tag_rdata_q == tag_q);
    assign req_ready     = (state == IDLE) || ((state == LOOKUP) && !write_q && !bypass_q && hit);
    assign resp_valid    = resp_valid_q || ((state == LOOKUP) && !write_q && !bypass_q && hit);
    assign resp_err      = resp_valid_q ? resp_err_q : 1'b0;
    assign resp_rdata = resp_valid ?
                    (resp_valid_q ? resp_rdata_q : data_rdata_q)
                    : 32'b0;
    assign mem_req_valid = (state == MISS_SEND) || (state == STORE_SEND);
    assign mem_req_write = (state == STORE_SEND);
    assign mem_req_addr  = {addr_q[31:2], 2'b00};
    assign mem_req_wdata = wdata_q;
    assign mem_req_wstrb = wstrb_q;
    assign mem_req_is_lr = (state == MISS_SEND) && is_lr_q && !READ_ONLY;
    assign mem_req_is_sc = (state == STORE_SEND) && is_sc_q && !READ_ONLY;
    assign mem_req_lock  = !READ_ONLY && req_lock;

    always_comb begin
        ram_rd_en    = req_ready && req_valid;
        tag_wr_en    = 1'b0;
        data_wr_be   = 4'b0000;
        data_wr_data = 32'b0;

        if (!bypass_q &&
            (((state == MISS_SEND) && mem_req_ready && mem_resp_valid && !mem_resp_err) ||
             ((state == MISS_WAIT) && mem_resp_valid && !mem_resp_err))) begin
            tag_wr_en    = 1'b1;
            data_wr_be   = 4'b1111;
            data_wr_data = mem_resp_rdata;
        end else if ((state == LOOKUP) && write_q && !bypass_q && hit && !READ_ONLY) begin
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
            tag_array[index_q] <= tag_q;
        end
        for (k = 0; k < 4; k = k + 1) begin
            if (data_wr_be[k])
                data_array[index_q][k*8 +: 8] <= data_wr_data[k*8 +: 8];
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            resp_valid_q <= 1'b0;
            resp_err_q <= 1'b0;
            resp_rdata_q <= 32'b0;
            addr_q <= 32'b0;
            write_q <= 1'b0;
            bypass_q <= 1'b0;
            is_lr_q <= 1'b0;
            is_sc_q <= 1'b0;
            wdata_q <= 32'b0;
            wstrb_q <= 4'b0;
            index_q <= '0;
            tag_q <= '0;
            valid_array <= {LINES{1'b0}};
        end else begin
            resp_valid_q <= 1'b0;
            resp_err_q <= 1'b0;
            case (state)
                IDLE: begin
                    if (req_valid) begin
                        addr_q   <= req_addr;
                        write_q  <= req_write && !READ_ONLY;
                        bypass_q <= req_bypass && !READ_ONLY;
                        is_lr_q  <= req_is_lr && !READ_ONLY;
                        is_sc_q  <= req_is_sc && !READ_ONLY;
                        wdata_q  <= req_wdata;
                        wstrb_q  <= req_wstrb;
                        index_q  <= req_index;
                        tag_q    <= req_addr[31:INDEX_W+2];
                        state    <= LOOKUP;
                    end
                end
                LOOKUP: begin
                    if (write_q) begin
                        if (bypass_q)
                            valid_array[index_q] <= 1'b0;
                        state <= STORE_SEND;
                    end else if (!bypass_q && hit) begin
                        if (req_valid) begin
                            addr_q   <= req_addr;
                            write_q  <= req_write && !READ_ONLY;
                            bypass_q <= req_bypass && !READ_ONLY;
                            is_lr_q  <= req_is_lr && !READ_ONLY;
                            is_sc_q  <= req_is_sc && !READ_ONLY;
                            wdata_q  <= req_wdata;
                            wstrb_q  <= req_wstrb;
                            index_q  <= req_index;
                            tag_q    <= req_addr[31:INDEX_W+2];
                            state    <= LOOKUP;
                        end else begin
                            state <= IDLE;
                        end
                    end else begin
                        state <= MISS_SEND;
                    end
                end
                MISS_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (!mem_resp_err && !bypass_q)
                                valid_array[index_q] <= 1'b1;
                            resp_rdata_q <= mem_resp_rdata;
                            resp_err_q <= mem_resp_err;
                            resp_valid_q <= 1'b1;
                            state <= IDLE;
                        end else begin
                            state <= MISS_WAIT;
                        end
                    end
                end
                MISS_WAIT: begin
                    if (mem_resp_valid) begin
                        if (!mem_resp_err && !bypass_q)
                            valid_array[index_q] <= 1'b1;
                        resp_rdata_q <= mem_resp_rdata;
                        resp_err_q <= mem_resp_err;
                        resp_valid_q <= 1'b1;
                        state <= IDLE;
                    end
                end
                STORE_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (mem_resp_err || bypass_q)
                                valid_array[index_q] <= 1'b0;
                            resp_rdata_q <= is_sc_q ? mem_resp_rdata : 32'b0;
                            resp_err_q <= mem_resp_err;
                            resp_valid_q <= 1'b1;
                            state <= IDLE;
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
                        resp_err_q <= mem_resp_err;
                        resp_valid_q <= 1'b1;
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
            // Snoop invalidation takes priority over simultaneous fill
            if (snoop_inv_valid && !READ_ONLY) begin
                valid_array[snoop_inv_addr[INDEX_W+1:2]] <= 1'b0;
            end
            if (invalidate) begin
                valid_array <= {LINES{1'b0}};
            end
        end
    end


`ifndef SYNTHESIS
    initial begin
        if ((LINES < 2) || ((LINES & (LINES-1)) != 0))
            $error("LINES must be a power of two and >= 2");
    end
`endif
endmodule
