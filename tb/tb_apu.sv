`timescale 1ns/1ps
// End-to-end BIRTHDAY-APU testbench:
//   - CPU core 0 dispatches an 8-thread (2 warps x 4 lanes) FMA shader kernel
//     to birthday_gpu at 0x0300_xxxx:  C[i] = A[i] * B[i] + 10
//   - Waits for GPU_CTRL.done (bit 1), then prints "APU" over UART_TX (0x0200_C000).
//   - Verifies all 8 elements of C in unified shared memory.
module tb_apu;
    localparam integer NUM_CORES = 4;

    logic clk_base  = 1'b0;
    logic clk_boost = 1'b0;
    logic rst_n     = 1'b0;
    always #1.000 clk_base  = ~clk_base;
    always #0.571 clk_boost = ~clk_boost;

    logic                      mem_req_valid, mem_req_ready, mem_req_write, mem_resp_valid;
    logic [31:0]               mem_req_addr, mem_req_wdata, mem_resp_rdata;
    logic [3:0]                mem_req_wstrb;
    logic [NUM_CORES-1:0]      uart_tx_valid, trap;
    logic [NUM_CORES*8-1:0]    uart_tx_data;
    logic [NUM_CORES*32-1:0]   pc_debug;
    logic                      gpu_busy, gpu_done, boost_active, sys_clk;
    logic [31:0]               l2_hit_cnt, l2_miss_cnt, l3_hit_cnt, l3_miss_cnt, l3_wb_cnt;

    birthday_apu #(
        .NUM_CORES(NUM_CORES),
        .NUM_LANES(4),
        .L2_SETS(256),
        .L3_SETS(512)
    ) dut (
        .clk_base(clk_base), .clk_boost(clk_boost), .rst_n(rst_n),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(1'b0),
        .mem_resp_rdata(mem_resp_rdata),
        .uart_tx_valid(uart_tx_valid), .uart_tx_data(uart_tx_data),
        .pc_debug(pc_debug), .trap(trap),
        .gpu_busy(gpu_busy), .gpu_done(gpu_done),
        .npu_busy(), .npu_done(),
        .boost_active(boost_active), .sys_clk(sys_clk),
        .l2_hit_cnt(l2_hit_cnt), .l2_miss_cnt(l2_miss_cnt),
        .l3_hit_cnt(l3_hit_cnt), .l3_miss_cnt(l3_miss_cnt),
        .l3_wb_cnt(l3_wb_cnt)
    );

    // 4 KiB unified shared RAM (1024 words)
    logic [31:0] mem [0:1023];
    logic        mem_pending, mem_pending_write;
    logic [31:0] mem_pending_addr;
    logic [7:0]  tx_buf [0:7];
    integer      tx_cnt, cycles, j, k;
    integer      exp_val;
    logic [31:0] got_c;
    logic [31:0] c_addr;
    logic [8:0]  c_idx;
    logic [20:0] c_tag;

    assign mem_req_ready = !mem_pending;

    always_ff @(posedge sys_clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_resp_valid    <= 1'b0;
            mem_pending       <= 1'b0;
            mem_pending_write <= 1'b0;
            mem_pending_addr  <= 32'd0;
            mem_resp_rdata    <= 32'd0;
            tx_cnt            <= 0;
            cycles            <= 0;
        end else begin
            cycles         <= cycles + 1;
            mem_resp_valid <= 1'b0;

            if (uart_tx_valid[0] && tx_cnt < 8) begin
                tx_buf[tx_cnt] <= uart_tx_data[7:0];
                tx_cnt         <= tx_cnt + 1;
            end

            if (mem_req_valid && mem_req_ready) begin
                mem_pending       <= 1'b1;
                mem_pending_write <= mem_req_write;
                mem_pending_addr  <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:12] == 20'b0)) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (mem_req_wstrb[j])
                            mem[mem_req_addr[11:2]][j*8 +: 8] <= mem_req_wdata[j*8 +: 8];
                end
            end
            if (mem_pending) begin
                mem_resp_valid <= 1'b1;
                mem_resp_rdata <= (!mem_pending_write && (mem_pending_addr[31:12] == 20'b0))
                                  ? mem[mem_pending_addr[11:2]] : 32'd0;
                mem_pending    <= 1'b0;
            end
        end
    end

    always @(negedge sys_clk) begin
        if (rst_n) begin
            if (|trap) $fatal(1, "Unexpected CPU trap mask=%b at cycle %0d", trap, cycles);
            if (tx_cnt == 3) begin
                if (tx_buf[0] !== "A" || tx_buf[1] !== "P" || tx_buf[2] !== "U")
                    $fatal(1, "Bad UART output: %c%c%c", tx_buf[0], tx_buf[1], tx_buf[2]);
                for (k = 0; k < 8; k = k + 1) begin
                    exp_val = (k + 1) * (k + 2) + 10;
                    c_addr  = 32'h0500 + (k * 4);
                    c_idx   = c_addr[10:2];
                    c_tag   = c_addr[31:11];
                    // Read coherent value from write-back L3/APU LLC if resident, else backing RAM
                    if (dut.u_l3_cache.valid0_q[c_idx] && (dut.u_l3_cache.tag0_arr[c_idx] == c_tag))
                        got_c = dut.u_l3_cache.data0_arr[c_idx];
                    else if (dut.u_l3_cache.valid1_q[c_idx] && (dut.u_l3_cache.tag1_arr[c_idx] == c_tag))
                        got_c = dut.u_l3_cache.data1_arr[c_idx];
                    else
                        got_c = mem[(32'h0500 >> 2) + k];
                    if (got_c !== exp_val)
                        $fatal(1, "GPU C[%0d] mismatch: got=%0d exp=%0d", k, got_c, exp_val);
                end
                $display("L2 hits=%0d misses=%0d | L3/APU-LLC hits=%0d misses=%0d wb=%0d",
                         l2_hit_cnt, l2_miss_cnt, l3_hit_cnt, l3_miss_cnt, l3_wb_cnt);
                $display("PASS tb_apu (4-core CPU + L2 + L3/APU-LLC + 4-lane GPU, 8 threads FMA, UART=\"%c%c%c\", cycles=%0d)",
                         tx_buf[0], tx_buf[1], tx_buf[2], cycles);
                $finish;
            end
            if (cycles >= 5000)
                $fatal(1, "TIMEOUT tb_apu (tx_cnt=%0d busy=%b done=%b)", tx_cnt, gpu_busy, gpu_done);
        end
    end

    initial begin
        for (k = 0; k < 1024; k = k + 1) mem[k] = 32'h0;

        // CPU program (only core 0 launches GPU & prints "APU"; cores 1..3 spin)
        //   0x00: csrrs x5, mhartid, x0      (f14022f3)
        //   0x04: bne   x5, x0, spin         (02029e63) -> 0x40
        //   0x08: lui   x6, 0x03000          (03000337) # GPU MMIO base
        //   0x0c: addi  x7, x0, 0x200        (20000393) # GPU_PC = 0x200
        //   0x10: sw    x7, 4(x6)            (00732223)
        //   0x14: addi  x7, x0, 8            (00800393) # GPU_THREADS = 8
        //   0x18: sw    x7, 8(x6)            (00732423)
        //   0x1c: addi  x7, x0, 0x400        (40000393) # ARG0 = A (0x400)
        //   0x20: sw    x7, 12(x6)           (00732623)
        //   0x24: addi  x7, x0, 0x480        (48000393) # ARG1 = B (0x480)
        //   0x28: sw    x7, 16(x6)           (00732823)
        //   0x2c: addi  x7, x0, 0x500        (50000393) # ARG2 = C (0x500)
        //   0x30: sw    x7, 20(x6)           (00732a23)
        //   0x34: addi  x7, x0, 1            (00100393) # launch GPU!
        //   0x38: sw    x7, 0(x6)            (00732023)
        //   0x3c: jal   x0, poll             (0080006f) -> 0x44
        // spin (0x40):
        //   0x40: jal   x0, spin             (0000006f)
        // poll (0x44):
        //   0x44: lw    x8, 0(x6)            (00032403)
        //   0x48: andi  x8, x8, 2            (00247413) # GPU_CTRL.done
        //   0x4c: beq   x8, x0, poll         (fe040ce3)
        //   0x50: lui   x9, 0x0200c          (0200c4b7) # UART_TX
        //   0x54: addi  x10, x0, 'A' (0x41)  (04100513)
        //   0x58: sw    x10, 0(x9)           (00a4a023)
        //   0x5c: addi  x10, x0, 'P' (0x50)  (05000513)
        //   0x60: sw    x10, 0(x9)           (00a4a023)
        //   0x64: addi  x10, x0, 'U' (0x55)  (05500513)
        //   0x68: sw    x10, 0(x9)           (00a4a023)
        //   0x6c: jal   x0, spin             (fd5ff06f)
        mem[0]  = 32'hf14022f3;
        mem[1]  = 32'h02029e63;
        mem[2]  = 32'h03000337;
        mem[3]  = 32'h20000393;
        mem[4]  = 32'h00732223;
        mem[5]  = 32'h00800393;
        mem[6]  = 32'h00732423;
        mem[7]  = 32'h40000393;
        mem[8]  = 32'h00732623;
        mem[9]  = 32'h48000393;
        mem[10] = 32'h00732823;
        mem[11] = 32'h50000393;
        mem[12] = 32'h00732a23;
        mem[13] = 32'h00100393;
        mem[14] = 32'h00732023;
        mem[15] = 32'h0080006f;
        mem[16] = 32'h0000006f;
        mem[17] = 32'h00032403;
        mem[18] = 32'h00247413;
        mem[19] = 32'hfe040ce3;
        mem[20] = 32'h0200c4b7;
        mem[21] = 32'h04100513;
        mem[22] = 32'h00a4a023;
        mem[23] = 32'h05000513;
        mem[24] = 32'h00a4a023;
        mem[25] = 32'h05500513;
        mem[26] = 32'h00a4a023;
        mem[27] = 32'hfd5ff06f;

        // GPU shader kernel at 0x200 (word index 128):
        //   r5 = A, r6 = B, r7 = C
        //   LD   r1, [r5 + tid*4]    -> op=0xB, rd=1, rs1=5           (0xb150_0000)
        //   LD   r2, [r6 + tid*4]    -> op=0xB, rd=2, rs1=6           (0xb260_0000)
        //   MOVI r3, 10              -> op=0x1, rd=3, imm=10          (0x1300_000a)
        //   FMA  r3, r1, r2          -> op=0x5, rd=3, rs1=1, rs2=2    (0x5312_0000)
        //   ST   [r7 + tid*4], r3    -> op=0xC, rs1=7, rs2=3          (0xc073_0000)
        //   RET                      -> op=0xF                        (0xf000_0000)
        mem[(32'h200 >> 2) + 0] = 32'hb150_0000;
        mem[(32'h200 >> 2) + 1] = 32'hb260_0000;
        mem[(32'h200 >> 2) + 2] = 32'h1300_000a;
        mem[(32'h200 >> 2) + 3] = 32'h5312_0000;
        mem[(32'h200 >> 2) + 4] = 32'hc073_0000;
        mem[(32'h200 >> 2) + 5] = 32'hf000_0000;

        // Input vectors A[0..7] at 0x400 and B[0..7] at 0x480
        for (k = 0; k < 8; k = k + 1) begin
            mem[(32'h400 >> 2) + k] = k + 1;
            mem[(32'h480 >> 2) + k] = k + 2;
        end

        #8;
        rst_n = 1'b1;
    end
endmodule
