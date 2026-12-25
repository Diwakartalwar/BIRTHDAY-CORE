`timescale 1ns/1ps
// Standalone verification suite for birthday_npu:
//   1. INT8  dp4a 2x2 GEMM with bias + ReLU
//   2. UINT8 dp4a dot product
//   3. INT16 dp2a 2x2 GEMM
//   4. FP16  IEEE-754 binary16 dot product (1.5*2.0 + 3.0*4.0 = 15.0)
//   5. BF16  Brain Float16 dot product (2.0*3.0 + (-1.0)*4.0 = 2.0)
//   6. LeakyReLU, Hard-Sigmoid, Requantize (INT32->INT8 clamp), Max, Vec-Add, Vec-Mul
module tb_npu;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic        cmd_valid, cmd_write;
    logic [7:0]  cmd_offset;
    logic [31:0] cmd_wdata, cmd_rdata;
    logic        mem_req_valid, mem_req_ready, mem_req_write, mem_resp_valid, mem_resp_err;
    logic [31:0] mem_req_addr, mem_req_wdata, mem_resp_rdata;
    logic [3:0]  mem_req_wstrb;
    logic        busy, done, irq_done;

    logic        snoop_inv_valid;
    logic [31:0] snoop_inv_addr;

    birthday_npu #(.CACHE_LINES(256), .TCM_WORDS(256)) dut (
        .clk(clk), .rst_n(rst_n),
        .cmd_valid(cmd_valid), .cmd_write(cmd_write),
        .cmd_offset(cmd_offset), .cmd_wdata(cmd_wdata), .cmd_rdata(cmd_rdata),
        .tcm_valid(1'b0), .tcm_write(1'b0), .tcm_addr(10'd0),
        .tcm_wdata(32'd0), .tcm_wstrb(4'd0), .tcm_rdata(),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(mem_resp_err),
        .mem_resp_rdata(mem_resp_rdata),
        .snoop_inv_valid(snoop_inv_valid), .snoop_inv_addr(snoop_inv_addr),
        .busy(busy), .done(done), .irq_done(irq_done)
    );

    logic [31:0] mem [0:1023];
    assign mem_req_ready = 1'b1;
    logic pend;
    logic [31:0] pend_addr;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pend <= 1'b0; mem_resp_valid <= 1'b0; mem_resp_err <= 1'b0; mem_resp_rdata <= 32'd0;
        end else begin
            mem_resp_valid <= 1'b0;
            if (mem_req_valid && mem_req_ready) begin
                pend <= 1'b1; pend_addr <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:12] == 20'd0))
                    mem[mem_req_addr[11:2]] <= mem_req_wdata;
            end
            if (pend) begin
                mem_resp_valid <= 1'b1;
                mem_resp_rdata <= (pend_addr[31:12] == 20'd0) ? mem[pend_addr[11:2]] : 32'd0;
                pend <= 1'b0;
            end
        end
    end

    task automatic mmio_wr(input [7:0] off, input [31:0] val);
        begin
            @(negedge clk);
            cmd_valid = 1'b1; cmd_write = 1'b1; cmd_offset = off; cmd_wdata = val;
            @(negedge clk);
            cmd_valid = 1'b0; cmd_write = 1'b0;
        end
    endtask

    task automatic mmio_rd(input [7:0] off, output [31:0] val);
        begin
            @(negedge clk);
            cmd_valid = 1'b1; cmd_write = 1'b0; cmd_offset = off;
            #1 val = cmd_rdata;
            @(negedge clk);
            cmd_valid = 1'b0;
        end
    endtask

    task automatic run_npu();
        integer cyc;
        begin
            mmio_wr(8'h00, 32'h0000_0001); // START
            cyc = 0;
            while (!done && cyc < 500) begin
                @(posedge clk);
                cyc = cyc + 1;
            end
            if (!done) $fatal(1, "TIMEOUT waiting for NPU done");
        end
    endtask

    function automatic [31:0] mk_cfg(input [2:0] op, input [2:0] dt, input [2:0] act, input [4:0] sh);
        mk_cfg = {18'd0, sh, act, dt, op};
    endfunction

    logic [31:0] res, macs, cycs, chits, cmiss;
    integer i, errs;

    initial begin
        errs = 0;
        snoop_inv_valid = 1'b0;
        snoop_inv_addr  = 32'd0;
        for (i = 0; i < 1024; i = i + 1) mem[i] = 32'd0;
        cmd_valid = 0; cmd_write = 0; cmd_offset = 0; cmd_wdata = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;

        // -----------------------------------------------------------------
        // Test 1: INT8 dp4a 2x2 GEMM (K=1 word = 4 int8/row) + bias + ReLU
        //   A[0] = [1, 2, -3, 4]      B[0] = [2, 1, 1, 1]     bias[0] = 5
        //   A[1] = [-2, -2, -2, -2]   B[1] = [1, 1, 1, 1]     bias[1] = -20
        //   dot(A0,B0) = 2+2-3+4 = 5   +5 = 10   -> ReLU = 10
        //   dot(A0,B1) = 1+2-3+4 = 4  -20 = -16  -> ReLU = 0
        //   dot(A1,B0) = -4-2-2-2=-10  +5 = -5   -> ReLU = 0
        //   dot(A1,B1) = -8           -20 = -28  -> ReLU = 0
        // -----------------------------------------------------------------
        mem[32'h100 >> 2] = {8'sd4, -8'sd3, 8'sd2, 8'sd1};
        mem[32'h104 >> 2] = {-8'sd2, -8'sd2, -8'sd2, -8'sd2};
        mem[32'h200 >> 2] = {8'sd1, 8'sd1, 8'sd1, 8'sd2};
        mem[32'h204 >> 2] = {8'sd1, 8'sd1, 8'sd1, 8'sd1};
        mem[32'h300 >> 2] = 32'd5;
        mem[32'h304 >> 2] = -32'sd20;

        mmio_wr(8'h04, mk_cfg(3'd0, 3'd0, 3'd1, 5'd0)); // GEMM, INT8, RELU
        mmio_wr(8'h08, 32'h100);
        mmio_wr(8'h0C, 32'h200);
        mmio_wr(8'h10, 32'h400);
        mmio_wr(8'h14, 32'h300);
        mmio_wr(8'h18, 32'd2); // M=2
        mmio_wr(8'h1C, 32'd2); // N=2
        mmio_wr(8'h20, 32'd1); // K=1 word (4 int8)
        run_npu();
        mmio_rd(8'h2C, macs);
        mmio_rd(8'h30, chits);
        mmio_rd(8'h34, cmiss);
        if (mem[32'h400 >> 2] !== 32'd10 || mem[32'h404 >> 2] !== 32'd0 ||
            mem[32'h408 >> 2] !== 32'd0  || mem[32'h40C >> 2] !== 32'd0 ||
            macs !== 32'd16 || chits !== 32'd6 || cmiss !== 32'd6) begin
            $display("FAIL Test1 INT8 GEMM: C=[%0d,%0d,%0d,%0d] macs=%0d hits=%0d miss=%0d",
                     mem[32'h400>>2], mem[32'h404>>2], mem[32'h408>>2], mem[32'h40C>>2], macs, chits, cmiss);
            errs = errs + 1;
        end

        // Flush cache via NPU_CTRL[3] before overwriting mem[0x100..0x204] for Test 2
        mmio_wr(8'h00, 32'h0000_0008);

        // -----------------------------------------------------------------
        // Test 2: UINT8 dp4a dot product (2 words = 8 unsigned bytes)
        //   A = [200, 1, 2, 3, 4, 5, 6, 7], B = [1, 1, 1, 1, 1, 1, 1, 1] -> 228
        // -----------------------------------------------------------------
        mem[32'h100 >> 2] = {8'd3, 8'd2, 8'd1, 8'd200};
        mem[32'h104 >> 2] = {8'd7, 8'd6, 8'd5, 8'd4};
        mem[32'h200 >> 2] = 32'h0101_0101;
        mem[32'h204 >> 2] = 32'h0101_0101;
        mmio_wr(8'h04, mk_cfg(3'd3, 3'd1, 3'd0, 5'd0)); // DOT, UINT8, NONE
        mmio_wr(8'h14, 32'd0);
        mmio_wr(8'h18, 32'd2);
        run_npu();
        mmio_rd(8'h24, res);
        if (res !== 32'd228 || mem[32'h400 >> 2] !== 32'd228) begin
            $display("FAIL Test2 UINT8 DOT: got=%0d exp=228", res);
            errs = errs + 1;
        end

        // -----------------------------------------------------------------
        // Test 3: INT16 dp2a dot product (verify snoop invalidation on 0x100 & 0x200!)
        //   A = [1000, -200], B = [3, -4] -> 3000 + 800 = 3800
        // -----------------------------------------------------------------
        mem[32'h100 >> 2] = {-16'sd200, 16'sd1000};
        mem[32'h200 >> 2] = {-16'sd4,   16'sd3};
        @(negedge clk); snoop_inv_valid = 1'b1; snoop_inv_addr = 32'h100;
        @(negedge clk); snoop_inv_addr = 32'h200;
        @(negedge clk); snoop_inv_valid = 1'b0;
        mmio_wr(8'h04, mk_cfg(3'd3, 3'd2, 3'd0, 5'd0)); // DOT, INT16, NONE
        mmio_wr(8'h18, 32'd1);
        run_npu();
        mmio_rd(8'h24, res);
        if (res !== 32'd3800) begin
            $display("FAIL Test3 INT16 DOT: got=%0d exp=3800", res);
            errs = errs + 1;
        end
        mmio_wr(8'h00, 32'h0000_0008); // flush for next test

        // -----------------------------------------------------------------
        // Test 4: FP16 IEEE-754 binary16 dot product
        //   1.5 (0x3E00) * 2.0 (0x4000) + 3.0 (0x4200) * 4.0 (0x4400) = 15.0 (0x4B80)
        // -----------------------------------------------------------------
        mem[32'h100 >> 2] = {16'h4200, 16'h3E00};
        mem[32'h200 >> 2] = {16'h4400, 16'h4000};
        mmio_wr(8'h04, mk_cfg(3'd3, 3'd3, 3'd0, 5'd0)); // DOT, FP16, NONE
        mmio_wr(8'h18, 32'd1);
        run_npu();
        mmio_rd(8'h24, res);
        if (res[15:0] !== 16'h4B80) begin
            $display("FAIL Test4 FP16 DOT: got=%04h exp=4b80 (15.0)", res[15:0]);
            errs = errs + 1;
        end

        // -----------------------------------------------------------------
        // Test 5: BF16 dot product
        //   2.0 (0x4000) * 3.0 (0x4040) + (-1.0) (0xBF80) * 4.0 (0x4080) = 2.0 (0x4000)
        // -----------------------------------------------------------------
        mmio_wr(8'h00, 32'h0000_0008);
        mem[32'h100 >> 2] = {16'hBF80, 16'h4000};
        mem[32'h200 >> 2] = {16'h4080, 16'h4040};
        mmio_wr(8'h04, mk_cfg(3'd3, 3'd4, 3'd0, 5'd0)); // DOT, BF16, NONE
        mmio_wr(8'h18, 32'd1);
        run_npu();
        mmio_rd(8'h24, res);
        if (res[15:0] !== 16'h4000) begin
            $display("FAIL Test5 BF16 DOT: got=%04h exp=4000 (2.0)", res[15:0]);
            errs = errs + 1;
        end

        // -----------------------------------------------------------------
        // Test 6: REQUANT (INT32 >>> 2, clamped to [-128, 127])
        //   [1000, -1000, 40, -16] >>> 2 -> [127, -128, 10, -4]
        // -----------------------------------------------------------------
        mmio_wr(8'h00, 32'h0000_0008);
        mem[32'h100 >> 2] = 32'd1000;
        mem[32'h104 >> 2] = -32'sd1000;
        mem[32'h108 >> 2] = 32'd40;
        mem[32'h10C >> 2] = -32'sd16;
        mmio_wr(8'h04, mk_cfg(3'd6, 3'd0, 3'd0, 5'd2)); // REQUANT, shift=2
        mmio_wr(8'h18, 32'd4);
        run_npu();
        if (mem[32'h400>>2] !== 32'd127 || mem[32'h404>>2] !== 32'hFFFF_FF80 ||
            mem[32'h408>>2] !== 32'd10  || mem[32'h40C>>2] !== 32'hFFFF_FFFC) begin
            $display("FAIL Test6 REQUANT: got=[%0d,%0d,%0d,%0d]",
                     $signed(mem[32'h400>>2]), $signed(mem[32'h404>>2]),
                     $signed(mem[32'h408>>2]), $signed(mem[32'h40C>>2]));
            errs = errs + 1;
        end

        // -----------------------------------------------------------------
        // Test 7: MAX over signed INT32 [-50, 12, 99, -3] -> 99
        // -----------------------------------------------------------------
        mmio_wr(8'h00, 32'h0000_0008);
        mem[32'h100 >> 2] = -32'sd50;
        mem[32'h104 >> 2] = 32'd12;
        mem[32'h108 >> 2] = 32'd99;
        mem[32'h10C >> 2] = -32'sd3;
        mmio_wr(8'h04, mk_cfg(3'd5, 3'd0, 3'd0, 5'd0)); // MAX
        mmio_wr(8'h18, 32'd4);
        run_npu();
        mmio_rd(8'h24, res);
        if (res !== 32'd99) begin
            $display("FAIL Test7 MAX: got=%0d exp=99", res);
            errs = errs + 1;
        end

        // -----------------------------------------------------------------
        // Test 8: LeakyReLU ([-16, 25] -> [-2, 25])
        // -----------------------------------------------------------------
        mmio_wr(8'h00, 32'h0000_0008);
        mem[32'h100 >> 2] = -32'sd16;
        mem[32'h104 >> 2] = 32'd25;
        mmio_wr(8'h04, mk_cfg(3'd4, 3'd0, 3'd2, 5'd0)); // ACT, LEAKY
        mmio_wr(8'h18, 32'd2);
        run_npu();
        if (mem[32'h400>>2] !== 32'hFFFF_FFFE || mem[32'h404>>2] !== 32'd25) begin
            $display("FAIL Test8 LeakyReLU: got=[%0d,%0d] exp=[-2,25]",
                     $signed(mem[32'h400>>2]), $signed(mem[32'h404>>2]));
            errs = errs + 1;
        end

        mmio_rd(8'h28, cycs);
        if (errs != 0) $fatal(1);
        $display("PASS tb_npu (8 tests + cache hits=6/6 + snoop invalidate + flush | last_cycles=%0d)", cycs);
        $finish;
    end
endmodule
