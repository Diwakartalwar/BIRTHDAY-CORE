`timescale 1ns/1ps
module tb_multicore;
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

    logic [NUM_CORES-1:0]      irq_timer;
    logic [NUM_CORES-1:0]      irq_soft;
    logic [NUM_CORES-1:0]      irq_ext;
    logic [NUM_CORES*32-1:0]   pc_debug;
    logic [NUM_CORES-1:0]      trap;

    // 4 KiB shared RAM (1024 words: 0x0000_0000 .. 0x0000_0FFF)
    logic [31:0] mem [0:1023];
    logic        mem_pending;
    logic        mem_pending_write;
    logic [31:0] mem_pending_addr;
    integer      cycles;
    integer      j;
    integer      k;
    integer      done_count;
    logic [31:0] exp_sum;
    logic [31:0] exp_done;
    logic [31:0] got_sum;
    logic [31:0] got_done;
    integer      bp_stall_cycles;
    integer      xbar_grants;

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

    // Periodic backpressure on the shared memory slave port
    assign mem_req_ready = !mem_pending && (cycles[1:0] != 2'b11);
    assign mem_resp_err  = 1'b0;

    always_ff @(posedge clk) begin
        mem_resp_valid <= 1'b0;

        if (!rst_n) begin
            cycles            <= 0;
            mem_pending       <= 1'b0;
            mem_pending_write <= 1'b0;
            mem_pending_addr  <= 32'd0;
            mem_resp_rdata    <= 32'd0;
            bp_stall_cycles   <= 0;
            xbar_grants       <= 0;
        end else begin
            cycles <= cycles + 1;

            if (mem_req_valid && !mem_req_ready)
                bp_stall_cycles <= bp_stall_cycles + 1;

            if (mem_req_valid && mem_req_ready) begin
                xbar_grants       <= xbar_grants + 1;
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
                $display("FAIL tb_multicore: trap asserted mask=%b cycle=%0d", trap, cycles);
                $fatal(1, "Unexpected core trap");
            end

            done_count = 0;
            for (k = 0; k < NUM_CORES; k = k + 1) begin
                if (mem[(32'h0000_0500 >> 2) + k] == (32'hCAFE_0000 | k))
                    done_count = done_count + 1;
            end

            if (done_count == NUM_CORES) begin
                for (k = 0; k < NUM_CORES; k = k + 1) begin
                    exp_sum  = 32'd36 + (k * 32'd80);
                    exp_done = 32'hCAFE_0000 | k;
                    got_sum  = mem[(32'h0000_0400 >> 2) + k];
                    got_done = mem[(32'h0000_0500 >> 2) + k];
                    if (got_sum !== exp_sum || got_done !== exp_done) begin
                        $display("FAIL tb_multicore: core %0d got sum=0x%08h (exp 0x%08h) done=0x%08h",
                                 k, got_sum, exp_sum, got_done);
                        $fatal(1, "Core result mismatch");
                    end
                    $display("CORE %0d OK: sum=%0d (0x%08h) done=0x%08h pc=0x%08h",
                             k, got_sum, got_sum, got_done, pc_debug[k*32 +: 32]);
                end
                if (bp_stall_cycles == 0)
                    $fatal(1, "Expected shared-memory backpressure stalls to occur");
                $display("PASS tb_multicore (%0d cores, %0d cycles, %0d xbar grants, %0d bp stalls)",
                         NUM_CORES, cycles, xbar_grants, bp_stall_cycles);
                $finish;
            end

            if (cycles >= 10000) begin
                $display("TIMEOUT tb_multicore: done_count=%0d/%0d cycles=%0d", done_count, NUM_CORES, cycles);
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

        // Shared SMP program (same binary executed by all 4 cores, distinguished by mhartid)
        // Assembled from:
        //   csrrs x5, mhartid, x0
        //   slli  x6, x5, 2
        //   addi  x7, x6, 0x400
        //   addi  x28, x0, 10
        //   mul   x29, x5, x28
        //   addi  x30, x0, 0
        //   addi  x31, x0, 1
        //   addi  x10, x0, 9
        // loop:
        //   add   x11, x31, x29
        //   add   x30, x30, x11
        //   addi  x31, x31, 1
        //   blt   x31, x10, loop
        //   sw    x30, 0(x7)
        //   lw    x12, 0(x7)
        //   bne   x12, x30, fail
        //   lui   x13, 0xCAFE0
        //   or    x13, x13, x5
        //   addi  x14, x6, 0x500
        //   sw    x13, 0(x14)
        // done:
        //   jal   x0, done
        // fail:
        //   ebreak
        mem[0]  = 32'hf14022f3;
        mem[1]  = 32'h00229313;
        mem[2]  = 32'h40030393;
        mem[3]  = 32'h00a00e13;
        mem[4]  = 32'h03c28eb3;
        mem[5]  = 32'h00000f13;
        mem[6]  = 32'h00100f93;
        mem[7]  = 32'h00900513;
        mem[8]  = 32'h01df85b3;
        mem[9]  = 32'h00bf0f33;
        mem[10] = 32'h001f8f93;
        mem[11] = 32'hfeafcae3;
        mem[12] = 32'h01e3a023;
        mem[13] = 32'h0003a603;
        mem[14] = 32'h01e61c63;
        mem[15] = 32'hcafe06b7;
        mem[16] = 32'h0056e6b3;
        mem[17] = 32'h50030713;
        mem[18] = 32'h00d72023;
        mem[19] = 32'h0000006f;
        mem[20] = 32'h00100073;

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
