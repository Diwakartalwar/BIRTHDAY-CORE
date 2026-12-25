`timescale 1ns/1ps
// Randomized stress test for full birthday_apu:
//   4-core RV32IMA CPU cluster + L2 + L3/APU-LLC + 4-lane GPU
//   under random 1..4 cycle memory latency and random backpressure.
module tb_apu_stress;
    logic clk_base = 0;
    logic clk_boost = 0;
    logic rst_n = 0;
    always #10 clk_base  = ~clk_base;
    always #6  clk_boost = ~clk_boost;

    logic        mem_req_valid, mem_req_ready, mem_req_write, mem_resp_valid, mem_resp_err;
    logic [31:0] mem_req_addr, mem_req_wdata, mem_resp_rdata;
    logic [3:0]  mem_req_wstrb;
    logic [3:0]  uart_tx_valid, trap;
    logic [31:0] uart_tx_data;
    logic [127:0] pc_debug;
    logic        gpu_busy, gpu_done, boost_active, sys_clk;
    logic [31:0] l2_hit_cnt, l2_miss_cnt, l3_hit_cnt, l3_miss_cnt, l3_wb_cnt;

    birthday_apu #(
        .NUM_CORES(4),
        .NUM_LANES(4),
        .L2_SETS(64),
        .L3_SETS(128)
    ) dut (
        .clk_base(clk_base), .clk_boost(clk_boost), .rst_n(rst_n),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(mem_resp_err),
        .mem_resp_rdata(mem_resp_rdata),
        .uart_tx_valid(uart_tx_valid), .uart_tx_data(uart_tx_data),
        .pc_debug(pc_debug), .trap(trap),
        .gpu_busy(gpu_busy), .gpu_done(gpu_done),
        .npu_busy(), .npu_done(),
        .boost_active(boost_active), .sys_clk(sys_clk),
        .l2_hit_cnt(l2_hit_cnt), .l2_miss_cnt(l2_miss_cnt),
        .l3_hit_cnt(l3_hit_cnt), .l3_miss_cnt(l3_miss_cnt), .l3_wb_cnt(l3_wb_cnt)
    );

    logic [31:0] mem [0:4095];
    logic [15:0] lfsr = 16'hACE1;
    logic        busy_m;
    logic [2:0]  lat_cnt;
    logic [31:0] req_addr_q;
    integer      i, k, cyc, bp_stalls, tx_cnt;
    byte         tx_buf [0:7];

    assign mem_req_ready = !busy_m && (lfsr[1:0] != 2'b00);

    always_ff @(posedge sys_clk or negedge rst_n) begin
        if (!rst_n) begin
            lfsr           <= 16'hACE1;
            busy_m         <= 1'b0;
            lat_cnt        <= 3'd0;
            req_addr_q     <= 32'd0;
            mem_resp_valid <= 1'b0;
            mem_resp_err   <= 1'b0;
            mem_resp_rdata <= 32'd0;
            bp_stalls      <= 0;
        end else begin
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
            mem_resp_valid <= 1'b0;
            if (mem_req_valid && !mem_req_ready)
                bp_stalls <= bp_stalls + 1;
            if (mem_req_valid && mem_req_ready) begin
                busy_m     <= 1'b1;
                lat_cnt    <= {1'b0, lfsr[3:2]}; // 0..3 extra cycles (1..4 total)
                req_addr_q <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:14] == 18'd0)) begin
                    for (k = 0; k < 4; k = k + 1)
                        if (mem_req_wstrb[k])
                            mem[mem_req_addr[13:2]][k*8 +: 8] <= mem_req_wdata[k*8 +: 8];
                end
            end else if (busy_m) begin
                if (lat_cnt == 3'd0) begin
                    busy_m         <= 1'b0;
                    mem_resp_valid <= 1'b1;
                    mem_resp_rdata <= (req_addr_q[31:14] == 18'd0) ? mem[req_addr_q[13:2]] : 32'd0;
                end else begin
                    lat_cnt <= lat_cnt - 3'd1;
                end
            end
        end
    end

    initial begin
        for (i = 0; i < 4096; i = i + 1) mem[i] = 32'h0000_0013;

        // Shared boot: core 0 launches 8-thread GPU FMA kernel & prints "APU"; cores 1..3 increment shared counter
        mem[0]  = 32'hF140_22F3; // csrr t0, mhartid
        mem[1]  = 32'h0202_9E63; // bnez t0, worker (PC=0x20)
        // Core 0: configure GPU @ 0x0300_0000
        mem[2]  = 32'h0300_0337; // lui t1, 0x03000
        mem[3]  = 32'h2000_0393; // li t2, 0x200 (shader PC)
        mem[4]  = 32'h0073_2223; // sw t2, 4(t1)
        mem[5]  = 32'h0080_0393; // li t2, 8 (8 threads)
        mem[6]  = 32'h0073_2423; // sw t2, 8(t1)
        mem[7]  = 32'h4000_0393; // li t2, 0x400 (A)
        mem[8]  = 32'h0073_2623; // sw t2, 12(t1)
        mem[9]  = 32'h5000_0393; // li t2, 0x500 (B)
        mem[10] = 32'h0073_2823; // sw t2, 16(t1)
        mem[11] = 32'h6000_0393; // li t2, 0x600 (C)
        mem[12] = 32'h0073_2A23; // sw t2, 20(t1)
        mem[13] = 32'h0010_0393; // li t2, 1 (launch)
        mem[14] = 32'h0073_2023; // sw t2, 0(t1)
        // Wait for GPU done (bit 1)
        mem[15] = 32'h0003_2383; // lw t2, 0(t1)
        mem[16] = 32'h0023_F393; // andi t2, t2, 2
        mem[17] = 32'hFE03_8CE3; // beqz t2, -8
        // Print "APU" via UART_TX @ 0x0200_C000
        mem[18] = 32'h0200_C337; // lui t1, 0x0200C
        mem[19] = 32'h0410_0393; // 'A'
        mem[20] = 32'h0073_2023; // sw
        mem[21] = 32'h0500_0393; // 'P'
        mem[22] = 32'h0073_2023; // sw
        mem[23] = 32'h0550_0393; // 'U'
        mem[24] = 32'h0073_2023; // sw
        mem[25] = 32'h0000_006F; // spin

        // Workers (cores 1..3 @ 0x20 = word 8? Wait word 8 is core 0! Put worker at word 32 = 0x80)
        mem[1]  = 32'h0602_9E63; // bnez t0, +0x7C -> PC=0x80
        mem[32] = 32'h0000_1413; // nop
        mem[33] = 32'h0000_0493; // li s1, 0
        mem[34] = 32'h0014_8493; // addi s1, s1, 1
        mem[35] = 32'h0000_0537; // lui a0, 0
        mem[36] = 32'h7005_0513; // addi a0, a0, 0x700 (shared counter)
        mem[37] = 32'h0010_0593; // li a1, 1
        mem[38] = 32'h00B5_202F; // amoadd.w x0, a1, (a0)
        mem[39] = 32'h0050_0613; // li a2, 5
        mem[40] = 32'hFE96_14E3; // bne a2, s1, -24 (repeat 5 times per core -> total 15!)
        mem[41] = 32'h0000_006F; // spin

        // Shader @ 0x200 (word 128): C[i] = A[i]*B[i] + 10
        mem[128] = 32'hB050_0000; // LD r0, [r5 + tid*4]
        mem[129] = 32'hB160_0000; // LD r1, [r6 + tid*4]
        mem[130] = 32'h1200_000A; // MOVI r2, 10
        mem[131] = 32'h5201_0000; // FMA r2, r0, r1
        mem[132] = 32'hC072_0000; // ST [r7 + tid*4], r2
        mem[133] = 32'hF000_0000; // RET

        // Input arrays A @ 0x400 (word 256), B @ 0x500 (word 320), shared counter @ 0x700 (word 448)
        for (i = 0; i < 8; i = i + 1) begin
            mem[256 + i] = i + 2;
            mem[320 + i] = (i + 1) * 3;
        end
        mem[448] = 32'd0;

        tx_cnt = 0;
        repeat (5) @(posedge clk_base);
        rst_n = 1;

        for (cyc = 0; cyc < 5000; cyc = cyc + 1) begin
            @(posedge sys_clk);
            if (|trap) begin
                $display("FAIL tb_apu_stress: unexpected trap=%b pc=%h", trap, pc_debug);
                $fatal(1);
            end
            if (uart_tx_valid[0]) begin
                tx_buf[tx_cnt] = uart_tx_data[7:0];
                tx_cnt = tx_cnt + 1;
            end
            if (gpu_done && tx_cnt == 3) begin
                logic [31:0] cnow;
                logic [6:0]  ci;
                logic [22:0] ct;
                ci = 7'd64; ct = 32'h0700 >> 9;
                if (dut.u_l3_cache.valid0_q[ci] && (dut.u_l3_cache.tag0_arr[ci] == ct)) cnow = dut.u_l3_cache.data0_arr[ci];
                else if (dut.u_l3_cache.valid1_q[ci] && (dut.u_l3_cache.tag1_arr[ci] == ct)) cnow = dut.u_l3_cache.data1_arr[ci];
                else cnow = mem[448];
                if (cnow == 32'd15) cyc = 5000;
            end
        end

        if (!gpu_done || tx_cnt != 3 || tx_buf[0] != "A" || tx_buf[1] != "P" || tx_buf[2] != "U") begin
            $display("FAIL tb_apu_stress: gpu_done=%b tx_cnt=%0d cnt=%0d", gpu_done, tx_cnt, mem[448]);
            $fatal(1);
        end
        for (i = 0; i < 8; i = i + 1) begin
            logic [31:0] c_addr, got_c;
            logic [6:0]  c_idx;
            logic [22:0] c_tag;
            c_addr = 32'h0600 + (i * 4);
            c_idx  = c_addr[8:2];
            c_tag  = c_addr[31:9];
            if (dut.u_l3_cache.valid0_q[c_idx] && (dut.u_l3_cache.tag0_arr[c_idx] == c_tag))
                got_c = dut.u_l3_cache.data0_arr[c_idx];
            else if (dut.u_l3_cache.valid1_q[c_idx] && (dut.u_l3_cache.tag1_arr[c_idx] == c_tag))
                got_c = dut.u_l3_cache.data1_arr[c_idx];
            else
                got_c = mem[384 + i];
            if (got_c !== (mem[256 + i] * mem[320 + i] + 10)) begin
                $display("FAIL tb_apu_stress: C[%0d]=%0d exp=%0d", i, got_c, mem[256 + i] * mem[320 + i] + 10);
                $fatal(1);
            end
        end
        begin
            logic [31:0] cnt_val;
            logic [6:0]  cnt_idx;
            logic [22:0] cnt_tag;
            cnt_idx = 7'd64; // (0x700 >> 2) & 7'h7F
            cnt_tag = 32'h0700 >> 9;
            if (dut.u_l3_cache.valid0_q[cnt_idx] && (dut.u_l3_cache.tag0_arr[cnt_idx] == cnt_tag))
                cnt_val = dut.u_l3_cache.data0_arr[cnt_idx];
            else if (dut.u_l3_cache.valid1_q[cnt_idx] && (dut.u_l3_cache.tag1_arr[cnt_idx] == cnt_tag))
                cnt_val = dut.u_l3_cache.data1_arr[cnt_idx];
            else
                cnt_val = mem[448];
            if (cnt_val !== 32'd15) begin
                $display("FAIL tb_apu_stress: worker AMO counter=%0d exp=15", cnt_val);
                $fatal(1);
            end
        end
        $display("PASS tb_apu_stress (4-core AMO=15/15 + GPU FMA=8/8, L2 h=%0d m=%0d | L3 h=%0d m=%0d wb=%0d, bp_stalls=%0d, UART=\"APU\")",
                 l2_hit_cnt, l2_miss_cnt, l3_hit_cnt, l3_miss_cnt, l3_wb_cnt, bp_stalls);
        $finish;
    end
endmodule
