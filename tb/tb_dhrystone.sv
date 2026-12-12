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

    // Passive instruction/cycle window profiling
    logic        win_active, win_done;
    logic [2:0]  prev_state;
    logic [31:0] cur_instr;
    logic [63:0] cur_cyc;
    logic [63:0] win_cycles, win_insns;
    logic [63:0] cnt_alu, cnt_branch, cnt_jump, cnt_load, cnt_store, cnt_mul, cnt_div, cnt_other;
    logic [63:0] cyc_alu, cyc_branch, cyc_jump, cyc_load, cyc_store, cyc_mul, cyc_div, cyc_other;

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

    task automatic record_insn(input logic [31:0] insn, input logic [63:0] cycles);
        logic [6:0] op;
        logic [2:0] f3;
        logic [6:0] f7;
        begin
            op = insn[6:0];
            f3 = insn[14:12];
            f7 = insn[31:25];
            win_insns = win_insns + 64'd1;
            case (op)
                7'b0110111, 7'b0010111, 7'b0010011: begin
                    cnt_alu = cnt_alu + 64'd1;
                    cyc_alu = cyc_alu + cycles;
                end
                7'b0110011: begin
                    if (f7 == 7'b0000001) begin
                        if (!f3[2]) begin
                            cnt_mul = cnt_mul + 64'd1;
                            cyc_mul = cyc_mul + cycles;
                        end else begin
                            cnt_div = cnt_div + 64'd1;
                            cyc_div = cyc_div + cycles;
                        end
                    end else begin
                        cnt_alu = cnt_alu + 64'd1;
                        cyc_alu = cyc_alu + cycles;
                    end
                end
                7'b1100011: begin
                    cnt_branch = cnt_branch + 64'd1;
                    cyc_branch = cyc_branch + cycles;
                end
                7'b1101111, 7'b1100111: begin
                    cnt_jump = cnt_jump + 64'd1;
                    cyc_jump = cyc_jump + cycles;
                end
                7'b0000011: begin
                    cnt_load = cnt_load + 64'd1;
                    cyc_load = cyc_load + cycles;
                end
                7'b0100011: begin
                    cnt_store = cnt_store + 64'd1;
                    cyc_store = cyc_store + cycles;
                end
                default: begin
                    cnt_other = cnt_other + 64'd1;
                    cyc_other = cyc_other + cycles;
                end
            endcase
        end
    endtask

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
            prev_state <= 3'd0;
            cur_instr <= 32'd0;
            cur_cyc <= 64'd0;
            win_cycles <= 64'd0;
            win_insns <= 64'd0;
            cnt_alu <= 0; cnt_branch <= 0; cnt_jump <= 0; cnt_load <= 0;
            cnt_store <= 0; cnt_mul <= 0; cnt_div <= 0; cnt_other <= 0;
            cyc_alu <= 0; cyc_branch <= 0; cyc_jump <= 0; cyc_load <= 0;
            cyc_store <= 0; cyc_mul <= 0; cyc_div <= 0; cyc_other <= 0;
        end else if (!done_flag) begin
            total_cycles <= total_cycles + 1;
            prev_state <= dut.u_core.state;

            // Passive cycle/instruction window attribution
            if (dut.u_core.state == 3'd2) begin
                cur_instr <= dut.u_core.instr;
            end

            if (!win_active && !win_done) begin
                if (dut.u_core.state == 3'd0 && dut.u_core.pc == start_pc) begin
                    win_active <= 1'b1;
                    cur_cyc <= 64'd1;
                    win_cycles <= 64'd1;
                end
            end else if (win_active) begin
                if (dut.u_core.state == 3'd0 && prev_state != 3'd0) begin
                    record_insn(cur_instr, cur_cyc);
                    if (dut.u_core.pc == stop_pc) begin
                        win_active <= 1'b0;
                        win_done <= 1'b1;
                        cur_cyc <= 64'd0;
                    end else begin
                        cur_cyc <= 64'd1;
                        win_cycles <= win_cycles + 64'd1;
                    end
                end else begin
                    cur_cyc <= cur_cyc + 64'd1;
                    win_cycles <= win_cycles + 64'd1;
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
                            // Clear dcache copy of fromhost so CPU sees host response instead of stale 0
                            dut.u_dcache.valid_array[fromhost_addr[9:2]] <= 1'b0;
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

    task automatic print_class(input string name, input logic [63:0] cnt, input logic [63:0] cyc);
        begin
            if (cnt != 0)
                $display("CLASS %-12s count=%0d cycles=%0d avg_cpi=%0.4f", name, cnt, cyc, $itor(cyc) / $itor(cnt));
            else
                $display("CLASS %-12s count=0 cycles=0 avg_cpi=N/A", name);
        end
    endtask

    always @(negedge clk) begin
        if (rst_n && done_flag) begin
            if (done_kind == 2'd1) begin
                if (done_tohost_val == 32'd1) begin
                    $display("PASS %s tohost=0x%08h total_cycles=%0d", hex_path, done_tohost_val, total_cycles);
                    $display("DHRY_USER_TIME=%0d win_cycles=%0d win_insns=%0d win_cpi=%0.4f",
                             mem[user_time_addr[17:2]], win_cycles, win_insns,
                             (win_insns != 0) ? ($itor(win_cycles) / $itor(win_insns)) : 0.0);
                    print_class("ALU",         cnt_alu,    cyc_alu);
                    print_class("branch",      cnt_branch, cyc_branch);
                    print_class("jump",        cnt_jump,   cyc_jump);
                    print_class("branch+jump", cnt_branch + cnt_jump, cyc_branch + cyc_jump);
                    print_class("load",        cnt_load,   cyc_load);
                    print_class("store",       cnt_store,  cyc_store);
                    print_class("mul",         cnt_mul,    cyc_mul);
                    print_class("div",         cnt_div,    cyc_div);
                    print_class("other",       cnt_other,  cyc_other);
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
        if (!$value$plusargs("START_PC=%h", start_pc)) start_pc = 32'h0000_1524;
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
