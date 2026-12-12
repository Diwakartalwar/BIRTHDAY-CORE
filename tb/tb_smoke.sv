`timescale 1ns/1ps
module tb_smoke;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic imem_req_valid, imem_req_ready, imem_resp_valid;
    logic [31:0] imem_req_addr, imem_resp_rdata;
    logic dmem_req_valid, dmem_req_ready, dmem_req_write, dmem_resp_valid;
    logic [31:0] dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0] dmem_req_wstrb;
    logic [31:0] pc_debug;
    logic trap;

    logic [31:0] mem [0:255];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_resp_valid(dmem_resp_valid), .dmem_resp_rdata(dmem_resp_rdata),
        .pc_debug(pc_debug), .trap(trap)
    );

    assign imem_req_ready = !imem_pending;
    assign dmem_req_ready = !dmem_pending;

    integer j;

    always_ff @(posedge clk) begin
        imem_resp_valid <= 0;
        dmem_resp_valid <= 0;
        if (imem_req_valid && imem_req_ready) begin
            imem_pending <= 1;
            imem_pending_addr <= imem_req_addr;
        end
        if (imem_pending) begin
            imem_resp_valid <= 1;
            imem_resp_rdata <= mem[imem_pending_addr[9:2]];
            imem_pending <= 0;
        end
        if (dmem_req_valid && dmem_req_ready) begin
            dmem_pending <= 1;
            dmem_pending_addr <= dmem_req_addr;
            if (dmem_req_write) begin
                for (j = 0; j < 4; j = j + 1)
                    if (dmem_req_wstrb[j])
                        mem[dmem_req_addr[9:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
            end
        end
        if (dmem_pending) begin
            dmem_resp_valid <= 1;
            dmem_resp_rdata <= mem[dmem_pending_addr[9:2]];
            dmem_pending <= 0;
        end
    end

    initial begin
        imem_resp_valid = 0;
        dmem_resp_valid = 0;
        imem_pending = 0;
        dmem_pending = 0;
        for (j = 0; j < 256; j = j + 1)
            mem[j] = 32'h0000_0000;

        // Self-checking RV32I smoke program (data base at 0x100 = mem[64])
        mem[0]  = 32'h10000093; // addi x1, x0, 0x100
        mem[1]  = 32'h00700113; // addi x2, x0, 7
        mem[2]  = 32'h00510193; // addi x3, x2, 5       (x3 = 12)
        mem[3]  = 32'h40310233; // sub  x4, x2, x3      (x4 = -5 = 0xfffffffb)
        mem[4]  = 32'h40125293; // srai x5, x4, 1       (x5 = -3 = 0xfffffffd)
        mem[5]  = 32'h00222333; // slt  x6, x4, x2      (x6 = 1)
        mem[6]  = 32'h002233b3; // sltu x7, x4, x2      (x7 = 0)
        mem[7]  = 32'h0040a023; // sw   x4, 0(x1)       (mem[64] = 0xfffffffb)
        mem[8]  = 32'h00008403; // lb   x8, 0(x1)       (x8 = 0xfffffffb, D$ hit)
        mem[9]  = 32'h0000c483; // lbu  x9, 0(x1)       (x9 = 0x000000fb)
        mem[10] = 32'h00809323; // sh   x8, 6(x1)       (mem[65][31:16] = 0xfffb)
        mem[11] = 32'h0060d503; // lhu  x10, 6(x1)      (x10 = 0x0000fffb)
        mem[12] = 32'h00828463; // beq  x5, x8, +8      (not taken)
        mem[13] = 32'h00829463; // bne  x5, x8, +8      (taken -> 0x03c)
        mem[14] = 32'h00100073; // ebreak               (fail if reached)
        mem[15] = 32'h123455b7; // lui  x11, 0x12345
        mem[16] = 32'h67858593; // addi x11, x11, 0x678 (x11 = 0x12345678)
        mem[17] = 32'h00b0a423; // sw   x11, 8(x1)      (mem[66] = 0x12345678)
        mem[18] = 32'h00a0a623; // sw   x10, 12(x1)     (mem[67] = 0x0000fffb)
        mem[19] = 32'h0060a823; // sw   x6, 16(x1)      (mem[68] = 0x00000001)
        mem[20] = 32'h0070aa23; // sw   x7, 20(x1)      (mem[69] = 0x00000000)
        mem[21] = 32'h0090ac23; // sw   x9, 24(x1)      (mem[70] = 0x000000fb)
        mem[22] = 32'h00100073; // ebreak               (done at PC=0x00000058)

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            repeat (400) begin
                @(posedge clk);
                if (dut.u_core.mcause == 32'd3) disable wait_loop;
            end
        end

        if (dut.u_core.mcause !== 32'd3)
            $fatal(1, "Expected EBREAK trap (mcause=3), got mcause=%0d", dut.u_core.mcause);
        if (dut.u_core.mepc !== 32'h0000_0058)
            $fatal(1, "Unexpected mepc: got %h expected 00000058", dut.u_core.mepc);
        if (pc_debug !== 32'h0000_0000)
            $fatal(1, "Unexpected trap target PC: got %h expected 00000000", pc_debug);
        if (trap !== 1'b0)
            $fatal(1, "Core should trap to mtvec rather than halting");
        if (mem[64] !== 32'hffff_fffb) $fatal(1, "mem[64] mismatch: %h", mem[64]);
        if (mem[66] !== 32'h1234_5678) $fatal(1, "mem[66] mismatch: %h", mem[66]);
        if (mem[67] !== 32'h0000_fffb) $fatal(1, "mem[67] mismatch: %h", mem[67]);
        if (mem[68] !== 32'h0000_0001) $fatal(1, "mem[68] mismatch: %h", mem[68]);
        if (mem[69] !== 32'h0000_0000) $fatal(1, "mem[69] mismatch: %h", mem[69]);
        if (mem[70] !== 32'h0000_00fb) $fatal(1, "mem[70] mismatch: %h", mem[70]);

        $display("BIRTHDAY-CORE smoke test PASSED. mepc=%h mcause=%0d pc=%h",
                 dut.u_core.mepc, dut.u_core.mcause, pc_debug);
        $finish;
    end
endmodule
