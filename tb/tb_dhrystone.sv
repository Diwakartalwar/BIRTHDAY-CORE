`timescale 1ns/1ps
module tb_dhrystone;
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

    // 256 KiB backing RAM (65536 words: 0x0000_0000 .. 0x0003_FFFF)
    logic [31:0] mem [0:65535];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;

    string hex_path;
    logic [31:0] tohost_addr;
    logic [31:0] fromhost_addr;
    logic [31:0] start_pc;
    logic [31:0] stop_pc;
    logic [31:0] user_time_addr;
    integer max_cycles;
    integer total_cycles;
    integer j;
    logic done_flag;
    logic [1:0] done_kind; // 1=tohost, 2=trap, 3=timeout
    logic [31:0] done_tohost_val;

    // Exact cycle-cause attribution inside [0x1520 EX .. 0x16ac EX)
    localparam logic [2:0] B_NONE      = 3'd0;
    localparam logic [2:0] B_ICACHE    = 3'd1;
    localparam logic [2:0] B_LOAD_USE  = 3'd2;
    localparam logic [2:0] B_BR_FLUSH  = 3'd3;
    localparam logic [2:0] B_CSR_DRAIN = 3'd4;

    logic        win_active, win_done;
    logic [2:0]  id_bubble_q, ex_bubble_q, mem_bubble_q;
    logic [63:0] win_cycles;
    logic [63:0] cyc_retire, cyc_icache, cyc_dload, cyc_store, cyc_load_use;
    logic [63:0] cyc_br_flush, cyc_muldiv, cyc_csr_drain, cyc_other;
    logic [63:0] ic_hits, ic_misses, dc_rd_hits, dc_rd_misses, dc_wr_hits, dc_wr_misses;

    logic [31:0] htif_ptr, htif_which, htif_arg1;
    logic [7:0]  htif_ch;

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

    always @(posedge clk) begin
        imem_resp_valid <= 1'b0;
        dmem_resp_valid <= 1'b0;

        if (!rst_n) begin
            total_cycles <= 0;
            done_flag <= 1'b0;
            done_kind <= 2'd0;
            done_tohost_val <= 32'd0;
            imem_pending <= 1'b0;
            dmem_pending <= 1'b0;
            win_active <= 1'b0;
            win_done <= 1'b0;
            id_bubble_q <= B_NONE;
            ex_bubble_q <= B_NONE;
            mem_bubble_q <= B_NONE;
            win_cycles <= 64'd0;
            cyc_retire <= 0; cyc_icache <= 0; cyc_dload <= 0; cyc_store <= 0;
            cyc_load_use <= 0; cyc_br_flush <= 0; cyc_muldiv <= 0; cyc_csr_drain <= 0; cyc_other <= 0;
            ic_hits <= 0; ic_misses <= 0;
            dc_rd_hits <= 0; dc_rd_misses <= 0; dc_wr_hits <= 0; dc_wr_misses <= 0;
        end else if (!done_flag) begin
            total_cycles <= total_cycles + 1;

            // Track bubble provenance through IF -> ID -> EX -> MEM
            if (dut.u_core.ex_redirect_now) begin
                ex_bubble_q <= dut.u_core.ex_is_serial ? B_CSR_DRAIN : B_BR_FLUSH;
                id_bubble_q <= dut.u_core.ex_is_serial ? B_CSR_DRAIN : B_BR_FLUSH;
            end else begin
                if (!dut.u_core.stall_mem && !dut.u_core.stall_ex) begin
                    if (dut.u_core.load_use_stall)
                        ex_bubble_q <= B_LOAD_USE;
                    else if (dut.u_core.serial_drain_stall)
                        ex_bubble_q <= B_CSR_DRAIN;
                    else if (!dut.u_core.id_valid)
                        ex_bubble_q <= id_bubble_q;
                    else
                        ex_bubble_q <= B_NONE;
                end
                if (!dut.u_core.stall_id) begin
                    if (dut.u_core.if_skid_valid || (dut.u_core.if_outstanding && dut.u_core.i_resp_valid && !dut.u_core.if_req_poison_q))
                        id_bubble_q <= B_NONE;
                    else if ((dut.u_core.if_outstanding && !dut.u_core.i_resp_valid) || dut.u_core.if_req_poison_q || !dut.u_core.i_req_ready)
                        id_bubble_q <= B_ICACHE;
                end
            end

            if (!dut.u_core.stall_mem && !dut.u_core.stall_ex && !dut.u_core.ex_valid)
                mem_bubble_q <= ex_bubble_q;
            else if (!dut.u_core.stall_mem && !dut.u_core.stall_ex && dut.u_core.ex_valid)
                mem_bubble_q <= B_NONE;

            // Window gate: exact [Begin_Time mcycle read .. End_Time mcycle read)
            if (!win_active && !win_done) begin
                if (dut.u_core.ex_valid && (dut.u_core.ex_pc == start_pc) && !dut.u_core.stall_ex && !dut.u_core.stall_mem) begin
                    win_active <= 1'b1;
                end
            end
            if (win_active) begin
                if (dut.u_core.ex_valid && (dut.u_core.ex_pc == stop_pc) && !dut.u_core.stall_ex && !dut.u_core.stall_mem) begin
                    win_active <= 1'b0;
                    win_done   <= 1'b1;
                end

                // Cache hit/miss stats in LOOKUP state (state == 3'd1)
                if (dut.u_icache.state == 3'd1) begin
                    if (dut.u_icache.hit) ic_hits <= ic_hits + 64'd1;
                    else                  ic_misses <= ic_misses + 64'd1;
                end
                if (dut.u_dcache.state == 3'd1) begin
                    if (dut.u_dcache.write_q) begin
                        if (dut.u_dcache.hit) dc_wr_hits <= dc_wr_hits + 64'd1;
                        else                  dc_wr_misses <= dc_wr_misses + 64'd1;
                    end else begin
                        if (dut.u_dcache.hit) dc_rd_hits <= dc_rd_hits + 64'd1;
                        else                  dc_rd_misses <= dc_rd_misses + 64'd1;
                    end
                end

                // Mutually-exclusive cycle cause attribution (sum == win_cycles)
                win_cycles <= win_cycles + 64'd1;
                if (dut.u_core.mem_commit_ok) begin
                    cyc_retire <= cyc_retire + ((dut.u_core.mem1_valid && !dut.u_core.mem1_replay_now) ? 64'd2 : 64'd1);
                end else if (dut.u_core.stall_mem) begin
                    if (dut.u_core.mem_is_store)
                        cyc_store <= cyc_store + 64'd1;
                    else
                        cyc_dload <= cyc_dload + 64'd1;
                end else if (dut.u_core.ex_md_busy) begin
                    cyc_muldiv <= cyc_muldiv + 64'd1;
                end else if (!dut.u_core.mem_valid) begin
                    case (mem_bubble_q)
                        B_ICACHE:    cyc_icache    <= cyc_icache + 64'd1;
                        B_LOAD_USE:  cyc_load_use  <= cyc_load_use + 64'd1;
                        B_BR_FLUSH:  cyc_br_flush  <= cyc_br_flush + 64'd1;
                        B_CSR_DRAIN: cyc_csr_drain <= cyc_csr_drain + 64'd1;
                        default:     cyc_other     <= cyc_other + 64'd1;
                    endcase
                end else begin
                    cyc_other <= cyc_other + 64'd1;
                end
            end

            // Instruction memory responder
            if (imem_req_valid && imem_req_ready) begin
                imem_pending <= 1'b1;
                imem_pending_addr <= imem_req_addr;
            end
            if (imem_pending) begin
                imem_resp_valid <= 1'b1;
                imem_resp_rdata <= (imem_pending_addr[31:18] == 14'b0) ? mem[imem_pending_addr[17:2]] : 32'd0;
                imem_pending <= 1'b0;
            end

            // Data memory responder + HTIF host interface
            if (dmem_req_valid && dmem_req_ready) begin
                dmem_pending <= 1'b1;
                dmem_pending_addr <= dmem_req_addr;
                if (dmem_req_write) begin
                    if (dmem_req_addr[31:18] == 14'b0) begin
                        for (j = 0; j < 4; j = j + 1)
                            if (dmem_req_wstrb[j])
                                mem[dmem_req_addr[17:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                    end
                    if ((dmem_req_addr == tohost_addr) && (dmem_req_wdata != 32'd0)) begin
                        if (dmem_req_wdata[0] == 1'b1) begin
                            done_flag <= 1'b1;
                            done_kind <= 2'd1;
                            done_tohost_val <= dmem_req_wdata;
                        end else begin
                            htif_ptr   = dmem_req_wdata;
                            htif_which = mem[htif_ptr[17:2]];
                            htif_arg1  = mem[htif_ptr[17:2] + 4];
                            if (htif_which == 32'd64) begin
                                htif_ch = (mem[htif_arg1[17:2]] >> (htif_arg1[1:0] * 8)) & 8'hff;
                                $write("%c", htif_ch);
                            end
                            mem[fromhost_addr[17:2]] <= 32'd1;
                            if (fromhost_addr[2])
                                dut.u_dcache.valid_odd[fromhost_addr[11:3]]  <= 1'b0;
                            else
                                dut.u_dcache.valid_even[fromhost_addr[11:3]] <= 1'b0;
                        end
                    end
                end
            end
            if (dmem_pending) begin
                dmem_resp_valid <= 1'b1;
                dmem_resp_rdata <= (dmem_pending_addr[31:18] == 14'b0) ? mem[dmem_pending_addr[17:2]] : 32'd0;
                dmem_pending <= 1'b0;
            end

            if (trap) begin
                done_flag <= 1'b1;
                done_kind <= 2'd2;
            end

            if (total_cycles >= max_cycles) begin
                done_flag <= 1'b1;
                done_kind <= 2'd3;
            end
        end
    end

    task automatic print_row(input string name, input logic [63:0] cyc);
        begin
            $display("CAUSE %-18s cycles=%0d pct=%0.2f%%", name, cyc, (win_cycles != 0) ? (100.0 * $itor(cyc) / $itor(win_cycles)) : 0.0);
        end
    endtask

    always @(negedge clk) begin
        if (rst_n && done_flag) begin
            if (done_kind == 2'd1) begin
                if (done_tohost_val == 32'd1) begin
                    $display("PASS %s tohost=0x%08h total_cycles=%0d", hex_path, done_tohost_val, total_cycles);
                    $display("DHRY_USER_TIME=%0d win_cycles=%0d insns_retired=%0d cpi=%0.4f ipc=%0.4f",
                             mem[user_time_addr[17:2]], win_cycles, cyc_retire,
                             (cyc_retire != 0) ? ($itor(win_cycles) / $itor(cyc_retire)) : 0.0,
                             (win_cycles != 0) ? ($itor(cyc_retire) / $itor(win_cycles)) : 0.0);
                    print_row("retire",            cyc_retire);
                    print_row("I-cache stall",     cyc_icache);
                    print_row("D-cache load stall", cyc_dload);
                    print_row("store stall",       cyc_store);
                    print_row("load-use stall",    cyc_load_use);
                    print_row("branch/jump flush", cyc_br_flush);
                    print_row("mul/div stall",     cyc_muldiv);
                    print_row("CSR/fence drain",   cyc_csr_drain);
                    print_row("other",             cyc_other);
                    $display("ICACHE hits=%0d misses=%0d total=%0d hit_rate=%0.2f%%",
                             ic_hits, ic_misses, ic_hits + ic_misses,
                             ((ic_hits + ic_misses) != 0) ? (100.0 * $itor(ic_hits) / $itor(ic_hits + ic_misses)) : 0.0);
                    $display("DCACHE_RD hits=%0d misses=%0d total=%0d hit_rate=%0.2f%% | DCACHE_ALL hits=%0d total=%0d hit_rate=%0.2f%%",
                             dc_rd_hits, dc_rd_misses, dc_rd_hits + dc_rd_misses,
                             ((dc_rd_hits + dc_rd_misses) != 0) ? (100.0 * $itor(dc_rd_hits) / $itor(dc_rd_hits + dc_rd_misses)) : 0.0,
                             dc_rd_hits + dc_wr_hits, dc_rd_hits + dc_rd_misses + dc_wr_hits + dc_wr_misses,
                             ((dc_rd_hits + dc_rd_misses + dc_wr_hits + dc_wr_misses) != 0) ?
                             (100.0 * $itor(dc_rd_hits + dc_wr_hits) / $itor(dc_rd_hits + dc_rd_misses + dc_wr_hits + dc_wr_misses)) : 0.0);
                end else begin
                    $display("FAIL %s tohost=0x%08h exitcode=%0d pc=0x%08h cycles=%0d",
                             hex_path, done_tohost_val, (done_tohost_val >> 1), pc_debug, total_cycles);
                end
            end else if (done_kind == 2'd2) begin
                $display("HALT %s pc=0x%08h mcause=0x%08h cycles=%0d", hex_path, pc_debug, dut.u_core.mcause, total_cycles);
            end else if (done_kind == 2'd3) begin
                $display("TIMEOUT %s cycles=%0d pc=0x%08h mcause=0x%08h mepc=0x%08h mtval=0x%08h",
                         hex_path, total_cycles, pc_debug, dut.u_core.mcause, dut.u_core.mepc, dut.u_core.mtval);
            end
            $finish;
        end
    end

    initial begin
        integer k;
        if (!$value$plusargs("HEX=%s", hex_path)) hex_path = "tb/riscv_tests_build/dhrystone.hex";
        if (!$value$plusargs("TOHOST=%h", tohost_addr)) tohost_addr = 32'h0000_0300;
        if (!$value$plusargs("FROMHOST=%h", fromhost_addr)) fromhost_addr = 32'h0000_0308;
        if (!$value$plusargs("START_PC=%h", start_pc)) start_pc = 32'h0000_1520;
        if (!$value$plusargs("STOP_PC=%h", stop_pc)) stop_pc = 32'h0000_16ac;
        if (!$value$plusargs("USER_TIME=%h", user_time_addr)) user_time_addr = 32'h0000_2d18;
        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles)) max_cycles = 5000000;

        for (k = 0; k < 65536; k = k + 1)
            mem[k] = 32'h0000_0000;
        $readmemh(hex_path, mem);

        rst_n = 0;
        #25;
        rst_n = 1;
    end
endmodule
