`timescale 1ns/1ps
module tb_rv32i_b;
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

    // 2 KiB backing memory (512 words); data base at 0x200 (mem[128]), alias at 0x600 (mem[384])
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
        $readmemh("tb/prog_rv32i_b.hex", mem);
        mem[384] = 32'h1234_abcd; // 0x600 aliases D-cache line 128 (0x200)

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            repeat (1500) begin
                @(posedge clk);
                if (dut.u_core.mcause == 32'd3) disable wait_loop;
            end
        end

        if (dut.u_core.mcause !== 32'd3)
            $fatal(1, "Expected EBREAK trap (mcause=3), got mcause=%0d", dut.u_core.mcause);
        if (dut.u_core.mepc !== 32'h0000_0110)
            $fatal(1, "Unexpected mepc: got %h expected 00000110", dut.u_core.mepc);
        if (pc_debug !== 32'h0000_0000)
            $fatal(1, "Unexpected trap target PC: got %h expected 00000000", pc_debug);
        if (trap !== 1'b0)
            $fatal(1, "Core should trap to mtvec rather than halting");

        if (mem[128] !== 32'h2aaa_fb55) $fatal(1, "mem[128] mismatch: %h", mem[128]);
        if (mem[129] !== 32'h0000_0000) $fatal(1, "mem[129] (x0) mismatch: %h", mem[129]);
        if (mem[130] !== 32'h0000_0070) $fatal(1, "mem[130] (sll) mismatch: %h", mem[130]);
        if (mem[131] !== 32'h0fff_ffff) $fatal(1, "mem[131] (srl) mismatch: %h", mem[131]);
        if (mem[132] !== 32'hffff_fffd) $fatal(1, "mem[132] (sra) mismatch: %h", mem[132]);
        if (mem[133] !== 32'h0000_0038) $fatal(1, "mem[133] (auipc) mismatch: %h", mem[133]);
        if (mem[134] !== 32'h0000_002a) $fatal(1, "mem[134] (loop+jal) mismatch: %h", mem[134]);
        if (mem[135] !== 32'h0000_007c) $fatal(1, "mem[135] (jalr rd==rs1) mismatch: %h", mem[135]);
        if (mem[136] !== 32'h1234_abcd) $fatal(1, "mem[136] (evict lw) mismatch: %h", mem[136]);
        if (mem[137] !== 32'haaaa_5555) $fatal(1, "mem[137] (refill lw) mismatch: %h", mem[137]);
        if (mem[138] !== 32'hffff_fb55) $fatal(1, "mem[138] (lh signext) mismatch: %h", mem[138]);
        if (mem[139] !== 32'h0000_0001) $fatal(1, "mem[139] (slti) mismatch: %h", mem[139]);
        if (mem[140] !== 32'h0000_0000) $fatal(1, "mem[140] (sltiu) mismatch: %h", mem[140]);
        if (mem[141] !== 32'h0000_0002) $fatal(1, "mem[141] (xori) mismatch: %h", mem[141]);
        if (mem[142] !== 32'h0000_000a) $fatal(1, "mem[142] (ori) mismatch: %h", mem[142]);
        if (mem[143] !== 32'h0000_0002) $fatal(1, "mem[143] (andi) mismatch: %h", mem[143]);
        if (mem[144] !== 32'h0000_0020) $fatal(1, "mem[144] (slli) mismatch: %h", mem[144]);
        if (mem[145] !== 32'h0000_000f) $fatal(1, "mem[145] (srli) mismatch: %h", mem[145]);
        if (mem[146] !== 32'h0000_0000) $fatal(1, "mem[146] (slti neg imm) mismatch: %h", mem[146]);

        $display("BIRTHDAY-CORE tb_rv32i_b PASSED. mepc=%h mcause=%0d pc=%h",
                 dut.u_core.mepc, dut.u_core.mcause, pc_debug);
        u_cov.report();
        $finish;
    end
endmodule
