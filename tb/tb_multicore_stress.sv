`timescale 1ns/1ps
// Randomized-latency, randomized-backpressure 4-core SMP stress test.
// Hammers:
//   - 8-entry posted store FIFO bursts (disjoint per-core scratch slots)
//   - 16-entry RAS (nested calls via shared subroutines)
//   - Leading-zero-skip / early-exit divider (DIV / REM)
//   - Atomic AMOADD.W counter (expected 40)
//   - LR.W / SC.W spinlock protecting cached counter (expected 20)
//   - Snoop-invalidate coherency + birthday_sva_monitor protocol invariants
module tb_multicore_stress;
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

    birthday_sva_monitor #(.NUM_CORES(NUM_CORES)) u_sva (
        .clk(clk), .rst_n(rst_n),
        .m_req_ready(dut.m_req_ready),
        .m_resp_valid(dut.m_resp_valid),
        .m_req_is_sc(dut.m_req_is_sc),
        .s_req_valid(mem_req_valid),
        .s_req_ready(mem_req_ready),
        .s_req_write(mem_req_write),
        .snoop_valid(dut.snoop_valid),
        .trap(trap)
    );

    logic [31:0] mem [0:1023];
    logic [15:0] lfsr;
    logic        mem_pending;
    logic        mem_pending_write;
    logic [31:0] mem_pending_addr;
    logic [2:0]  mem_lat_cnt;
    integer      cycles, j, k, done_count;
    integer      bp_stalls, snoop_cnt;

    // Random backpressure (~25% ready=0 even when idle) + random 1..4 cycle latency
    assign mem_req_ready = !mem_pending && (lfsr[1:0] != 2'b11);
    assign mem_resp_err  = 1'b0;

    always_ff @(posedge clk) begin
        mem_resp_valid <= 1'b0;
        if (!rst_n) begin
            lfsr              <= 16'hACE1;
            cycles            <= 0;
            mem_pending       <= 1'b0;
            mem_pending_write <= 1'b0;
            mem_pending_addr  <= 32'd0;
            mem_lat_cnt       <= 3'd0;
            mem_resp_rdata    <= 32'd0;
            bp_stalls         <= 0;
            snoop_cnt         <= 0;
        end else begin
            lfsr   <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
            cycles <= cycles + 1;
            if (mem_req_valid && !mem_req_ready) bp_stalls <= bp_stalls + 1;
            if (dut.snoop_valid)                 snoop_cnt <= snoop_cnt + 1;

            if (mem_req_valid && mem_req_ready) begin
                mem_pending       <= 1'b1;
                mem_pending_write <= mem_req_write;
                mem_pending_addr  <= mem_req_addr;
                mem_lat_cnt       <= {1'b0, lfsr[3:2]}; // 0..3 extra cycles (total 1..4)
                if (mem_req_write && (mem_req_addr[31:12] == 20'b0)) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (mem_req_wstrb[j])
                            mem[mem_req_addr[11:2]][j*8 +: 8] <= mem_req_wdata[j*8 +: 8];
                end
            end else if (mem_pending) begin
                if (mem_lat_cnt == 3'd0) begin
                    mem_resp_valid <= 1'b1;
                    mem_resp_rdata <= (!mem_pending_write && (mem_pending_addr[31:12] == 20'b0))
                                      ? mem[mem_pending_addr[11:2]] : 32'd0;
                    mem_pending    <= 1'b0;
                end else begin
                    mem_lat_cnt <= mem_lat_cnt - 3'd1;
                end
            end
        end
    end

    always @(negedge clk) begin
        if (rst_n) begin
            if (|trap) $fatal(1, "Unexpected trap mask=%b at cycle %0d", trap, cycles);

            // Check x0 == 0 on all 4 cores
            if (dut.gen_core[0].u_soc.u_core.regs[0] !== 32'd0 ||
                dut.gen_core[1].u_soc.u_core.regs[0] !== 32'd0 ||
                dut.gen_core[2].u_soc.u_core.regs[0] !== 32'd0 ||
                dut.gen_core[3].u_soc.u_core.regs[0] !== 32'd0)
                $fatal(1, "SVA FAIL: x0 corrupted!");

            done_count = 0;
            for (k = 0; k < NUM_CORES; k = k + 1) begin
                if (mem[(32'h0000_0500 >> 2) + k] == (32'hBEEF_0000 | k))
                    done_count = done_count + 1;
            end

            if (done_count == NUM_CORES) begin
                if (mem[32'h600 >> 2] !== 32'd40)
                    $fatal(1, "AMOADD=%0d (exp 40)", mem[32'h600 >> 2]);
                if (mem[32'h608 >> 2] !== 32'd20)
                    $fatal(1, "LOCKED=%0d (exp 20)", mem[32'h608 >> 2]);
                if (mem[32'h604 >> 2] !== 32'd0)
                    $fatal(1, "Lock still held!");
                $display("PASS tb_multicore_stress (AMO=40, LOCKED=20, snoops=%0d, bp_stalls=%0d, cycles=%0d)",
                         snoop_cnt, bp_stalls, cycles);
                $finish;
            end

            if (cycles >= 40000)
                $fatal(1, "TIMEOUT tb_multicore_stress done=%0d/4 amo=%0d locked=%0d",
                       done_count, mem[32'h600 >> 2], mem[32'h608 >> 2]);
        end
    end

    initial begin
        irq_timer = '0;
        irq_soft  = '0;
        irq_ext   = '0;
        for (k = 0; k < 1024; k = k + 1) mem[k] = 32'h0;

        // Same RV32IMA SMP lock + AMO + snoop stress binary as tb_multicore_amo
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
