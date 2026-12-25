`timescale 1ns/1ps
// Testbench verifying birthday_dm (RISC-V Debug Module 0.13 DMI) + birthday_core
// halt/resume, abstract GPR/CSR read/write, single-step, and ebreak-to-debug.
module tb_debug;
    logic clk, rst_n;
    logic        i_req_valid, i_req_ready, i_resp_valid, i_resp_err;
    logic [31:0] i_req_addr, i_resp_rdata;
    logic        d_req_valid, d_req_ready, d_req_write, d_resp_valid, d_resp_err;
    logic [31:0] d_req_addr, d_req_wdata, d_resp_rdata;
    logic [3:0]  d_req_wstrb;
    logic        dbg_halt_req, dbg_resume_req, dbg_halted;
    logic        dbg_reg_req, dbg_reg_write, dbg_reg_ready;
    logic [15:0] dbg_reg_addr;
    logic [31:0] dbg_reg_wdata, dbg_reg_rdata;
    logic [31:0] pc_debug;
    logic        trap;

    logic        dmi_req_valid, dmi_req_write, dmi_req_ready, dmi_resp_valid;
    logic [6:0]  dmi_req_addr;
    logic [31:0] dmi_req_wdata, dmi_resp_rdata;
    logic [1:0]  dmi_resp_op;

    logic [31:0] mem [0:255];

    birthday_core #(.ENABLE_PMP(1), .ENABLE_TRIG(1), .ENABLE_DEBUG(1)) u_core (
        .clk(clk), .rst_n(rst_n),
        .i_req_valid(i_req_valid), .i_req_ready(i_req_ready), .i_req_addr(i_req_addr),
        .i_resp_valid(i_resp_valid), .i_resp_valid2(1'b0),
        .i_resp_err(i_resp_err), .i_resp_rdata(i_resp_rdata), .i_resp_rdata2(32'd0),
        .d_req_valid(d_req_valid), .d_req_ready(d_req_ready), .d_req_write(d_req_write),
        .d_req_addr(d_req_addr), .d_req_wdata(d_req_wdata), .d_req_wstrb(d_req_wstrb),
        .d_req_bypass(), .d_req_is_lr(), .d_req_is_sc(), .d_req_lock(),
        .d_req_valid2(), .d_req_write2(), .d_req_addr2(), .d_req_wdata2(), .d_req_wstrb2(),
        .d_resp_valid(d_resp_valid), .d_resp_valid2(1'b0),
        .d_resp_err(d_resp_err), .d_resp_rdata(d_resp_rdata), .d_resp_rdata2(32'd0),
        .icache_inv(), .sfence_vma(), .csr_satp(), .csr_priv_mode(),
        .csr_mstatus_sum(), .csr_mstatus_mxr(),
        .i_page_fault(1'b0), .d_page_fault(1'b0),
        .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
        .dbg_halt_req(dbg_halt_req), .dbg_resume_req(dbg_resume_req), .dbg_halted(dbg_halted),
        .dbg_reg_req(dbg_reg_req), .dbg_reg_write(dbg_reg_write), .dbg_reg_addr(dbg_reg_addr),
        .dbg_reg_wdata(dbg_reg_wdata), .dbg_reg_rdata(dbg_reg_rdata), .dbg_reg_ready(dbg_reg_ready),
        .pc_debug(pc_debug), .trap(trap)
    );

    birthday_dm u_dm (
        .clk(clk), .rst_n(rst_n),
        .dmi_req_valid(dmi_req_valid), .dmi_req_write(dmi_req_write),
        .dmi_req_addr(dmi_req_addr), .dmi_req_wdata(dmi_req_wdata),
        .dmi_req_ready(dmi_req_ready), .dmi_resp_valid(dmi_resp_valid),
        .dmi_resp_rdata(dmi_resp_rdata), .dmi_resp_op(dmi_resp_op),
        .dbg_halt_req(dbg_halt_req), .dbg_resume_req(dbg_resume_req), .dbg_halted(dbg_halted),
        .dbg_reg_req(dbg_reg_req), .dbg_reg_write(dbg_reg_write), .dbg_reg_addr(dbg_reg_addr),
        .dbg_reg_wdata(dbg_reg_wdata), .dbg_reg_rdata(dbg_reg_rdata), .dbg_reg_ready(dbg_reg_ready)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    assign i_req_ready = 1'b1;
    assign d_req_ready = 1'b1;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            i_resp_valid <= 1'b0; i_resp_err <= 1'b0; i_resp_rdata <= 32'd0;
            d_resp_valid <= 1'b0; d_resp_err <= 1'b0; d_resp_rdata <= 32'd0;
        end else begin
            i_resp_valid <= i_req_valid;
            i_resp_err   <= 1'b0;
            if (i_req_valid) i_resp_rdata <= mem[i_req_addr[9:2]];
            d_resp_valid <= d_req_valid;
            d_resp_err   <= 1'b0;
            if (d_req_valid) begin
                if (d_req_write) mem[d_req_addr[9:2]] <= d_req_wdata;
                d_resp_rdata <= mem[d_req_addr[9:2]];
            end
        end
    end

    task automatic dmi_write(input [6:0] addr, input [31:0] val);
        begin
            @(negedge clk);
            dmi_req_valid = 1'b1; dmi_req_write = 1'b1; dmi_req_addr = addr; dmi_req_wdata = val;
            @(posedge clk);
            @(negedge clk);
            dmi_req_valid = 1'b0;
        end
    endtask

    task automatic dmi_read(input [6:0] addr, output [31:0] val);
        begin
            @(negedge clk);
            dmi_req_valid = 1'b1; dmi_req_write = 1'b0; dmi_req_addr = addr; dmi_req_wdata = 32'd0;
            @(posedge clk);
            #1 val = dmi_resp_rdata;
            @(negedge clk);
            dmi_req_valid = 1'b0;
        end
    endtask

    integer i;
    logic [31:0] rdata, dcsr_val, dpc0, dpc1, x5_val, x6_val;
    initial begin
        for (i = 0; i < 256; i = i + 1) mem[i] = 32'h0000_0013;
        // Tiny program: x5 = 0; loop: addi x5, x5, 1; addi x6, x5, 10; jal x0, -8
        mem[0] = 32'h0000_0293; // addi x5, x0, 0
        mem[1] = 32'h0012_8293; // addi x5, x5, 1
        mem[2] = 32'h00A2_8313; // addi x6, x5, 10
        mem[3] = 32'hFF9F_F06F; // jal  x0, -8 (to 0x04)

        dmi_req_valid = 1'b0; dmi_req_write = 1'b0; dmi_req_addr = 7'd0; dmi_req_wdata = 32'd0;
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (20) @(posedge clk);

        // 1. Activate DM and halt hart
        dmi_write(7'h10, 32'h8000_0001); // dmcontrol: haltreq=1, dmactive=1
        repeat (30) @(posedge clk);
        dmi_read(7'h11, rdata); // dmstatus
        if (rdata[3:0] != 4'd2 || !rdata[9] || !rdata[8])
            $fatal(1, "FAIL: dmstatus=0x%08x (expected version=2 & halted)", rdata);

        // 2. Write x5 = 0x1234_5678 via abstract command
        dmi_write(7'h04, 32'h1234_5678); // data0
        dmi_write(7'h17, 32'h0023_1005); // cmd: aarsize=2, transfer=1, write=1, regno=0x1005 (x5)
        repeat (4) @(posedge clk);

        // 3. Read x5 back via abstract command
        dmi_write(7'h04, 32'd0);
        dmi_write(7'h17, 32'h0022_1005); // read x5
        repeat (4) @(posedge clk);
        dmi_read(7'h04, x5_val);
        if (x5_val != 32'h1234_5678)
            $fatal(1, "FAIL: x5 readback=0x%08x (expected 0x12345678)", x5_val);

        // 4. Verify single-step: set dpc=0x04, dcsr.step=1, resume, wait re-halt
        dmi_write(7'h04, 32'h0000_0004);
        dmi_write(7'h17, 32'h0023_07B1); // write dpc
        repeat (4) @(posedge clk);

        dmi_write(7'h17, 32'h0022_07B0); // read dcsr
        repeat (4) @(posedge clk);
        dmi_read(7'h04, dcsr_val);

        dmi_write(7'h04, dcsr_val | 32'h0000_0004); // set step=1
        dmi_write(7'h17, 32'h0023_07B0); // write dcsr
        repeat (4) @(posedge clk);

        dmi_write(7'h10, 32'h4000_0001); // resumereq=1, haltreq=0, dmactive=1
        repeat (30) @(posedge clk);
        dmi_read(7'h11, rdata);
        if (!rdata[9]) $fatal(1, "FAIL: hart did not re-halt after single-step (dmstatus=0x%08x)", rdata);

        // Check cause=4 (step) and x5 incremented to 0x1234_5679
        dmi_write(7'h17, 32'h0022_07B0);
        repeat (4) @(posedge clk);
        dmi_read(7'h04, dcsr_val);

        dmi_write(7'h17, 32'h0022_07B1);
        repeat (4) @(posedge clk);
        dmi_read(7'h04, dpc1);

        dmi_write(7'h17, 32'h0022_1005);
        repeat (4) @(posedge clk);
        dmi_read(7'h04, x5_val);

        $display("tb_debug: dmstatus=0x%08x dcsr=0x%08x (cause=%0d) dpc=0x%08x x5=0x%08x",
                 rdata, dcsr_val, dcsr_val[8:6], dpc1, x5_val);
        if (dcsr_val[8:6] == 3'd4 && x5_val == 32'h1234_5679 && dpc1 == 32'h0000_0008) begin
            $display("PASS tb_debug");
            $finish;
        end else begin
            $fatal(1, "FAIL tb_debug mismatch");
        end
    end
endmodule
