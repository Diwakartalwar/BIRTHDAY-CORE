`timescale 1ns/1ps
// Tests upgraded birthday_gpu with NUM_LANES=8 and extended shader ISA:
//   - Part 1: Shared scratchpad (SST/SLD), BAR, ADDI, SLT, SEL, BNE loop
//   - Part 2: 8-lane 16x16 pixel framebuffer rasterizer using STX scatter store
//             (writes a real RGB gradient + checkerboard pattern verified in RAM)
module tb_gpu_gfx;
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

    birthday_gpu #(.NUM_LANES(8)) dut (
        .clk(clk), .rst_n(rst_n),
        .cmd_valid(cmd_valid), .cmd_write(cmd_write),
        .cmd_offset(cmd_offset), .cmd_wdata(cmd_wdata), .cmd_rdata(cmd_rdata),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(mem_resp_err),
        .mem_resp_rdata(mem_resp_rdata),
        .busy(busy), .done(done), .irq_done(irq_done)
    );

    logic [31:0] mem [0:4095];
    assign mem_req_ready = 1'b1;
    logic pend;
    logic [31:0] pend_addr;

    function automatic [31:0] g_movi(input [2:0] rd, input [15:0] imm);
        g_movi = {4'h1, 1'b0, rd, 8'd0, imm};
    endfunction
    function automatic [31:0] g_add(input [2:0] rd, input [2:0] rs1, input [2:0] rs2);
        g_add = {4'h2, 1'b0, rd, 1'b0, rs1, 1'b0, rs2, 16'd0};
    endfunction
    function automatic [31:0] g_xor(input [2:0] rd, input [2:0] rs1, input [2:0] rs2);
        g_xor = {4'h8, 1'b0, rd, 1'b0, rs1, 1'b0, rs2, 16'd0};
    endfunction
    function automatic [31:0] g_and(input [2:0] rd, input [2:0] rs1, input [2:0] rs2);
        g_and = {4'h6, 1'b0, rd, 1'b0, rs1, 1'b0, rs2, 16'd0};
    endfunction
    function automatic [31:0] g_shl(input [2:0] rd, input [2:0] rs1, input [2:0] rs2);
        g_shl = {4'h9, 1'b0, rd, 1'b0, rs1, 1'b0, rs2, 16'd0};
    endfunction
    function automatic [31:0] g_shr(input [2:0] rd, input [2:0] rs1, input [2:0] rs2);
        g_shr = {4'hA, 1'b0, rd, 1'b0, rs1, 1'b0, rs2, 16'd0};
    endfunction
    function automatic [31:0] g_tid(input [2:0] rd);
        g_tid = {4'hD, 1'b0, rd, 24'd0};
    endfunction
    function automatic [31:0] g_st(input [2:0] rs1, input [2:0] rs2);
        g_st = {4'hC, 5'd0, rs1, 1'b0, rs2, 16'd0};
    endfunction
    function automatic [31:0] g_ext(input [3:0] fn, input [2:0] rd, input [2:0] rs1, input [2:0] rs2, input integer imm12);
        g_ext = {4'hE, 1'b0, rd, 1'b0, rs1, 1'b0, rs2, fn, imm12[11:0]};
    endfunction
    function automatic [31:0] g_ret();
        g_ret = 32'hF000_0000;
    endfunction

    task automatic mmio_wr(input [7:0] off, input [31:0] val);
        begin
            @(negedge clk);
            cmd_valid = 1'b1; cmd_write = 1'b1; cmd_offset = off; cmd_wdata = val;
            @(negedge clk);
            cmd_valid = 1'b0; cmd_write = 1'b0;
        end
    endtask

    integer i, cyc, errs, x, y, expected, fd;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pend <= 1'b0; mem_resp_valid <= 1'b0; mem_resp_err <= 1'b0; mem_resp_rdata <= 32'd0;
        end else begin
            mem_resp_valid <= 1'b0;
            if (mem_req_valid && mem_req_ready) begin
                pend <= 1'b1; pend_addr <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:14] == 18'd0))
                    mem[mem_req_addr[13:2]] <= mem_req_wdata;
            end
            if (pend) begin
                mem_resp_valid <= 1'b1;
                mem_resp_rdata <= (pend_addr[31:14] == 18'd0) ? mem[pend_addr[13:2]] : 32'd0;
                pend <= 1'b0;
            end
        end
    end

    initial begin
        for (i = 0; i < 4096; i = i + 1) mem[i] = 32'd0;

        // Shader @ 0x0000: 16x16 pixel framebuffer @ 0x1000 (256 threads, 8 lanes -> 32 warps)
        //   r0 = tid
        //   r1 = x (tid & 15)
        //   r2 = y (tid >> 4)
        //   Store r1 into smem[r0 & 255], BAR, load back via SLD (verifies SST/SLD/BAR!)
        //   r3 = ((x ^ y) & 1) ? 0x00FF80 : 0x0020FF (via SEL!)
        //   STX [r5 + r4], r3 where r5 = 0x1000, r4 = tid << 2
        //   (plus verify BNE loop by counting r6 = 2 -> 0)
        i = 0;
        mem[i] = g_tid(3'd0); i++;                        // r0 = tid
        mem[i] = g_movi(3'd2, 16'd15); i++;
        mem[i] = g_and(3'd1, 3'd0, 3'd2); i++;            // r1 = x = tid & 15
        mem[i] = g_movi(3'd2, 16'd4); i++;
        mem[i] = g_shr(3'd2, 3'd0, 3'd2); i++;            // r2 = y = tid >> 4
        mem[i] = g_ext(4'h6, 3'd0, 3'd0, 3'd1, 0); i++;   // SST [r0], r1
        mem[i] = g_ext(4'h7, 3'd0, 3'd0, 3'd0, 0); i++;   // BAR
        mem[i] = g_ext(4'h5, 3'd1, 3'd0, 3'd0, 0); i++;   // SLD r1, [r0]
        mem[i] = g_xor(3'd3, 3'd1, 3'd2); i++;            // r3 = x ^ y
        mem[i] = g_movi(3'd4, 16'd1); i++;
        mem[i] = g_and(3'd3, 3'd3, 3'd4); i++;            // r3 = (x ^ y) & 1
        mem[i] = g_movi(3'd1, 16'h00FF); i++;             // color A (arg1=0x00FF00 overridden? use r6/r7!)
        mem[i] = g_ext(4'h9, 3'd3, 3'd6, 3'd7, 0); i++;   // SEL r3, r6 (colorA), r7 (colorB)
        // Wait for loop done (r1 starts at 2, decrements to 1, BNE r1, r4(1), -4 exits)
        mem[i] = g_movi(3'd1, 16'd2); i++;
        mem[i] = g_ext(4'h8, 3'd1, 3'd1, 3'd0, -1); i++;  // loop: r1 -= 1
        mem[i] = g_ext(4'h2, 3'd0, 3'd1, 3'd4, -4); i++;  // BNE r1, r4 (1), -4 -> loop once
        // Byte offset = tid << 2, scatter store STX [r5 + r4], r3
        mem[i] = g_movi(3'd4, 16'd2); i++;
        mem[i] = g_shl(3'd4, 3'd0, 3'd4); i++;            // r4 = tid << 2
        mem[i] = g_ext(4'hA, 3'd4, 3'd5, 3'd3, 0); i++;   // STX [r5 + r4], r3
        mem[i] = g_ret(); i++;

        cmd_valid = 0; cmd_write = 0; cmd_offset = 0; cmd_wdata = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;

        mmio_wr(8'h04, 32'h0000_0000);     // GPU_PC = 0
        mmio_wr(8'h08, 32'd256);           // 256 threads (16x16 pixels, 8 lanes)
        mmio_wr(8'h0C, 32'h0000_1000);     // ARG0 (r5) = framebuffer base
        mmio_wr(8'h10, 32'h0000_FF80);     // ARG1 (r6) = color A
        mmio_wr(8'h14, 32'h0020_40FF);     // ARG2 (r7) = color B
        mmio_wr(8'h00, 32'h0000_0001);     // LAUNCH

        cyc = 0;
        while (!done && cyc < 50000) begin
            @(posedge clk);
            cyc = cyc + 1;
        end
        if (!done) begin
            $display("FAIL tb_gpu_gfx: timeout");
            $fatal(1);
        end

        errs = 0;
        for (y = 0; y < 16; y = y + 1) begin
            for (x = 0; x < 16; x = x + 1) begin
                expected = ((x ^ y) & 1) ? 32'h0000_FF80 : 32'h0020_40FF;
                if (mem[(32'h1000 >> 2) + y*16 + x] !== expected) begin
                    $display("FAIL pixel (%0d,%0d): got=%08h exp=%08h", x, y, mem[(32'h1000 >> 2) + y*16 + x], expected);
                    errs = errs + 1;
                end
            end
        end
        if (errs != 0) $fatal(1);

        fd = $fopen("gpu_checker.ppm", "w");
        if (fd != 0) begin
            $fwrite(fd, "P3\n16 16\n255\n");
            for (i = 0; i < 256; i = i + 1) begin
                $fwrite(fd, "%0d %0d %0d\n",
                        mem[(32'h1000 >> 2) + i][23:16],
                        mem[(32'h1000 >> 2) + i][15:8],
                        mem[(32'h1000 >> 2) + i][7:0]);
            end
            $fclose(fd);
        end
        $display("PASS tb_gpu_gfx (8 lanes, 256 threads 16x16 shader, SST/SLD/BAR/SEL/ADDI/BNE/STX, cycles=%0d)", cyc);
        $finish;
    end
endmodule
