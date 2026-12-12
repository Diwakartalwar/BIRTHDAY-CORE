`timescale 1ns/1ps
module tb_rv32i_a;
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
        $readmemh("tb/prog_rv32i_a.hex", mem);

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            repeat (500) begin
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

        $display("BIRTHDAY-CORE tb_rv32i_a PASSED. mepc=%h mcause=%0d pc=%h",
                 dut.u_core.mepc, dut.u_core.mcause, pc_debug);
        u_cov.report();
        $finish;
    end
endmodule
