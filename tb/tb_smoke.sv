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

    // 2 KiB backing memory (512 words) to test D-cache tag aliasing/eviction
    logic [31:0] mem [0:511];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_err(1'b0), .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_resp_valid(dmem_resp_valid), .dmem_resp_err(1'b0), .dmem_resp_rdata(dmem_resp_rdata),
        .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
        .pc_debug(pc_debug), .trap(trap)
    );

    rv32i_cov u_cov (
        .clk(clk), .rst_n(rst_n),
        .state(dut.u_core.state), .instr(dut.u_core.instr)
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
            imem_resp_rdata <= mem[imem_pending_addr[10:2]];
            imem_pending <= 0;
        end
        if (dmem_req_valid && dmem_req_ready) begin
            dmem_pending <= 1;
            dmem_pending_addr <= dmem_req_addr;
            if (dmem_req_write) begin
                for (j = 0; j < 4; j = j + 1)
                    if (dmem_req_wstrb[j])
                        mem[dmem_req_addr[10:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
            end
        end
        if (dmem_pending) begin
            dmem_resp_valid <= 1;
            dmem_resp_rdata <= mem[dmem_pending_addr[10:2]];
            dmem_pending <= 0;
        end
    end

    initial begin
        imem_resp_valid = 0;
        dmem_resp_valid = 0;
        imem_pending = 0;
        dmem_pending = 0;
        for (j = 0; j < 512; j = j + 1)
            mem[j] = 32'h0000_0000;

        // Seed aliased backing-memory word at 0x500 (mem[320])
        mem[320] = 32'h1234_abcd;

        // Hardened RV32I + cache stress smoke program (data base x1 = 0x100 = mem[64])
        mem[0]  = 32'h10000093; // addi  x1, x0, 0x100
        mem[1]  = 32'h07b00013; // addi  x0, x0, 123    (x0 must stay 0)
        mem[2]  = 32'h00700113; // addi  x2, x0, 7
        mem[3]  = 32'h00510193; // addi  x3, x2, 5      (x3 = 12)
        mem[4]  = 32'h40310233; // sub   x4, x2, x3     (x4 = -5 = 0xfffffffb)
        mem[5]  = 32'h40125293; // srai  x5, x4, 1      (x5 = -3 = 0xfffffffd)
        mem[6]  = 32'h00222333; // slt   x6, x4, x2     (x6 = 1)
        mem[7]  = 32'h002233b3; // sltu  x7, x4, x2     (x7 = 0)
        mem[8]  = 32'h00314433; // xor   x8, x2, x3     (x8 = 11)
        mem[9]  = 32'h003164b3; // or    x9, x2, x3     (x9 = 15)
        mem[10] = 32'h00317533; // and   x10, x2, x3    (x10 = 4)
        mem[11] = 32'h00a115b3; // sll   x11, x2, x10   (x11 = 0x00000070)
        mem[12] = 32'h00a25633; // srl   x12, x4, x10   (x12 = 0x0fffffff)
        mem[13] = 32'h406256b3; // sra   x13, x4, x6    (x13 = 0xfffffffd)
        mem[14] = 32'h00000717; // auipc x14, 0         (x14 = 0x00000038)

        // 4-iteration loop (I-cache hits + ADD + BLT + BGE)
        mem[15] = 32'h00000793; // addi  x15, x0, 0
        mem[16] = 32'h00100813; // addi  x16, x0, 1
        mem[17] = 32'h00500893; // addi  x17, x0, 5
        mem[18] = 32'h010787b3; // add   x15, x15, x16
        mem[19] = 32'h00180813; // addi  x16, x16, 1
        mem[20] = 32'hff184ce3; // blt   x16, x17, -8   (x15 = 1+2+3+4 = 10)
        mem[21] = 32'h01185463; // bge   x16, x17, +8   (taken -> 0x05c)
        mem[22] = 32'h00100073; // ebreak               (fail if reached)

        // Unsigned branches
        mem[23] = 32'hfe226ee3; // bltu  x4, x2, -4     (not taken)
        mem[24] = 32'h00227463; // bgeu  x4, x2, +8     (taken -> 0x068)
        mem[25] = 32'h00100073; // ebreak               (fail if reached)

        // JAL + JALR (including rd == rs1)
        mem[26] = 32'h0100096f; // jal   x18, +16       (-> 0x078, x18 = 0x06c)
        mem[27] = 32'h08400993; // addi  x19, x0, 0x084
        mem[28] = 32'h000989e7; // jalr  x19, 0(x19)    (-> 0x084, x19 = 0x074)
        mem[29] = 32'h00100073; // ebreak               (fail if reached)
        mem[30] = 32'h02078793; // addi  x15, x15, 32   (x15 = 42 = 0x2a)
        mem[31] = 32'h00090067; // jalr  x0, 0(x18)     (return -> 0x06c)
        mem[32] = 32'h00100073; // ebreak               (fail if reached)

        // D-cache eviction, refill, SB, LH
        mem[33] = 32'haaaa5a37; // lui   x20, 0xaaaa5
        mem[34] = 32'h555a0a13; // addi  x20, x20, 0x555 (x20 = 0xaaaa5555)
        mem[35] = 32'h0140a023; // sw    x20, 0(x1)      (mem[64] = 0xaaaa5555)
        mem[36] = 32'h4000aa83; // lw    x21, 0x400(x1)  (0x500 evicts line 64)
        mem[37] = 32'h0000ab03; // lw    x22, 0(x1)      (refills 0xaaaa5555)
        mem[38] = 32'h00f081a3; // sb    x15, 3(x1)      (mem[64] = 0x2aaa5555)
        mem[39] = 32'h004080a3; // sb    x4, 1(x1)       (mem[64] = 0x2aaafb55)
        mem[40] = 32'h00009b83; // lh    x23, 0(x1)      (x23 = 0xfffffb55)

        // Store results and halt via EBREAK trap
        mem[41] = 32'h0000a223; // sw    x0,  4(x1)      (mem[65] = 0)
        mem[42] = 32'h00b0a423; // sw    x11, 8(x1)      (mem[66] = 0x00000070)
        mem[43] = 32'h00c0a623; // sw    x12, 12(x1)     (mem[67] = 0x0fffffff)
        mem[44] = 32'h00d0a823; // sw    x13, 16(x1)     (mem[68] = 0xfffffffd)
        mem[45] = 32'h00e0aa23; // sw    x14, 20(x1)     (mem[69] = 0x00000038)
        mem[46] = 32'h00f0ac23; // sw    x15, 24(x1)     (mem[70] = 0x0000002a)
        mem[47] = 32'h0130ae23; // sw    x19, 28(x1)     (mem[71] = 0x00000074)
        mem[48] = 32'h0350a023; // sw    x21, 32(x1)     (mem[72] = 0x1234abcd)
        mem[49] = 32'h0360a223; // sw    x22, 36(x1)     (mem[73] = 0xaaaa5555)
        mem[50] = 32'h0370a423; // sw    x23, 40(x1)     (mem[74] = 0xfffffb55)
        mem[51] = 32'h00100073; // ebreak                (mepc = 0x000000cc, mcause = 3)

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            repeat (1200) begin
                @(posedge clk);
                if (dut.u_core.mcause == 32'd3) disable wait_loop;
            end
        end

        if (dut.u_core.mcause !== 32'd3)
            $fatal(1, "Expected EBREAK trap (mcause=3), got mcause=%0d", dut.u_core.mcause);
        if (dut.u_core.mepc !== 32'h0000_00cc)
            $fatal(1, "Unexpected mepc: got %h expected 000000cc", dut.u_core.mepc);
        if (pc_debug !== 32'h0000_0000)
            $fatal(1, "Unexpected trap target PC: got %h expected 00000000", pc_debug);
        if (trap !== 1'b0)
            $fatal(1, "Core should trap to mtvec rather than halting");

        if (mem[64] !== 32'h2aaa_fb55) $fatal(1, "mem[64] mismatch: %h", mem[64]);
        if (mem[65] !== 32'h0000_0000) $fatal(1, "mem[65] (x0) mismatch: %h", mem[65]);
        if (mem[66] !== 32'h0000_0070) $fatal(1, "mem[66] (sll) mismatch: %h", mem[66]);
        if (mem[67] !== 32'h0fff_ffff) $fatal(1, "mem[67] (srl) mismatch: %h", mem[67]);
        if (mem[68] !== 32'hffff_fffd) $fatal(1, "mem[68] (sra) mismatch: %h", mem[68]);
        if (mem[69] !== 32'h0000_0038) $fatal(1, "mem[69] (auipc) mismatch: %h", mem[69]);
        if (mem[70] !== 32'h0000_002a) $fatal(1, "mem[70] (loop+jal) mismatch: %h", mem[70]);
        if (mem[71] !== 32'h0000_0074) $fatal(1, "mem[71] (jalr rd==rs1) mismatch: %h", mem[71]);
        if (mem[72] !== 32'h1234_abcd) $fatal(1, "mem[72] (evict lw) mismatch: %h", mem[72]);
        if (mem[73] !== 32'haaaa_5555) $fatal(1, "mem[73] (refill lw) mismatch: %h", mem[73]);
        if (mem[74] !== 32'hffff_fb55) $fatal(1, "mem[74] (lh signext) mismatch: %h", mem[74]);

        $display("BIRTHDAY-CORE smoke test PASSED. mepc=%h mcause=%0d pc=%h",
                 dut.u_core.mepc, dut.u_core.mcause, pc_debug);
        u_cov.report();
        $finish;
    end
endmodule
