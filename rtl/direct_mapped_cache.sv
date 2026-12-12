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
    input  logic        invalidate,
    output logic        resp_valid,
    output logic        resp_err,
    output logic [31:0] resp_rdata,

    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic        mem_req_write,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [3:0]  mem_req_wstrb,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata
);
    localparam integer INDEX_W = $clog2(LINES);
    localparam integer TAG_W   = 32 - INDEX_W - 2;

    logic [31:0]        data_array [0:LINES-1];
    logic [TAG_W-1:0]   tag_array  [0:LINES-1];
    logic               valid_array[0:LINES-1];

    typedef enum logic [2:0] {IDLE, MISS_SEND, MISS_WAIT, STORE_SEND, STORE_WAIT} state_t;
    state_t state;

    logic [31:0]        addr_q, wdata_q;
    logic [3:0]         wstrb_q;
    logic [INDEX_W-1:0] index_q;
    logic [TAG_W-1:0]   tag_q;
    integer i, k;

    assign req_ready = (state == IDLE);
    assign mem_req_valid = (state == MISS_SEND) || (state == STORE_SEND);
    assign mem_req_write = (state == STORE_SEND);
    assign mem_req_addr  = {addr_q[31:2], 2'b00};
    assign mem_req_wdata = wdata_q;
    assign mem_req_wstrb = wstrb_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            resp_valid <= 1'b0;
            resp_err <= 1'b0;
            resp_rdata <= 32'b0;
            addr_q <= 32'b0;
            wdata_q <= 32'b0;
            wstrb_q <= 4'b0;
            index_q <= '0;
            tag_q <= '0;
            for (i = 0; i < LINES; i = i + 1)
                valid_array[i] <= 1'b0;
        end else begin
            resp_valid <= 1'b0;
            resp_err <= 1'b0;
            case (state)
                IDLE: begin
                    if (req_valid && req_ready) begin
                        addr_q  <= req_addr;
                        wdata_q <= req_wdata;
                        wstrb_q <= req_wstrb;
                        index_q <= req_addr[INDEX_W+1:2];
                        tag_q   <= req_addr[31:INDEX_W+2];

                        if (req_write && !READ_ONLY) begin
                            if (valid_array[req_addr[INDEX_W+1:2]] &&
                                tag_array[req_addr[INDEX_W+1:2]] == req_addr[31:INDEX_W+2]) begin
                                for (k = 0; k < 4; k = k + 1)
                                    if (req_wstrb[k])
                                        data_array[req_addr[INDEX_W+1:2]][k*8 +: 8] <= req_wdata[k*8 +: 8];
                            end
                            state <= STORE_SEND;
                        end else if (valid_array[req_addr[INDEX_W+1:2]] &&
                                     tag_array[req_addr[INDEX_W+1:2]] == req_addr[31:INDEX_W+2]) begin
                            resp_rdata <= data_array[req_addr[INDEX_W+1:2]];
                            resp_valid <= 1'b1;
                        end else begin
                            state <= MISS_SEND;
                        end
                    end
                end
                MISS_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (!mem_resp_err) begin
                                data_array[index_q] <= mem_resp_rdata;
                                tag_array[index_q] <= tag_q;
                                valid_array[index_q] <= 1'b1;
                            end
                            resp_rdata <= mem_resp_rdata;
                            resp_err <= mem_resp_err;
                            resp_valid <= 1'b1;
                            state <= IDLE;
                        end else begin
                            state <= MISS_WAIT;
                        end
                    end
                end
                MISS_WAIT: begin
                    if (mem_resp_valid) begin
                        if (!mem_resp_err) begin
                            data_array[index_q] <= mem_resp_rdata;
                            tag_array[index_q] <= tag_q;
                            valid_array[index_q] <= 1'b1;
                        end
                        resp_rdata <= mem_resp_rdata;
                        resp_err <= mem_resp_err;
                        resp_valid <= 1'b1;
                        state <= IDLE;
                    end
                end
                STORE_SEND: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (mem_resp_err)
                                valid_array[index_q] <= 1'b0;
                            resp_rdata <= 32'b0;
                            resp_err <= mem_resp_err;
                            resp_valid <= 1'b1;
                            state <= IDLE;
                        end else begin
                            state <= STORE_WAIT;
                        end
                    end
                end
                STORE_WAIT: begin
                    if (mem_resp_valid) begin
                        if (mem_resp_err)
                            valid_array[index_q] <= 1'b0;
                        resp_rdata <= 32'b0;
                        resp_err <= mem_resp_err;
                        resp_valid <= 1'b1;
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
            if (invalidate) begin
                for (i = 0; i < LINES; i = i + 1)
                    valid_array[i] <= 1'b0;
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
