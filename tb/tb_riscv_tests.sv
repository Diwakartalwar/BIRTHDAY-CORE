`timescale 1ns/1ps
module tb_riscv_tests;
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

    // 64 KiB backing RAM (16384 words: 0x0000_0000 .. 0x0000_FFFF)
    logic [31:0] mem [0:16383];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;

    string hex_path;
    logic [31:0] tohost_addr;
    integer max_cycles;
    integer cycles;
    integer j;
    logic done_flag;
    logic [1:0] done_kind; // 1=tohost, 2=trap, 3=timeout
    logic [31:0] done_tohost_val;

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

    assign imem_req_ready = !imem_pending;
    assign dmem_req_ready = !dmem_pending;

    always_ff @(posedge clk) begin
        imem_resp_valid <= 1'b0;
        dmem_resp_valid <= 1'b0;

        if (!rst_n) begin
            cycles <= 0;
            done_flag <= 1'b0;
            done_kind <= 2'd0;
            done_tohost_val <= 32'd0;
        end else if (!done_flag) begin
            cycles <= cycles + 1;

            if (imem_req_valid && imem_req_ready) begin
                imem_pending <= 1'b1;
                imem_pending_addr <= imem_req_addr;
            end
            if (imem_pending) begin
                imem_resp_valid <= 1'b1;
                imem_resp_rdata <= (imem_pending_addr[31:16] == 16'b0) ? mem[imem_pending_addr[15:2]] : 32'd0;
                imem_pending <= 1'b0;
            end

            if (dmem_req_valid && dmem_req_ready) begin
                dmem_pending <= 1'b1;
                dmem_pending_addr <= dmem_req_addr;
                if (dmem_req_write) begin
                    if (dmem_req_addr[31:16] == 16'b0) begin
                        for (j = 0; j < 4; j = j + 1)
                            if (dmem_req_wstrb[j])
                                mem[dmem_req_addr[15:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                    end
                    if ((dmem_req_addr == tohost_addr) && (dmem_req_wdata != 32'd0)) begin
                        done_flag <= 1'b1;
                        done_kind <= 2'd1;
                        done_tohost_val <= dmem_req_wdata;
                    end
                end
            end
            if (dmem_pending) begin
                dmem_resp_valid <= 1'b1;
                dmem_resp_rdata <= (dmem_pending_addr[31:16] == 16'b0) ? mem[dmem_pending_addr[15:2]] : 32'd0;
                dmem_pending <= 1'b0;
            end

            if (trap) begin
                done_flag <= 1'b1;
                done_kind <= 2'd2;
            end

            if (cycles >= max_cycles) begin
                done_flag <= 1'b1;
                done_kind <= 2'd3;
            end
        end
    end

    always @(negedge clk) begin
        if (rst_n && done_flag) begin
            if (done_kind == 2'd1) begin
                if (done_tohost_val == 32'd1) begin
                    $display("PASS %s tohost=0x%08h cycles=%0d", hex_path, done_tohost_val, cycles);
                end else begin
                    $display("FAIL %s tohost=0x%08h testnum=%0d mcause=0x%08h mepc=0x%08h mtval=0x%08h pc=0x%08h cycles=%0d",
                             hex_path, done_tohost_val, (done_tohost_val >> 1),
                             dut.u_core.mcause, dut.u_core.mepc, dut.u_core.mtval, pc_debug, cycles);
                end
            end else if (done_kind == 2'd2) begin
                $display("HALT %s pc=0x%08h mcause=0x%08h cycles=%0d", hex_path, pc_debug, dut.u_core.mcause, cycles);
            end else if (done_kind == 2'd3) begin
                $display("TIMEOUT %s cycles=%0d pc=0x%08h mcause=0x%08h mepc=0x%08h mtval=0x%08h gp=0x%08h",
                         hex_path, cycles, pc_debug, dut.u_core.mcause, dut.u_core.mepc, dut.u_core.mtval, dut.u_core.regs[3]);
            end
            $finish;
        end
    end

    initial begin
        if (!$value$plusargs("HEX=%s", hex_path))
            $fatal(1, "Missing +HEX=<path>");
        if (!$value$plusargs("TOHOST=%h", tohost_addr))
            $fatal(1, "Missing +TOHOST=<hex_addr>");
        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles))
            max_cycles = 200000;

        imem_resp_valid = 1'b0;
        dmem_resp_valid = 1'b0;
        imem_pending = 1'b0;
        dmem_pending = 1'b0;
        imem_pending_addr = 32'd0;
        dmem_pending_addr = 32'd0;
        for (j = 0; j < 16384; j = j + 1)
            mem[j] = 32'h0000_0000;
        $readmemh(hex_path, mem);

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
