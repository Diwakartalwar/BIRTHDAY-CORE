`timescale 1ns/1ps
// Full unified-memory APU test with CPU + L2 + L3/APU-LLC + GPU + NPU:
//   Core 0 dispatches an INT8 dp4a dot product on the NPU (0x0400_xxxx),
//   waits for NPU done, then checks the result and prints "NPU" over UART.
module tb_apu_npu;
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
    logic        gpu_busy, gpu_done, npu_busy, npu_done, boost_active, sys_clk;
    logic [31:0] l2_hit_cnt, l2_miss_cnt, l3_hit_cnt, l3_miss_cnt, l3_wb_cnt;

    birthday_apu #(
        .NUM_CORES(4), .NUM_LANES(4), .L2_SETS(64), .L3_SETS(128)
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
        .npu_busy(npu_busy), .npu_done(npu_done),
        .boost_active(boost_active), .sys_clk(sys_clk),
        .l2_hit_cnt(l2_hit_cnt), .l2_miss_cnt(l2_miss_cnt),
        .l3_hit_cnt(l3_hit_cnt), .l3_miss_cnt(l3_miss_cnt), .l3_wb_cnt(l3_wb_cnt)
    );

    logic [31:0] mem [0:4095];
    assign mem_req_ready = 1'b1;
    logic pend;
    logic [31:0] pend_addr;
    integer i, k, cyc, tx_cnt;
    byte tx_buf [0:7];

    always_ff @(posedge sys_clk or negedge rst_n) begin
        if (!rst_n) begin
            pend <= 1'b0; mem_resp_valid <= 1'b0; mem_resp_err <= 1'b0; mem_resp_rdata <= 32'd0;
        end else begin
            mem_resp_valid <= 1'b0;
            if (mem_req_valid && mem_req_ready) begin
                pend <= 1'b1; pend_addr <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:14] == 18'd0)) begin
                    for (k = 0; k < 4; k = k + 1)
                        if (mem_req_wstrb[k])
                            mem[mem_req_addr[13:2]][k*8 +: 8] <= mem_req_wdata[k*8 +: 8];
                end
            end
            if (pend) begin
                mem_resp_valid <= 1'b1;
                mem_resp_rdata <= (pend_addr[31:14] == 18'd0) ? mem[pend_addr[13:2]] : 32'd0;
                pend <= 1'b0;
            end
        end
    end

    initial begin
        for (i = 0; i < 4096; i = i + 1) mem[i] = 32'h0000_0013;

        // Core 0 runs INT8 dot product on NPU @ 0x0400_0000; cores 1..3 spin
        i = 0;
        mem[i] = 32'hF140_22F3; i++; // csrr t0, mhartid
        mem[i] = 32'h0402_9E63; i++; // bnez t0, spin (+0x5C)
        mem[i] = 32'h0400_0337; i++; // lui t1, 0x04000 (NPU base)
        // cfg = OP_DOT(3) | DT_INT8(0) | ACT_NONE(0) = 3
        mem[i] = 32'h0030_0393; i++; // li t2, 3
        mem[i] = 32'h0073_2223; i++; // sw t2, 0x04(t1)
        mem[i] = 32'h4000_0393; i++; // li t2, 0x400 (A_ADDR)
        mem[i] = 32'h0073_2423; i++; // sw t2, 0x08(t1)
        mem[i] = 32'h5000_0393; i++; // li t2, 0x500 (B_ADDR)
        mem[i] = 32'h0073_2623; i++; // sw t2, 0x0C(t1)
        mem[i] = 32'h6000_0393; i++; // li t2, 0x600 (C_ADDR)
        mem[i] = 32'h0073_2823; i++; // sw t2, 0x10(t1)
        mem[i] = 32'h0010_0393; i++; // li t2, 1 (M=1 word = 4 int8)
        mem[i] = 32'h0073_2C23; i++; // sw t2, 0x18(t1)
        mem[i] = 32'h0073_2023; i++; // sw t2, 0x00(t1) (START!)
        // Poll NPU_CTRL bit 1 (done)
        mem[i] = 32'h0003_2383; i++; // lw t2, 0(t1)
        mem[i] = 32'h0023_F393; i++; // andi t2, t2, 2
        mem[i] = 32'hFE03_8CE3; i++; // beqz t2, -8
        // Read NPU_RESULT @ 0x24(t1), check == 30 -> print "NPU"
        mem[i] = 32'h0243_2403; i++; // lw s0, 0x24(t1)
        mem[i] = 32'h01E0_0493; i++; // li s1, 30
        mem[i] = 32'h0094_1A63; i++; // bne s0, s1, spin
        mem[i] = 32'h0200_C337; i++; // lui t1, 0x0200C (UART)
        mem[i] = 32'h04E0_0393; i++; // 'N'
        mem[i] = 32'h0073_2023; i++;
        mem[i] = 32'h0500_0393; i++; // 'P'
        mem[i] = 32'h0073_2023; i++;
        mem[i] = 32'h0550_0393; i++; // 'U'
        mem[i] = 32'h0073_2023; i++;
        mem[i] = 32'h0000_006F; i++; // spin

        // INT8 vectors: [1, 2, 3, 4] dot [1, 2, 3, 4] = 1+4+9+16 = 30
        mem[32'h400 >> 2] = 32'h0403_0201;
        mem[32'h500 >> 2] = 32'h0403_0201;

        tx_cnt = 0;
        repeat (5) @(posedge clk_base);
        rst_n = 1;

        for (cyc = 0; cyc < 3000; cyc = cyc + 1) begin
            @(posedge sys_clk);
            if (|trap) $fatal(1, "Unexpected trap=%b pc=%h", trap, pc_debug);
            if (uart_tx_valid[0]) begin
                tx_buf[tx_cnt] = uart_tx_data[7:0];
                tx_cnt = tx_cnt + 1;
            end
            if (npu_done && tx_cnt == 3) cyc = 3000;
        end

        if (!npu_done || tx_cnt != 3 || tx_buf[0] != "N" || tx_buf[1] != "P" || tx_buf[2] != "U") begin
            $display("FAIL tb_apu_npu: npu_done=%b tx_cnt=%0d uart=\"%c%c%c\"", npu_done, tx_cnt, tx_buf[0], tx_buf[1], tx_buf[2]);
            $fatal(1);
        end
        $display("PASS tb_apu_npu (4-core CPU + L2 + L3/LLC + GPU + NPU INT8 dp4a=30, UART=\"NPU\", L2 h=%0d m=%0d | L3 h=%0d m=%0d)",
                 l2_hit_cnt, l2_miss_cnt, l3_hit_cnt, l3_miss_cnt);
        $finish;
    end
endmodule
