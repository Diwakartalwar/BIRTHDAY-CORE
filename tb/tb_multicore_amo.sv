`timescale 1ns/1ps
// 4-core SMP stress test for RV32A (AMOADD.W, LR.W/SC.W) and D-cache
// write-invalidate snoop coherency.
//
// Each of the 4 cores:
//   1. Runs AMOADD.W on shared atomic counter [0x600] 10 times (expected total = 40).
//   2. Acquires a shared spinlock [0x604] using LR.W/SC.W, performs a non-atomic
//      cached read-modify-write on [0x608], and releases the lock 5 times
//      (expected total = 20).
//   3. Writes 0xBEEF0000 | mhartid to done[mhartid] at [0x500 + 4*mhartid].
module tb_multicore_amo;
    localparam integer NUM_CORES = 4;

    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic                      mem_req_valid;
    logic                      mem_req_ready;
    logic                      mem_req_write;
    logic [31:0]               mem_req_addr;
    logic [31:0]               mem_req_wdata;
    logic [3:0]                mem_req_wstrb;
    logic                      mem_resp_valid;
    logic                      mem_resp_err;
    logic [31:0]               mem_resp_rdata;

    logic [NUM_CORES-1:0]      irq_timer, irq_soft, irq_ext;
    logic [NUM_CORES*32-1:0]   pc_debug;
    logic [NUM_CORES-1:0]      trap;

    logic [31:0] mem [0:1023];
    logic        mem_pending;
    logic        mem_pending_write;
    logic [31:0] mem_pending_addr;
    integer      cycles, j, k, done_count;
    integer      snoop_count;

    birthday_multicore #(.NUM_CORES(NUM_CORES)) dut (
        .clk(clk), .rst_n(rst_n),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(mem_resp_err),
        .mem_resp_rdata(mem_resp_rdata),
        .irq_timer(irq_timer), .irq_soft(irq_soft), .irq_ext(irq_ext),
        .pc_debug(pc_debug), .trap(trap),
        .uart_tx_valid(), .uart_tx_data(),
        .boost_en(), .boost_active(1'b0)
    );

    assign mem_req_ready = !mem_pending;
    assign mem_resp_err  = 1'b0;

    always_ff @(posedge clk) begin
        mem_resp_valid <= 1'b0;
        if (!rst_n) begin
            cycles            <= 0;
            mem_pending       <= 1'b0;
            mem_pending_write <= 1'b0;
            mem_pending_addr  <= 32'd0;
            mem_resp_rdata    <= 32'd0;
            snoop_count       <= 0;
        end else begin
            cycles <= cycles + 1;
            if (dut.snoop_valid)
                snoop_count <= snoop_count + 1;

            if (mem_req_valid && mem_req_ready) begin
                mem_pending       <= 1'b1;
                mem_pending_write <= mem_req_write;
                mem_pending_addr  <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:12] == 20'b0)) begin
                    for (j = 0; j < 4; j = j + 1) begin
                        if (mem_req_wstrb[j])
                            mem[mem_req_addr[11:2]][j*8 +: 8] <= mem_req_wdata[j*8 +: 8];
                    end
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

    always @(negedge clk) begin
        if (rst_n) begin
            if (|trap) begin
                $display("FAIL tb_multicore_amo: trap mask=%b cycle=%0d", trap, cycles);
                $fatal(1, "Unexpected core trap");
            end

            done_count = 0;
            for (k = 0; k < NUM_CORES; k = k + 1) begin
                if (mem[(32'h0000_0500 >> 2) + k] == (32'hBEEF_0000 | k))
                    done_count = done_count + 1;
            end

            if (done_count == NUM_CORES) begin
                $display("AMOADD counter = %0d (expected 40)", mem[32'h600 >> 2]);
                $display("LOCKED counter = %0d (expected 20)", mem[32'h608 >> 2]);
                $display("Snoop broadcasts = %0d, cycles = %0d", snoop_count, cycles);
                if (mem[32'h600 >> 2] !== 32'd40)
                    $fatal(1, "AMOADD lost updates!");
                if (mem[32'h608 >> 2] !== 32'd20)
                    $fatal(1, "LR/SC lock or D-cache snoop coherency failed!");
                if (mem[32'h604 >> 2] !== 32'd0)
                    $fatal(1, "Lock not released cleanly!");
                $display("PASS tb_multicore_amo");
                $finish;
            end

            if (cycles >= 20000) begin
                $display("TIMEOUT tb_multicore_amo: done=%0d/%0d amo=%0d lock=%0d locked=%0d cycles=%0d",
                         done_count, NUM_CORES, mem[32'h600 >> 2], mem[32'h604 >> 2], mem[32'h608 >> 2], cycles);
                $fatal(1, "Simulation timed out");
            end
        end
    end

    initial begin
        irq_timer = '0;
        irq_soft  = '0;
        irq_ext   = '0;
        for (k = 0; k < 1024; k = k + 1)
            mem[k] = 32'h0000_0000;

        // Hand-verified RV32IMA SMP program:
        //   0x00: csrrs x5, mhartid, x0      (f14022f3)
        //   0x04: addi  x6, x0, 0x600        (60000313)  # &amo_cnt
        //   0x08: addi  x7, x0, 0x604        (60400393)  # &lock
        //   0x0c: addi  x8, x0, 0x608        (60800413)  # &locked_cnt
        //   0x10: addi  x9, x0, 10           (00a00493)  # amo iters
        //   0x14: addi  x10, x0, 1           (00100513)  # const 1
        // amo_loop:
        //   0x18: amoadd.w x11, x10, (x6)    (00a325af)
        //   0x1c: addi  x9, x9, -1           (fff48493)
        //   0x20: bne   x9, x0, amo_loop     (fe049ce3)
        //   0x24: addi  x9, x0, 5            (00500493)  # lock iters
        // lock_loop:
        // spin:
        //   0x28: lr.w  x11, (x7)            (1003a5af)
        //   0x2c: bne   x11, x0, spin        (fe059ee3)
        //   0x30: sc.w  x12, x10, (x7)       (18a3a62f)
        //   0x34: bne   x12, x0, spin        (fe061ae3)
        //   0x38: lw    x13, 0(x8)           (00042683)  # cached read!
        //   0x3c: addi  x13, x13, 1          (00168693)
        //   0x40: sw    x13, 0(x8)           (00d42023)  # write-through + snoop!
        //   0x44: sw    x0, 0(x7)            (0003a023)  # unlock!
        //   0x48: addi  x9, x9, -1           (fff48493)
        //   0x4c: bne   x9, x0, lock_loop    (fc049ee3)
        //   0x50: slli  x14, x5, 2           (00229713)
        //   0x54: addi  x14, x14, 0x500      (50070713)
        //   0x58: lui   x15, 0xbeef0         (beef07b7)
        //   0x5c: or    x15, x15, x5         (0057e7b3)
        //   0x60: sw    x15, 0(x14)          (00f72023)
        // done:
        //   0x64: jal   x0, done             (0000006f)
        mem[0]  = 32'hf14022f3;
        mem[1]  = 32'h60000313;
        mem[2]  = 32'h60400393;
        mem[3]  = 32'h60800413;
        mem[4]  = 32'h00a00493;
        mem[5]  = 32'h00100513;
        mem[6]  = 32'h00a325af;
        mem[7]  = 32'hfff48493;
        mem[8]  = 32'hfe049ce3;
        mem[9]  = 32'h00500493;
        mem[10] = 32'h1003a5af;
        mem[11] = 32'hfe059ee3;
        mem[12] = 32'h18a3a62f;
        mem[13] = 32'hfe061ae3;
        mem[14] = 32'h00042683;
        mem[15] = 32'h00168693;
        mem[16] = 32'h00d42023;
        mem[17] = 32'h0003a023;
        mem[18] = 32'hfff48493;
        mem[19] = 32'hfc049ee3;
        mem[20] = 32'h00229713;
        mem[21] = 32'h50070713;
        mem[22] = 32'hbeef07b7;
        mem[23] = 32'h0057e7b3;
        mem[24] = 32'h00f72023;
        mem[25] = 32'h0000006f;

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
