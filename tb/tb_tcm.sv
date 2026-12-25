`timescale 1ns/1ps
// Verifies 1 KiB private TCM on CPU core (0x0010_0000..0x0010_03FF) with zero
// external RAM traffic, plus 1 KiB local TCM inside birthday_npu
// (0x0400_1000..0x0400_13FF) running an INT8 DOT entirely from TCM with zero
// external memory requests.
module tb_tcm;
    logic clk, rst_n;
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // --- Part 1: CPU per-core 1 KiB TCM (birthday_soc) ---
    logic        imem_req_valid, imem_req_ready, dmem_req_valid, dmem_req_ready, dmem_req_write;
    logic [31:0] imem_req_addr, imem_resp_rdata, dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0]  dmem_req_wstrb;
    logic        imem_resp_valid, dmem_resp_valid;
    logic [31:0] pc_debug;
    logic        trap;
    logic [31:0] mem [0:255];
    integer      dmem_tcm_leaks;

    birthday_soc #(.HART_ID(32'd0)) u_soc (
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

    assign imem_req_ready = 1'b1;
    assign dmem_req_ready = 1'b1;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            imem_resp_valid <= 1'b0; imem_resp_rdata <= 32'd0;
            dmem_resp_valid <= 1'b0; dmem_resp_rdata <= 32'd0;
            dmem_tcm_leaks  <= 0;
        end else begin
            imem_resp_valid <= imem_req_valid;
            if (imem_req_valid) imem_resp_rdata <= mem[imem_req_addr[9:2]];
            dmem_resp_valid <= dmem_req_valid;
            if (dmem_req_valid) begin
                if (dmem_req_addr[31:10] == 22'h000400) dmem_tcm_leaks <= dmem_tcm_leaks + 1;
                if (dmem_req_write) mem[dmem_req_addr[9:2]] <= dmem_req_wdata;
                dmem_resp_rdata <= mem[dmem_req_addr[9:2]];
            end
        end
    end

    // --- Part 2: NPU local 1 KiB TCM (birthday_npu) ---
    logic        npu_cmd_valid, npu_cmd_write, npu_tcm_valid, npu_tcm_write;
    logic [7:0]  npu_cmd_offset;
    logic [9:0]  npu_tcm_addr;
    logic [31:0] npu_cmd_wdata, npu_cmd_rdata, npu_tcm_wdata, npu_tcm_rdata;
    logic [3:0]  npu_tcm_wstrb;
    logic        npu_mem_valid, npu_mem_write, npu_busy, npu_done, npu_irq;
    logic [31:0] npu_mem_addr, npu_mem_wdata;
    logic [3:0]  npu_mem_wstrb;
    integer      npu_ext_reqs;

    birthday_npu #(.CACHE_LINES(256), .TCM_WORDS(256)) u_npu (
        .clk(clk), .rst_n(rst_n),
        .cmd_valid(npu_cmd_valid), .cmd_write(npu_cmd_write),
        .cmd_offset(npu_cmd_offset), .cmd_wdata(npu_cmd_wdata), .cmd_rdata(npu_cmd_rdata),
        .tcm_valid(npu_tcm_valid), .tcm_write(npu_tcm_write),
        .tcm_addr(npu_tcm_addr), .tcm_wdata(npu_tcm_wdata),
        .tcm_wstrb(npu_tcm_wstrb), .tcm_rdata(npu_tcm_rdata),
        .mem_req_valid(npu_mem_valid), .mem_req_ready(1'b1),
        .mem_req_write(npu_mem_write), .mem_req_addr(npu_mem_addr),
        .mem_req_wdata(npu_mem_wdata), .mem_req_wstrb(npu_mem_wstrb),
        .mem_resp_valid(1'b0), .mem_resp_err(1'b0), .mem_resp_rdata(32'd0),
        .snoop_inv_valid(1'b0), .snoop_inv_addr(32'd0),
        .busy(npu_busy), .done(npu_done), .irq_done(npu_irq)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) npu_ext_reqs <= 0;
        else if (npu_mem_valid) npu_ext_reqs <= npu_ext_reqs + 1;
    end

    task automatic npu_wr(input [7:0] off, input [31:0] val);
        begin
            @(negedge clk);
            npu_cmd_valid = 1'b1; npu_cmd_write = 1'b1; npu_cmd_offset = off; npu_cmd_wdata = val;
            @(posedge clk);
            @(negedge clk);
            npu_cmd_valid = 1'b0;
        end
    endtask

    task automatic npu_tcm_wr(input [9:0] addr, input [31:0] val);
        begin
            @(negedge clk);
            npu_tcm_valid = 1'b1; npu_tcm_write = 1'b1; npu_tcm_addr = addr;
            npu_tcm_wdata = val; npu_tcm_wstrb = 4'b1111;
            @(posedge clk);
            @(negedge clk);
            npu_tcm_valid = 1'b0;
        end
    endtask

    integer i, cyc;
    initial begin
        for (i = 0; i < 256; i = i + 1) mem[i] = 32'h0000_0013;
        // CPU program: write 0xDEAD_BEEF to 0x0010_0000, read back into x10, store 0x0010_03FC = x10, read back into x11
        mem[0] = 32'h0010_02B7; // lui  x5, 0x00100      -> x5 = 0x0010_0000
        mem[1] = 32'hDEAD_C337; // lui  x6, 0xDEADC
        mem[2] = 32'hEEF3_0313; // addi x6, x6, -273     -> x6 = 0xDEAD_BEEF
        mem[3] = 32'h0062_A023; // sw   x6, 0(x5)        -> TCM[0] = 0xDEAD_BEEF
        mem[4] = 32'h0002_A503; // lw   x10, 0(x5)
        mem[5] = 32'h3EA2_AE23; // sw   x10, 0x3FC(x5)   -> TCM[255] = 0xDEAD_BEEF
        mem[6] = 32'h3FC2_A583; // lw   x11, 0x3FC(x5)
        mem[7] = 32'h0000_006F; // jal  x0, 0

        npu_cmd_valid = 1'b0; npu_cmd_write = 1'b0; npu_cmd_offset = 8'd0; npu_cmd_wdata = 32'd0;
        npu_tcm_valid = 1'b0; npu_tcm_write = 1'b0; npu_tcm_addr = 10'd0; npu_tcm_wdata = 32'd0; npu_tcm_wstrb = 4'd0;

        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        // Wait for CPU TCM test
        repeat (60) @(posedge clk);
        if (u_soc.u_core.regs[10] !== 32'hDEAD_BEEF ||
            u_soc.u_core.regs[11] !== 32'hDEAD_BEEF ||
            dmem_tcm_leaks != 0)
            $fatal(1, "FAIL CPU TCM: x10=0x%08x x11=0x%08x leaks=%0d",
                   u_soc.u_core.regs[10], u_soc.u_core.regs[11], dmem_tcm_leaks);

        // NPU TCM test: A = [1,2,3,4] at 0x0400_1000, B = [1,2,3,4] at 0x0400_1010 -> INT8 DOT = 1+4+9+16 = 30
        npu_tcm_wr(10'h000, 32'h0403_0201);
        npu_tcm_wr(10'h010, 32'h0403_0201);
        npu_wr(8'h04, 32'h0000_0003); // OP_DOT (3), DT_INT8 (0)
        npu_wr(8'h08, 32'h0400_1000); // A in NPU TCM
        npu_wr(8'h0C, 32'h0400_1010); // B in NPU TCM
        npu_wr(8'h10, 32'h0400_1020); // C in NPU TCM
        npu_wr(8'h18, 32'd1);         // M = 1 word
        npu_wr(8'h00, 32'd1);         // start

        for (cyc = 0; cyc < 50 && !npu_done; cyc = cyc + 1) @(posedge clk);
        if (!npu_done || u_npu.result_q !== 32'd30 || npu_ext_reqs != 0)
            $fatal(1, "FAIL NPU TCM: done=%0b result=%0d ext_reqs=%0d",
                   npu_done, u_npu.result_q, npu_ext_reqs);

        $display("PASS tb_tcm (CPU 1KiB TCM=0x%08x leaks=%0d, NPU 1KiB TCM DOT=%0d ext_reqs=%0d)",
                 u_soc.u_core.regs[11], dmem_tcm_leaks, u_npu.result_q, npu_ext_reqs);
        $finish;
    end
endmodule
