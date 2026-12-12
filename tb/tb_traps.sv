`timescale 1ns/1ps
module tb_traps;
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
    logic        pass_seen;
    logic [31:0] pass_val;
    logic [2:0]  prev_state;
    logic [31:0] seen_mcause [0:1];
    logic [31:0] seen_mepc   [0:1];
    integer      trap_count;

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
        prev_state <= rst_n ? dut.u_core.state : 3'd0;
        if (rst_n && (prev_state == 3'd2) && (dut.u_core.state == 3'd0) && (pc_debug == 32'h0000_0080)) begin
            if (trap_count < 2) begin
                seen_mcause[trap_count] <= dut.u_core.mcause;
                seen_mepc[trap_count]   <= dut.u_core.mepc;
            end
            trap_count <= trap_count + 1;
        end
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
                if (dmem_req_addr == 32'h1000_0000) begin
                    pass_seen <= 1'b1;
                    pass_val  <= dmem_req_wdata;
                end else if (dmem_req_addr[31:10] == 22'b0) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (dmem_req_wstrb[j])
                            mem[dmem_req_addr[9:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                end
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
        pass_seen = 0;
        pass_val = 0;
        prev_state = 3'd0;
        trap_count = 0;
        for (j = 0; j < 256; j = j + 1)
            mem[j] = 32'h0000_0000;

        // Main program
        mem[0]  = 32'h08000093; // addi  x1, x0, 0x080
        mem[1]  = 32'h30509073; // csrrw x0, mtvec, x1
        mem[2]  = 32'hffffffff; // illegal instruction (mcause = 2, mepc = 0x008)
        mem[3]  = 32'h00000073; // ecall               (mcause = 11, mepc = 0x00c)
        mem[4]  = 32'h10000137; // lui   x2, 0x10000
        mem[5]  = 32'h00100193; // addi  x3, x0, 1
        mem[6]  = 32'h00312023; // sw    x3, 0(x2)
        mem[7]  = 32'h0000006f; // jal   x0, 0

        // Trap handler at 0x080 (mem[32])
        mem[32] = 32'h342025f3; // csrrs x11, mcause, x0
        mem[33] = 32'h34102673; // csrrs x12, mepc, x0
        mem[34] = 32'h00460613; // addi  x12, x12, 4
        mem[35] = 32'h34161073; // csrrw x0, mepc, x12
        mem[36] = 32'h30200073; // mret

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            repeat (600) begin
                @(posedge clk);
                if (pass_seen) disable wait_loop;
            end
        end

        if (!pass_seen)
            $fatal(1, "Trap test did not write to 0x10000000 (PC=%h mcause=%0d)",
                   pc_debug, dut.u_core.mcause);
        if (pass_val !== 32'h0000_0001)
            $fatal(1, "Unexpected pass value: %h", pass_val);
        if (trap_count !== 2)
            $fatal(1, "Expected exactly 2 traps, got %0d", trap_count);
        if (seen_mcause[0] !== 32'd2)
            $fatal(1, "Trap 1 mcause mismatch: got %0d expected 2", seen_mcause[0]);
        if (seen_mepc[0] !== 32'h0000_0008)
            $fatal(1, "Trap 1 mepc mismatch: got %h expected 00000008", seen_mepc[0]);
        if (seen_mcause[1] !== 32'd11)
            $fatal(1, "Trap 2 mcause mismatch: got %0d expected 11", seen_mcause[1]);
        if (seen_mepc[1] !== 32'h0000_000c)
            $fatal(1, "Trap 2 mepc mismatch: got %h expected 0000000c", seen_mepc[1]);

        $display("BIRTHDAY-CORE trap test PASSED. traps=%0d val=%h", trap_count, pass_val);
        u_cov.report();
        $finish;
    end
endmodule
