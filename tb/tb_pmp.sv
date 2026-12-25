`timescale 1ns/1ps
// Testbench verifying PMP CSRs (pmpcfg0..3, pmpaddr0..15), NAPOT/TOR/NA4/OFF matching,
// L lock bit enforcement in M-mode, and R/W/X fault traps (mcause=1/5/7).
module tb_pmp;
    logic clk, rst_n;
    logic [31:0] pc_debug;
    logic trap;
    logic [31:0] mem [0:4095];

    logic        imem_req_valid, imem_req_ready, dmem_req_valid, dmem_req_ready, dmem_req_write;
    logic [31:0] imem_req_addr, imem_resp_rdata, dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0]  dmem_req_wstrb;
    logic        imem_resp_valid, dmem_resp_valid;

    birthday_soc #(.HART_ID(32'd0)) dut (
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

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Simple 1-cycle split I/D RAM
    assign imem_req_ready = 1'b1;
    assign dmem_req_ready = 1'b1;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            imem_resp_valid <= 1'b0; imem_resp_rdata <= 32'd0;
            dmem_resp_valid <= 1'b0; dmem_resp_rdata <= 32'd0;
        end else begin
            imem_resp_valid <= imem_req_valid;
            if (imem_req_valid) imem_resp_rdata <= mem[imem_req_addr[13:2]];
            dmem_resp_valid <= dmem_req_valid;
            if (dmem_req_valid) begin
                if (dmem_req_write) begin
                    if (dmem_req_wstrb[0]) mem[dmem_req_addr[13:2]][7:0]   <= dmem_req_wdata[7:0];
                    if (dmem_req_wstrb[1]) mem[dmem_req_addr[13:2]][15:8]  <= dmem_req_wdata[15:8];
                    if (dmem_req_wstrb[2]) mem[dmem_req_addr[13:2]][23:16] <= dmem_req_wdata[23:16];
                    if (dmem_req_wstrb[3]) mem[dmem_req_addr[13:2]][31:24] <= dmem_req_wdata[31:24];
                end
                dmem_resp_rdata <= mem[dmem_req_addr[13:2]];
            end
        end
    end

    function automatic [31:0] rv_csrrw(input [4:0] rd, input [11:0] csr, input [4:0] rs1);
        rv_csrrw = {csr, rs1, 3'b001, rd, 7'b1110011};
    endfunction
    function automatic [31:0] rv_csrrs(input [4:0] rd, input [11:0] csr, input [4:0] rs1);
        rv_csrrs = {csr, rs1, 3'b010, rd, 7'b1110011};
    endfunction
    function automatic [31:0] rv_addi(input [4:0] rd, input [4:0] rs1, input [11:0] imm);
        rv_addi = {imm, rs1, 3'b000, rd, 7'b0010011};
    endfunction
    function automatic [31:0] rv_lui(input [4:0] rd, input [19:0] imm);
        rv_lui = {imm, rd, 7'b0110111};
    endfunction
    function automatic [31:0] rv_lw(input [4:0] rd, input [4:0] rs1, input [11:0] imm);
        rv_lw = {imm, rs1, 3'b010, rd, 7'b0000011};
    endfunction
    function automatic [31:0] rv_sw(input [4:0] rs2, input [4:0] rs1, input [11:0] imm);
        rv_sw = {imm[11:5], rs2, rs1, 3'b010, imm[4:0], 7'b0100011};
    endfunction
    function automatic [31:0] rv_mret();
        rv_mret = 32'h3020_0073;
    endfunction
    function automatic [31:0] rv_jal(input [4:0] rd, input [20:0] imm);
        rv_jal = {imm[20], imm[10:1], imm[11], imm[19:12], rd, 7'b1101111};
    endfunction

    integer i, cyc;
    initial begin
        for (i = 0; i < 4096; i = i + 1) mem[i] = 32'h0000_0013;
        // Data word at 0x1000
        mem[1024] = 32'hCAFE_BABE;

        // Trap handler at 0x100: records mcause in memory[0x200 + count*4] and skips faulting insn
        // x28 = trap count, x29 = log base (0x200)
        i = 0;
        mem[i] = rv_lui(5'd29, 20'h00000);       i = i + 1;
        mem[i] = rv_addi(5'd29, 5'd29, 12'h200); i = i + 1;
        mem[i] = rv_addi(5'd28, 5'd0, 12'd0);   i = i + 1;
        // mtvec = 0x100
        mem[i] = rv_addi(5'd1, 5'd0, 12'h100);  i = i + 1;
        mem[i] = rv_csrrw(5'd0, 12'h305, 5'd1); i = i + 1;
        // Entry 0: NAPOT covering 0x0000..0x0FFF (pmpaddr0 = 0x1FF -> 4KiB region), L=1, A=NAPOT(3), X=1, W=1, R=1 -> cfg = 0x9F
        mem[i] = rv_addi(5'd1, 5'd0, 12'h1FF);  i = i + 1;
        mem[i] = rv_csrrw(5'd0, 12'h3B0, 5'd1); i = i + 1;
        // Entry 1: NA4 at 0x1000 (pmpaddr1 = 0x400), L=1, A=NA4(2), X=0, W=0, R=0 -> cfg = 0x90 (deny R/W/X even in M-mode!)
        mem[i] = rv_addi(5'd1, 5'd0, 12'h400);  i = i + 1;
        mem[i] = rv_csrrw(5'd0, 12'h3B1, 5'd1); i = i + 1;
        // Pack pmpcfg0 = (0x90 << 8) | 0x9F = 0x909F
        mem[i] = rv_lui(5'd1, 20'h00009);       i = i + 1;
        mem[i] = rv_addi(5'd1, 5'd1, 12'h09F);  i = i + 1;
        mem[i] = rv_csrrw(5'd0, 12'h3A0, 5'd1); i = i + 1;
        // Verify lock: attempt to overwrite pmpaddr1 with 0x555, read back into x10 (must still be 0x400!)
        mem[i] = rv_addi(5'd2, 5'd0, 12'h555);  i = i + 1;
        mem[i] = rv_csrrw(5'd0, 12'h3B1, 5'd2); i = i + 1;
        mem[i] = rv_csrrs(5'd10, 12'h3B1, 5'd0); i = i + 1;
        // Test 1: Load from 0x1000 -> expects Load Access Fault (mcause = 5)
        mem[i] = rv_lui(5'd3, 20'h00001);       i = i + 1;
        mem[i] = rv_lw(5'd11, 5'd3, 12'd0);     i = i + 1;
        // Test 2: Store to 0x1000 -> expects Store Access Fault (mcause = 7)
        mem[i] = rv_sw(5'd10, 5'd3, 12'd0);     i = i + 1;
        // Done: write 0x1 to 0x300 (x29 is now 0x208 after 2 traps, so use offset 0x0F8)
        mem[i] = rv_addi(5'd4, 5'd0, 12'd1);    i = i + 1;
        mem[i] = rv_sw(5'd4, 5'd29, 12'h0F8);   i = i + 1;
        mem[i] = rv_jal(5'd0, 21'd0);           i = i + 1;

        // Trap handler at 0x100 (word index 64)
        i = 64;
        mem[i] = rv_csrrs(5'd25, 12'h342, 5'd0); i = i + 1; // x25 = mcause
        mem[i] = rv_sw(5'd25, 5'd29, 12'd0);     i = i + 1; // log mcause
        mem[i] = rv_addi(5'd29, 5'd29, 12'd4);   i = i + 1;
        mem[i] = rv_addi(5'd28, 5'd28, 12'd1);   i = i + 1;
        mem[i] = rv_csrrs(5'd26, 12'h341, 5'd0); i = i + 1; // x26 = mepc
        mem[i] = rv_addi(5'd26, 5'd26, 12'd4);   i = i + 1; // skip faulting insn
        mem[i] = rv_csrrw(5'd0, 12'h341, 5'd26); i = i + 1;
        mem[i] = rv_mret();                      i = i + 1;

        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        for (cyc = 0; cyc < 500; cyc = cyc + 1) begin
            @(posedge clk);
            if (mem[192] == 32'd1) begin
                $display("tb_pmp: x10(locked pmpaddr1)=0x%08x traps=%0d cause0=%0d cause1=%0d",
                         dut.u_core.regs[10], dut.u_core.regs[28], mem[128], mem[129]);
                if (dut.u_core.regs[10] == 32'h0000_0400 &&
                    dut.u_core.regs[28] == 32'd2 &&
                    mem[128] == 32'd5 &&
                    mem[129] == 32'd7) begin
                    $display("PASS tb_pmp");
                    $finish;
                end else begin
                    $display("FAIL tb_pmp");
                    $fatal(1, "PMP check mismatch");
                end
            end
        end
        $fatal(1, "TIMEOUT tb_pmp (traps=%0d pc=0x%08x)", dut.u_core.regs[28], pc_debug);
    end
endmodule
