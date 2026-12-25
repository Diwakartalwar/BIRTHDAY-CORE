`timescale 1ns/1ps
// End-to-end testbench for birthday_rvc_fetch (RV32C compressed + straddling 32-bit fetch).
module tb_rvc_core;
    logic clk, rst_n;
    initial clk = 1'b0;
    always #5 clk = ~clk;

    logic        core_req_valid, core_req_ready, core_resp_valid, core_resp_err, core_resp_is_c;
    logic [31:0] core_req_addr, core_resp_rdata;
    logic        mem_req_valid, mem_req_ready, mem_resp_valid, mem_resp_err;
    logic [31:0] mem_req_addr, mem_resp_rdata;
    logic [31:0] mem [0:15];

    birthday_rvc_fetch dut (
        .clk(clk), .rst_n(rst_n),
        .core_req_valid(core_req_valid), .core_req_ready(core_req_ready),
        .core_req_addr(core_req_addr), .core_resp_valid(core_resp_valid),
        .core_resp_err(core_resp_err), .core_resp_rdata(core_resp_rdata),
        .core_resp_is_c(core_resp_is_c),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_addr(mem_req_addr), .mem_resp_valid(mem_resp_valid),
        .mem_resp_err(mem_resp_err), .mem_resp_rdata(mem_resp_rdata)
    );

    assign mem_req_ready = 1'b1;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_resp_valid <= 1'b0; mem_resp_err <= 1'b0; mem_resp_rdata <= 32'd0;
        end else begin
            mem_resp_valid <= mem_req_valid;
            mem_resp_err   <= 1'b0;
            if (mem_req_valid) mem_resp_rdata <= mem[mem_req_addr[5:2]];
        end
    end

    task automatic fetch(input [31:0] addr, output [31:0] insn, output logic is_c);
        integer t;
        begin
            @(negedge clk);
            core_req_valid = 1'b1; core_req_addr = addr;
            @(posedge clk);
            @(negedge clk);
            core_req_valid = 1'b0;
            for (t = 0; t < 10 && !core_resp_valid; t = t + 1) @(posedge clk);
            if (!core_resp_valid) $fatal(1, "TIMEOUT fetching 0x%08x", addr);
            insn = core_resp_rdata;
            is_c = core_resp_is_c;
        end
    endtask

    logic [31:0] insn;
    logic is_c;
    integer i;
    initial begin
        for (i = 0; i < 16; i = i + 1) mem[i] = 32'h0001_0001;
        // Pack mixed 16-bit and 32-bit instructions:
        //   0x00: C.LI   x10, 5        (16'h4515)  -> ADDI x10, x0, 5  (32'h0050_0513)
        //   0x02: C.ADDI x10, 3        (16'h050D)  -> ADDI x10, x10, 3 (32'h0035_0513)
        //   0x04: ADD    x11, x10, x10 (32'h00A5_05B3)
        //   0x08: C.NOP                (16'h0001)  -> ADDI x0, x0, 0   (32'h0000_0013)
        //   0x0A: SUB    x12, x11, x10 (32'h40A5_8633) -- straddles word 2 (0x08) and word 3 (0x0C)!
        mem[0] = {16'h050D, 16'h4515};
        mem[1] = 32'h00A5_05B3;
        mem[2] = {16'h8633, 16'h0001};
        mem[3] = {16'h0001, 16'h40A5};

        core_req_valid = 1'b0; core_req_addr = 32'd0;
        rst_n = 1'b0;
        repeat (4) @(posedge clk);
        rst_n = 1'b1;

        fetch(32'h00, insn, is_c);
        if (!is_c || insn !== 32'h0050_0513) $fatal(1, "FAIL @0x00: is_c=%0b insn=0x%08x", is_c, insn);

        fetch(32'h02, insn, is_c);
        if (!is_c || insn !== 32'h0035_0513) $fatal(1, "FAIL @0x02: is_c=%0b insn=0x%08x", is_c, insn);

        fetch(32'h04, insn, is_c);
        if (is_c || insn !== 32'h00A5_05B3) $fatal(1, "FAIL @0x04: is_c=%0b insn=0x%08x", is_c, insn);

        fetch(32'h08, insn, is_c);
        if (!is_c || insn !== 32'h0000_0013) $fatal(1, "FAIL @0x08: is_c=%0b insn=0x%08x", is_c, insn);

        fetch(32'h0A, insn, is_c);
        if (is_c || insn !== 32'h40A5_8633) $fatal(1, "FAIL @0x0A straddle: is_c=%0b insn=0x%08x", is_c, insn);

        $display("PASS tb_rvc_core (5/5: C.LI@0x00, C.ADDI@0x02, ADD@0x04, C.NOP@0x08, straddle SUB@0x0A)");
        $finish;
    end
endmodule
