`timescale 1ns/1ps
module tb_irq;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic imem_req_valid, imem_req_ready, imem_resp_valid;
    logic [31:0] imem_req_addr, imem_resp_rdata;
    logic dmem_req_valid, dmem_req_ready, dmem_req_write, dmem_resp_valid;
    logic [31:0] dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0] dmem_req_wstrb;
    logic tb_irq_timer, tb_irq_soft, tb_irq_ext;
    logic [31:0] pc_debug;
    logic trap;

    // 2 KiB backing memory (512 words)
    logic [31:0] mem [0:511];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;
    logic        pass_seen;
    logic [31:0] pass_val;
    logic        irq_entered;
    logic [31:0] irq_expected_mepc;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_err(1'b0), .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_resp_valid(dmem_resp_valid), .dmem_resp_err(1'b0), .dmem_resp_rdata(dmem_resp_rdata),
        .irq_timer(tb_irq_timer), .irq_soft(tb_irq_soft), .irq_ext(tb_irq_ext),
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
        irq_entered <= 1'b0;
        if (rst_n && (dut.u_core.state == 3'd0) && dut.u_core.irq_take) begin
            irq_entered <= 1'b1;
            irq_expected_mepc <= dut.u_core.pc;
        end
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
                if (dmem_req_addr == 32'h1000_0000) begin
                    pass_seen <= 1'b1;
                    pass_val  <= dmem_req_wdata;
                end else if (dmem_req_addr == 32'h1000_0004) begin
                    {tb_irq_ext, tb_irq_soft, tb_irq_timer} <= dmem_req_wdata[2:0];
                end else if (dmem_req_addr == 32'h1000_0008) begin
                    {tb_irq_ext, tb_irq_soft, tb_irq_timer} <=
                        {tb_irq_ext, tb_irq_soft, tb_irq_timer} & ~dmem_req_wdata[2:0];
                end else if (dmem_req_addr[31:11] == 21'b0) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (dmem_req_wstrb[j])
                            mem[dmem_req_addr[10:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                end
            end
        end
        if (dmem_pending) begin
            dmem_resp_valid <= 1;
            dmem_resp_rdata <= mem[dmem_pending_addr[10:2]];
            dmem_pending <= 0;
        end
    end

    always @(negedge clk) begin
        if (rst_n) begin
            if (dut.mtime === dut.mtimecmp && dut.u_core.mip[7] !== 1'b1)
                $fatal(1, "Timer IRQ must assert when mtime == mtimecmp");
            if (dmem_req_valid && (dmem_req_addr[31:16] == 16'h0200))
                $fatal(1, "Device address %h hit external dmem (did not bypass D-cache)", dmem_req_addr);
            if ((dut.u_core.state == 3'd0) && dut.u_core.irq_take && dut.u_core.i_req_valid)
                $fatal(1, "i_req_valid must be 0 when taking interrupt in FETCH_REQ");
            if (irq_entered) begin
                if (dut.u_core.mepc !== irq_expected_mepc)
                    $fatal(1, "Interrupt mepc mismatch: got %h expected %h",
                           dut.u_core.mepc, irq_expected_mepc);
                if (dut.u_core.mtval !== 32'd0)
                    $fatal(1, "Interrupt mtval must be 0, got %h", dut.u_core.mtval);
                if (dut.u_core.mstatus[3] !== 1'b0)
                    $fatal(1, "mstatus.MIE must be cleared on interrupt entry");
            end
        end
    end

    // Watchdog after 500000 ns
    initial begin
        #500000;
        $display("TIMEOUT");
        $fatal(1, "tb_irq TIMEOUT after 500000 ns");
    end

    initial begin
        imem_resp_valid = 0;
        dmem_resp_valid = 0;
        imem_pending = 0;
        dmem_pending = 0;
        tb_irq_timer = 0;
        tb_irq_soft = 0;
        tb_irq_ext = 0;
        pass_seen = 0;
        pass_val = 0;
        irq_entered = 0;
        irq_expected_mepc = 0;
        for (j = 0; j < 512; j = j + 1)
            mem[j] = 32'h0000_0000;
        $readmemh("tb/prog_irq.hex", mem);

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            forever begin
                @(posedge clk);
                if (pass_seen) disable wait_loop;
            end
        end

        if (pass_val !== 32'h0000_0001)
            $fatal(1, "Unexpected pass/fail value at 0x10000000: %h (mcause=%h mepc=%h)",
                   pass_val, dut.u_core.mcause, dut.u_core.mepc);
        if (trap !== 1'b0)
            $fatal(1, "Unexpected HALT trap");
        if (mem[256] !== 32'd3)
            $fatal(1, "Expected timer_count=3, got %0d", mem[256]);
        if (mem[257] !== 32'd2)
            $fatal(1, "Expected soft_count=2, got %0d", mem[257]);
        if (mem[258] !== 32'd2)
            $fatal(1, "Expected ext_count=2, got %0d", mem[258]);
        if (mem[260] !== 32'd8)
            $fatal(1, "Expected 8 total logged interrupts, got %0d", mem[260]);
        if (mem[264] !== 32'h8000_000B)
            $fatal(1, "Priority 1 mismatch: got %h expected 8000000b", mem[264]);
        if (mem[265] !== 32'h8000_0003)
            $fatal(1, "Priority 2 mismatch: got %h expected 80000003", mem[265]);
        if (mem[266] !== 32'h8000_0007)
            $fatal(1, "Priority 3 mismatch: got %h expected 80000007", mem[266]);
        if (mem[267] !== 32'h8000_0003)
            $fatal(1, "Standalone soft mcause mismatch: got %h expected 80000003", mem[267]);
        if (mem[268] !== 32'h8000_000B)
            $fatal(1, "Standalone ext mcause mismatch: got %h expected 8000000b", mem[268]);
        if (mem[269] !== 32'h8000_0007)
            $fatal(1, "Timer loop 1 mcause mismatch: got %h", mem[269]);
        if (mem[270] !== 32'h8000_0007)
            $fatal(1, "Timer loop 2 mcause mismatch: got %h", mem[270]);
        if (mem[271] !== 32'h8000_0007)
            $fatal(1, "Timer loop 3 mcause mismatch: got %h", mem[271]);

        $display("BIRTHDAY-CORE irq test PASSED. timer=%0d soft=%0d ext=%0d val=%h",
                 mem[256], mem[257], mem[258], pass_val);
        u_cov.report();
        $finish;
    end
endmodule
