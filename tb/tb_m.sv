`timescale 1ns/1ps
module tb_m;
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
    integer      md_wait_cnt;
    logic        mid_div_irq_injected;
    logic        mid_div_irq_checked;
    logic [31:0] mid_div_expected_mepc;
    logic [2:0]  prev_state;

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
        prev_state <= rst_n ? dut.u_core.state : 3'd0;

        if (!rst_n) begin
            md_wait_cnt <= 0;
            mid_div_irq_injected <= 1'b0;
            mid_div_irq_checked <= 1'b0;
            mid_div_expected_mepc <= 32'd0;
        end else begin
            // Inject irq_ext 10 cycles into the MULDIV_WAIT when MIE is enabled
            if ((dut.u_core.state == 3'd6) && dut.u_core.mstatus[3]) begin
                md_wait_cnt <= md_wait_cnt + 1;
                if (md_wait_cnt == 10 && !mid_div_irq_injected) begin
                    tb_irq_ext <= 1'b1;
                    mid_div_irq_injected <= 1'b1;
                    mid_div_expected_mepc <= dut.u_core.pc + 32'd4;
                end
            end else begin
                md_wait_cnt <= 0;
            end

            // Mark when MULDIV_WAIT transitions to FETCH_REQ after mid-divide IRQ injection
            if (mid_div_irq_injected && !mid_div_irq_checked &&
                (prev_state == 3'd6) && (dut.u_core.state == 3'd0)) begin
                mid_div_irq_checked <= 1'b1;
            end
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
            if (mid_div_irq_injected && !mid_div_irq_checked &&
                (prev_state == 3'd6) && (dut.u_core.state == 3'd0)) begin
                if (dut.u_core.pc == 32'h0000_0300)
                    $fatal(1, "Interrupt taken mid-divide before MULDIV_WAIT completed");
                if (dut.u_core.mstatus[3] !== 1'b1)
                    $fatal(1, "MIE cleared prematurely during MULDIV_WAIT");
            end
            // Right when handler starts (pc == mtvec = 0x300) after mid-div IRQ
            if (mid_div_irq_checked && (dut.u_core.pc == 32'h0000_0300) && (dut.u_core.state == 3'd0)) begin
                if (dut.u_core.mepc !== mid_div_expected_mepc)
                    $fatal(1, "Mid-divide interrupt mepc mismatch: got %h expected %h",
                           dut.u_core.mepc, mid_div_expected_mepc);
            end
        end
    end

    initial begin
        #500000;
        $display("TIMEOUT");
        $fatal(1, "tb_m TIMEOUT after 500000 ns");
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
        prev_state = 3'd0;
        md_wait_cnt = 0;
        mid_div_irq_injected = 0;
        mid_div_irq_checked = 0;
        mid_div_expected_mepc = 0;
        for (j = 0; j < 512; j = j + 1)
            mem[j] = 32'h0000_0000;
        $readmemh("tb/prog_m.hex", mem);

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
        if (!mid_div_irq_injected || !mid_div_irq_checked)
            $fatal(1, "Mid-divide interrupt test did not execute");
        if (trap !== 1'b0)
            $fatal(1, "Unexpected HALT trap");

        if (mem[256] !== 32'd1)         $fatal(1, "irq_count mismatch: %0d", mem[256]);
        if (mem[257] !== 32'hffff_ffeb) $fatal(1, "mul mismatch: %h", mem[257]);
        if (mem[258] !== 32'h4000_0000) $fatal(1, "mulh mismatch: %h", mem[258]);
        if (mem[259] !== 32'hffff_fffe) $fatal(1, "mulhu mismatch: %h", mem[259]);
        if (mem[260] !== 32'hffff_ffff) $fatal(1, "mulhsu mismatch: %h", mem[260]);
        if (mem[261] !== 32'hffff_fffd) $fatal(1, "-7/2 div mismatch: %h", mem[261]);
        if (mem[262] !== 32'hffff_ffff) $fatal(1, "-7/2 rem mismatch: %h", mem[262]);
        if (mem[263] !== 32'hffff_fffd) $fatal(1, "7/-2 div mismatch: %h", mem[263]);
        if (mem[264] !== 32'h0000_0001) $fatal(1, "7/-2 rem mismatch: %h", mem[264]);
        if (mem[265] !== 32'h7fff_ffff) $fatal(1, "divu mismatch: %h", mem[265]);
        if (mem[266] !== 32'h0000_0001) $fatal(1, "remu mismatch: %h", mem[266]);
        if (mem[267] !== 32'h8000_0000) $fatal(1, "INT_MIN/-1 div mismatch: %h", mem[267]);
        if (mem[268] !== 32'h0000_0000) $fatal(1, "INT_MIN/-1 rem mismatch: %h", mem[268]);
        if (mem[269] !== 32'h5555_5550) $fatal(1, "mid-div result mismatch: %h", mem[269]);

        $display("BIRTHDAY-CORE M-extension test PASSED. val=%h", pass_val);
        u_cov.report();
        $finish;
    end
endmodule
