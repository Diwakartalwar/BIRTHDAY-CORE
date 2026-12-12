`timescale 1ns/1ps
module tb_bus;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic imem_req_valid, imem_req_ready, imem_resp_valid, imem_resp_err;
    logic [31:0] imem_req_addr, imem_resp_rdata;
    logic dmem_req_valid, dmem_req_ready, dmem_req_write, dmem_resp_valid, dmem_resp_err;
    logic [31:0] dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0] dmem_req_wstrb;
    logic [31:0] pc_debug;
    logic trap;

    // 2 KiB backing memory (512 words)
    logic [31:0] mem [0:511];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending, dmem_pending_write;
    logic imem_resp_valid_q, imem_resp_err_q;
    logic [31:0] imem_resp_rdata_q;
    logic dmem_resp_valid_q, dmem_resp_err_q;
    logic [31:0] dmem_resp_rdata_q;
    logic [31:0] hi_tag_word;

    logic same_cycle_mode;
    logic imem_is_err, dmem_is_load_err, dmem_is_store_err;
    logic pass_seen;
    logic [31:0] pass_val;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_err(imem_resp_err), .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_resp_valid(dmem_resp_valid), .dmem_resp_err(dmem_resp_err),
        .dmem_resp_rdata(dmem_resp_rdata),
        .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
        .pc_debug(pc_debug), .trap(trap)
    );

    rv32i_cov u_cov (
        .clk(clk), .rst_n(rst_n),
        .state(dut.u_core.state), .instr(dut.u_core.instr)
    );

    assign imem_req_ready = same_cycle_mode ? 1'b1 : !imem_pending;
    assign dmem_req_ready = same_cycle_mode ? 1'b1 : !dmem_pending;

    assign imem_is_err       = (imem_req_addr == 32'h2000_0100);
    assign dmem_is_load_err  = !dmem_req_write && (dmem_req_addr == 32'h2000_0000);
    assign dmem_is_store_err = dmem_req_write && (dmem_req_addr == 32'h2000_0004);

    assign imem_resp_valid = same_cycle_mode ? (imem_req_valid && imem_req_ready) : imem_resp_valid_q;
    assign imem_resp_err   = same_cycle_mode ? imem_is_err : imem_resp_err_q;
    assign imem_resp_rdata = same_cycle_mode ? (imem_is_err ? 32'h0000_0013 : mem[imem_req_addr[10:2]]) : imem_resp_rdata_q;

    assign dmem_resp_valid = same_cycle_mode ? (dmem_req_valid && dmem_req_ready) : dmem_resp_valid_q;
    assign dmem_resp_err   = same_cycle_mode ? (dmem_is_load_err || dmem_is_store_err) : dmem_resp_err_q;
    assign dmem_resp_rdata = same_cycle_mode ? (dmem_is_load_err ? 32'hDEAD_BEEF : ((dmem_req_addr == 32'hFFFC_0484) ? hi_tag_word : mem[dmem_req_addr[10:2]])) : dmem_resp_rdata_q;

    integer j;

    always_ff @(posedge clk) begin
        imem_resp_valid_q <= 1'b0;
        imem_resp_err_q   <= 1'b0;
        dmem_resp_valid_q <= 1'b0;
        dmem_resp_err_q   <= 1'b0;

        if (same_cycle_mode) begin
            if (dmem_req_valid && dmem_req_ready && dmem_req_write) begin
                if (dmem_req_addr == 32'h1000_0000) begin
                    pass_seen <= 1'b1;
                    pass_val  <= dmem_req_wdata;
                end else if (dmem_req_addr == 32'h1000_0004) begin
                    same_cycle_mode <= dmem_req_wdata[0];
                end else if (dmem_req_addr == 32'hFFFC_0484) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (dmem_req_wstrb[j])
                            hi_tag_word[j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                end else if (dmem_req_addr[31:11] == 21'b0) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (dmem_req_wstrb[j])
                            mem[dmem_req_addr[10:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                end
            end
        end else begin
            if (imem_req_valid && imem_req_ready) begin
                imem_pending      <= 1'b1;
                imem_pending_addr <= imem_req_addr;
            end
            if (imem_pending) begin
                imem_resp_valid_q <= 1'b1;
                imem_resp_err_q   <= (imem_pending_addr == 32'h2000_0100);
                imem_resp_rdata_q <= (imem_pending_addr == 32'h2000_0100) ? 32'h0000_0013 : mem[imem_pending_addr[10:2]];
                imem_pending      <= 1'b0;
            end
            if (dmem_req_valid && dmem_req_ready) begin
                dmem_pending       <= 1'b1;
                dmem_pending_write <= dmem_req_write;
                dmem_pending_addr  <= dmem_req_addr;
                if (dmem_req_write) begin
                    if (dmem_req_addr == 32'h1000_0000) begin
                        pass_seen <= 1'b1;
                        pass_val  <= dmem_req_wdata;
                    end else if (dmem_req_addr == 32'h1000_0004) begin
                        same_cycle_mode <= dmem_req_wdata[0];
                    end else if (dmem_req_addr == 32'hFFFC_0484) begin
                        for (j = 0; j < 4; j = j + 1)
                            if (dmem_req_wstrb[j])
                                hi_tag_word[j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                    end else if (dmem_req_addr[31:11] == 21'b0) begin
                        for (j = 0; j < 4; j = j + 1)
                            if (dmem_req_wstrb[j])
                                mem[dmem_req_addr[10:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                    end
                end
            end
            if (dmem_pending) begin
                dmem_resp_valid_q <= 1'b1;
                dmem_resp_err_q   <= (!dmem_pending_write && dmem_pending_addr == 32'h2000_0000) ||
                                     (dmem_pending_write && dmem_pending_addr == 32'h2000_0004);
                dmem_resp_rdata_q <= (dmem_pending_addr == 32'h2000_0000) ? 32'hDEAD_BEEF :
                                     ((dmem_pending_addr == 32'hFFFC_0484) ? hi_tag_word : mem[dmem_pending_addr[10:2]]);
                dmem_pending      <= 1'b0;
            end
        end
    end

    initial begin
        #200000;
        $display("TIMEOUT");
        $fatal(1, "tb_bus TIMEOUT after 200000 ns");
    end

    initial begin
        imem_pending = 0;
        dmem_pending = 0;
        dmem_pending_write = 0;
        imem_resp_valid_q = 0;
        imem_resp_err_q = 0;
        imem_resp_rdata_q = 0;
        dmem_resp_valid_q = 0;
        dmem_resp_err_q = 0;
        dmem_resp_rdata_q = 0;
        same_cycle_mode = 1'b1;
        pass_seen = 0;
        pass_val = 0;
        hi_tag_word = 0;
        for (j = 0; j < 512; j = j + 1)
            mem[j] = 32'h0000_0000;
        $readmemh("tb/prog_bus.hex", mem);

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
            $fatal(1, "Unexpected pass/fail value at 0x10000000: %h (mcause=%h mepc=%h mtval=%h)",
                   pass_val, dut.u_core.mcause, dut.u_core.mepc, dut.u_core.mtval);
        if (trap !== 1'b0)
            $fatal(1, "Unexpected HALT trap");
        if (same_cycle_mode !== 1'b0)
            $fatal(1, "Expected switch out of same_cycle_mode");
        if (mem[256] !== 32'd5)
            $fatal(1, "Expected 5 traps, got %0d", mem[256]);

        // Trap 0 (0x420 = mem[264]): load fault #1
        if (mem[264] !== 32'd5)          $fatal(1, "Trap 0 mcause mismatch: %0d", mem[264]);
        if (mem[265] !== 32'h0000_0078)  $fatal(1, "Trap 0 mepc mismatch: %h", mem[265]);
        if (mem[266] !== 32'h2000_0000)  $fatal(1, "Trap 0 mtval mismatch: %h", mem[266]);

        // Trap 1 (0x42C = mem[267]): load fault #2
        if (mem[267] !== 32'd5)          $fatal(1, "Trap 1 mcause mismatch: %0d", mem[267]);
        if (mem[268] !== 32'h0000_0088)  $fatal(1, "Trap 1 mepc mismatch: %h", mem[268]);
        if (mem[269] !== 32'h2000_0000)  $fatal(1, "Trap 1 mtval mismatch: %h", mem[269]);

        // Trap 2 (0x438 = mem[270]): store fault
        if (mem[270] !== 32'd7)          $fatal(1, "Trap 2 mcause mismatch: %0d", mem[270]);
        if (mem[271] !== 32'h0000_009c)  $fatal(1, "Trap 2 mepc mismatch: %h", mem[271]);
        if (mem[272] !== 32'h2000_0004)  $fatal(1, "Trap 2 mtval mismatch: %h", mem[272]);

        // Trap 3 (0x444 = mem[273]): fetch fault #1
        if (mem[273] !== 32'd1)          $fatal(1, "Trap 3 mcause mismatch: %0d", mem[273]);
        if (mem[274] !== 32'h2000_0100)  $fatal(1, "Trap 3 mepc mismatch: %h", mem[274]);
        if (mem[275] !== 32'h2000_0100)  $fatal(1, "Trap 3 mtval mismatch: %h", mem[275]);

        // Trap 4 (0x450 = mem[276]): fetch fault #2
        if (mem[276] !== 32'd1)          $fatal(1, "Trap 4 mcause mismatch: %0d", mem[276]);
        if (mem[277] !== 32'h2000_0100)  $fatal(1, "Trap 4 mepc mismatch: %h", mem[277]);
        if (mem[278] !== 32'h2000_0100)  $fatal(1, "Trap 4 mtval mismatch: %h", mem[278]);

        $display("BIRTHDAY-CORE bus robustness test PASSED. traps=%0d val=%h", mem[256], pass_val);
        u_cov.report();
        $finish;
    end
endmodule
