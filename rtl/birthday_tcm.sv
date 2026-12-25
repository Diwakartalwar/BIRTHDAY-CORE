`timescale 1ns/1ps
// Reusable 1 KiB (default: 256 x 32-bit) Tightly Coupled Memory (TCM).
// Provides deterministic single-cycle local read/write with byte strobes and
// zero cache-miss / crossbar latency. Inferred as BRAM/SRAM in synthesis.
module birthday_tcm #(
    parameter integer WORDS = 256
) (
    input  logic        clk,
    input  logic        rst_n,

    // Port A (CPU / local host access)
    input  logic        a_valid,
    input  logic        a_write,
    input  logic [9:0]  a_addr,
    input  logic [31:0] a_wdata,
    input  logic [3:0]  a_wstrb,
    output logic        a_resp_valid,
    output logic [31:0] a_rdata,

    // Port B (optional accelerator / second local port)
    input  logic        b_valid,
    input  logic        b_write,
    input  logic [9:0]  b_addr,
    input  logic [31:0] b_wdata,
    input  logic [3:0]  b_wstrb,
    output logic [31:0] b_rdata_comb
);
    localparam integer AW = (WORDS > 1) ? $clog2(WORDS) : 1;

    (* ram_style = "block" *) logic [31:0] mem [0:WORDS-1];
    integer i, k;

    // Port B combinational read for zero-wait accelerator compute engines
    assign b_rdata_comb = mem[b_addr[AW+1:2]];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_resp_valid <= 1'b0;
            a_rdata      <= 32'd0;
            for (i = 0; i < WORDS; i = i + 1)
                mem[i] <= 32'd0;
        end else begin
            a_resp_valid <= 1'b0;
            if (a_valid) begin
                a_resp_valid <= 1'b1;
                if (a_write) begin
                    for (k = 0; k < 4; k = k + 1)
                        if (a_wstrb[k])
                            mem[a_addr[AW+1:2]][k*8 +: 8] <= a_wdata[k*8 +: 8];
                end else begin
                    a_rdata <= mem[a_addr[AW+1:2]];
                end
            end
            if (b_valid && b_write) begin
                for (k = 0; k < 4; k = k + 1)
                    if (b_wstrb[k])
                        mem[b_addr[AW+1:2]][k*8 +: 8] <= b_wdata[k*8 +: 8];
            end
        end
    end
endmodule
