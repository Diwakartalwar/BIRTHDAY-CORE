`timescale 1ns/1ps
module birthday_soc (
    input logic clk,
    input logic rst_n,

    output logic        imem_req_valid,
    input  logic        imem_req_ready,
    output logic [31:0] imem_req_addr,
    input  logic        imem_resp_valid,
    input  logic [31:0] imem_resp_rdata,

    output logic        dmem_req_valid,
    input  logic        dmem_req_ready,
    output logic        dmem_req_write,
    output logic [31:0] dmem_req_addr,
    output logic [31:0] dmem_req_wdata,
    output logic [3:0]  dmem_req_wstrb,
    input  logic        dmem_resp_valid,
    input  logic [31:0] dmem_resp_rdata,

    output logic [31:0] pc_debug,
    output logic        trap
);
    logic ic_req_valid, ic_req_ready, ic_resp_valid;
    logic [31:0] ic_req_addr, ic_resp_rdata;
    logic dc_req_valid, dc_req_ready, dc_req_write, dc_resp_valid;
    logic [31:0] dc_req_addr, dc_req_wdata, dc_resp_rdata;
    logic [3:0] dc_req_wstrb;

    logic ic_mem_req_valid, ic_mem_req_ready, ic_mem_resp_valid;
    logic [31:0] ic_mem_req_addr, ic_mem_resp_rdata;
    logic dc_mem_req_valid, dc_mem_req_ready, dc_mem_req_write, dc_mem_resp_valid;
    logic [31:0] dc_mem_req_addr, dc_mem_req_wdata, dc_mem_resp_rdata;
    logic [3:0] dc_mem_req_wstrb;

    birthday_core u_core (
        .clk(clk), .rst_n(rst_n),
        .i_req_valid(ic_req_valid), .i_req_ready(ic_req_ready), .i_req_addr(ic_req_addr),
        .i_resp_valid(ic_resp_valid), .i_resp_rdata(ic_resp_rdata),
        .d_req_valid(dc_req_valid), .d_req_ready(dc_req_ready), .d_req_write(dc_req_write),
        .d_req_addr(dc_req_addr), .d_req_wdata(dc_req_wdata), .d_req_wstrb(dc_req_wstrb),
        .d_resp_valid(dc_resp_valid), .d_resp_rdata(dc_resp_rdata),
        .pc_debug(pc_debug), .trap(trap)
    );

    direct_mapped_cache #(.LINES(256), .READ_ONLY(1)) u_icache (
        .clk(clk), .rst_n(rst_n),
        .req_valid(ic_req_valid), .req_ready(ic_req_ready), .req_write(1'b0),
        .req_addr(ic_req_addr), .req_wdata(32'b0), .req_wstrb(4'b0),
        .resp_valid(ic_resp_valid), .resp_rdata(ic_resp_rdata),
        .mem_req_valid(ic_mem_req_valid), .mem_req_ready(ic_mem_req_ready),
        .mem_req_write(), .mem_req_addr(ic_mem_req_addr), .mem_req_wdata(),
        .mem_req_wstrb(), .mem_resp_valid(ic_mem_resp_valid), .mem_resp_rdata(ic_mem_resp_rdata)
    );

    direct_mapped_cache #(.LINES(256), .READ_ONLY(0)) u_dcache (
        .clk(clk), .rst_n(rst_n),
        .req_valid(dc_req_valid), .req_ready(dc_req_ready), .req_write(dc_req_write),
        .req_addr(dc_req_addr), .req_wdata(dc_req_wdata), .req_wstrb(dc_req_wstrb),
        .resp_valid(dc_resp_valid), .resp_rdata(dc_resp_rdata),
        .mem_req_valid(dc_mem_req_valid), .mem_req_ready(dc_mem_req_ready),
        .mem_req_write(dc_mem_req_write), .mem_req_addr(dc_mem_req_addr),
        .mem_req_wdata(dc_mem_req_wdata), .mem_req_wstrb(dc_mem_req_wstrb),
        .mem_resp_valid(dc_mem_resp_valid), .mem_resp_rdata(dc_mem_resp_rdata)
    );

    assign imem_req_valid = ic_mem_req_valid;
    assign imem_req_addr = ic_mem_req_addr;
    assign ic_mem_req_ready = imem_req_ready;
    assign ic_mem_resp_valid = imem_resp_valid;
    assign ic_mem_resp_rdata = imem_resp_rdata;

    assign dmem_req_valid = dc_mem_req_valid;
    assign dmem_req_write = dc_mem_req_write;
    assign dmem_req_addr = dc_mem_req_addr;
    assign dmem_req_wdata = dc_mem_req_wdata;
    assign dmem_req_wstrb = dc_mem_req_wstrb;
    assign dc_mem_req_ready = dmem_req_ready;
    assign dc_mem_resp_valid = dmem_resp_valid;
    assign dc_mem_resp_rdata = dmem_resp_rdata;
endmodule
