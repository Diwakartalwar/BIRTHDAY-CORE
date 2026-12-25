`timescale 1ns/1ps
// Tests Zba, Zbb, and Zbs bit-manipulation extensions on birthday_soc.
module tb_bitmanip;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic        imem_req_valid, imem_req_ready, imem_resp_valid, imem_resp_err;
    logic [31:0] imem_req_addr, imem_resp_rdata;
    logic        dmem_req_valid, dmem_req_ready, dmem_req_write, dmem_resp_valid, dmem_resp_err;
    logic        dmem_req_is_lr, dmem_req_is_sc, dmem_req_lock;
    logic [31:0] dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0]  dmem_req_wstrb;
    logic        uart_tx_valid, boost_en, trap;
    logic [7:0]  uart_tx_data;
    logic [31:0] pc_debug;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_err(imem_resp_err), .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_req_is_lr(dmem_req_is_lr), .dmem_req_is_sc(dmem_req_is_sc),
        .dmem_req_lock(dmem_req_lock), .dmem_resp_valid(dmem_resp_valid),
        .dmem_resp_err(dmem_resp_err), .dmem_resp_rdata(dmem_resp_rdata),
        .snoop_inv_valid(1'b0), .snoop_inv_addr(32'd0),
        .uart_tx_valid(uart_tx_valid), .uart_tx_data(uart_tx_data),
        .boost_en(boost_en), .boost_active(1'b0),
        .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
        .pc_debug(pc_debug), .trap(trap)
    );

    logic [31:0] mem [0:1023];
    logic ipend, dpend;
    logic [31:0] iaddr, daddr;
    assign imem_req_ready = 1'b1;
    assign dmem_req_ready = 1'b1;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ipend <= 0; dpend <= 0; imem_resp_valid <= 0; dmem_resp_valid <= 0;
            imem_resp_err <= 0; dmem_resp_err <= 0; imem_resp_rdata <= 0; dmem_resp_rdata <= 0;
        end else begin
            imem_resp_valid <= 0; dmem_resp_valid <= 0;
            if (imem_req_valid) begin ipend <= 1; iaddr <= imem_req_addr; end
            if (ipend) begin imem_resp_valid <= 1; imem_resp_rdata <= mem[iaddr[11:2]]; ipend <= 0; end
            if (dmem_req_valid) begin
                dpend <= 1; daddr <= dmem_req_addr;
                if (dmem_req_write) mem[dmem_req_addr[11:2]] <= dmem_req_wdata;
            end
            if (dpend) begin dmem_resp_valid <= 1; dmem_resp_rdata <= mem[daddr[11:2]]; dpend <= 0; end
        end
    end

    function automatic [31:0] r_op(input [6:0] f7, input [4:0] rs2, input [4:0] rs1, input [2:0] f3, input [4:0] rd);
        r_op = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction
    function automatic [31:0] i_op(input [6:0] f7, input [4:0] rs2, input [4:0] rs1, input [2:0] f3, input [4:0] rd);
        i_op = {f7, rs2, rs1, f3, rd, 7'b0010011};
    endfunction

    integer i, cyc, errs;
    initial begin
        for (i = 0; i < 1024; i = i + 1) mem[i] = 32'h0000_0013;
        i = 0;
        // x1 = 5, x2 = 10, x3 = 0x1234_0085
        mem[i] = 32'h0050_0093; i++; // li x1, 5
        mem[i] = 32'h00A0_0113; i++; // li x2, 10
        mem[i] = 32'h1234_01B7; i++; // lui x3, 0x12340
        mem[i] = 32'h0851_8193; i++; // addi x3, x3, 0x85
        mem[i] = 32'h2000_0F37; i++; // lui x30, 0x0 (use 0x800 base in x30)
        mem[i] = 32'h0000_0F37; i++;
        mem[i] = 32'h800F_0F13; i++; // addi x30, x0, 0x800 (Wait 0x800 sign-extends! Use 0x400)
        // Overwrite with clean x30 = 0x400
        mem[i-1] = 32'h4000_0F13;
        // Zba
        mem[i] = r_op(7'b0010000, 5'd2, 5'd1, 3'b010, 5'd4); i++; // SH1ADD: (5<<1)+10 = 20
        mem[i] = r_op(7'b0010000, 5'd2, 5'd1, 3'b100, 5'd5); i++; // SH2ADD: (5<<2)+10 = 30
        mem[i] = r_op(7'b0010000, 5'd2, 5'd1, 3'b110, 5'd6); i++; // SH3ADD: (5<<3)+10 = 50
        // Zbb
        mem[i] = i_op(7'b0110000, 5'd0, 5'd3, 3'b001, 5'd7); i++; // CLZ(0x12340085) = 3
        mem[i] = i_op(7'b0110000, 5'd1, 5'd2, 3'b001, 5'd8); i++; // CTZ(10) = 1
        mem[i] = i_op(7'b0110000, 5'd2, 5'd3, 3'b001, 5'd9); i++; // CPOP(0x12340085) = 8
        mem[i] = i_op(7'b0110000, 5'd4, 5'd3, 3'b001, 5'd10); i++; // SEXT.B(0x85) = 0xFFFFFF85
        mem[i] = r_op(7'b0000100, 5'd0, 5'd3, 3'b100, 5'd11); i++; // ZEXT.H(0x12340085) = 0x0085
        mem[i] = i_op(7'b0110100, 5'd24, 5'd3, 3'b101, 5'd12); i++; // REV8(0x12340085) = 0x85003412
        mem[i] = i_op(7'b0010100, 5'd7, 5'd3, 3'b101, 5'd13); i++; // ORC.B(0x12340085) = 0xFFFF00FF
        mem[i] = r_op(7'b0000101, 5'd2, 5'd1, 3'b110, 5'd14); i++; // MAX(5,10) = 10
        mem[i] = r_op(7'b0000101, 5'd2, 5'd1, 3'b100, 5'd15); i++; // MIN(5,10) = 5
        mem[i] = r_op(7'b0100000, 5'd1, 5'd2, 3'b111, 5'd16); i++; // ANDN(10,5) = 10
        mem[i] = i_op(7'b0110000, 5'd4, 5'd3, 3'b101, 5'd17); i++; // RORI(0x12340085,4) = 0x51234008
        // Zbs
        mem[i] = i_op(7'b0010100, 5'd3, 5'd1, 3'b001, 5'd18); i++; // BSETI(5,3) = 13
        mem[i] = i_op(7'b0100100, 5'd2, 5'd1, 3'b001, 5'd19); i++; // BCLRI(5,2) = 1
        mem[i] = i_op(7'b0110100, 5'd0, 5'd1, 3'b001, 5'd20); i++; // BINVI(5,0) = 4
        mem[i] = i_op(7'b0100100, 5'd2, 5'd1, 3'b101, 5'd21); i++; // BEXTI(5,2) = 1
        mem[i] = 32'h0000_006F; i++; // spin

        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (200) @(posedge clk);

        if (trap) $fatal(1, "Unexpected trap at pc=%08h", pc_debug);
        errs = 0;
        if (dut.u_core.regs[4]  !== 32'd20) begin $display("FAIL SH1ADD=%0d", dut.u_core.regs[4]); errs++; end
        if (dut.u_core.regs[5]  !== 32'd30) begin $display("FAIL SH2ADD=%0d", dut.u_core.regs[5]); errs++; end
        if (dut.u_core.regs[6]  !== 32'd50) begin $display("FAIL SH3ADD=%0d", dut.u_core.regs[6]); errs++; end
        if (dut.u_core.regs[7]  !== 32'd3)  begin $display("FAIL CLZ=%0d", dut.u_core.regs[7]); errs++; end
        if (dut.u_core.regs[8]  !== 32'd1)  begin $display("FAIL CTZ=%0d", dut.u_core.regs[8]); errs++; end
        if (dut.u_core.regs[9]  !== 32'd8)  begin $display("FAIL CPOP=%0d", dut.u_core.regs[9]); errs++; end
        if (dut.u_core.regs[10] !== 32'hFFFF_FF85) begin $display("FAIL SEXT.B=%08h", dut.u_core.regs[10]); errs++; end
        if (dut.u_core.regs[11] !== 32'h0000_0085) begin $display("FAIL ZEXT.H=%08h", dut.u_core.regs[11]); errs++; end
        if (dut.u_core.regs[12] !== 32'h8500_3412) begin $display("FAIL REV8=%08h", dut.u_core.regs[12]); errs++; end
        if (dut.u_core.regs[13] !== 32'hFFFF_00FF) begin $display("FAIL ORC.B=%08h", dut.u_core.regs[13]); errs++; end
        if (dut.u_core.regs[14] !== 32'd10) begin $display("FAIL MAX=%0d", dut.u_core.regs[14]); errs++; end
        if (dut.u_core.regs[15] !== 32'd5)  begin $display("FAIL MIN=%0d", dut.u_core.regs[15]); errs++; end
        if (dut.u_core.regs[16] !== 32'd10) begin $display("FAIL ANDN=%0d", dut.u_core.regs[16]); errs++; end
        if (dut.u_core.regs[17] !== 32'h5123_4008) begin $display("FAIL RORI=%08h", dut.u_core.regs[17]); errs++; end
        if (dut.u_core.regs[18] !== 32'd13) begin $display("FAIL BSETI=%0d", dut.u_core.regs[18]); errs++; end
        if (dut.u_core.regs[19] !== 32'd1)  begin $display("FAIL BCLRI=%0d", dut.u_core.regs[19]); errs++; end
        if (dut.u_core.regs[20] !== 32'd4)  begin $display("FAIL BINVI=%0d", dut.u_core.regs[20]); errs++; end
        if (dut.u_core.regs[21] !== 32'd1)  begin $display("FAIL BEXTI=%0d", dut.u_core.regs[21]); errs++; end

        if (errs != 0) $fatal(1);
        $display("PASS tb_bitmanip (18 Zba/Zbb/Zbs checks: SH1/2/3ADD, CLZ, CTZ, CPOP, SEXT.B, ZEXT.H, REV8, ORC.B, MAX, MIN, ANDN, RORI, BSETI, BCLRI, BINVI, BEXTI)");
        $finish;
    end
endmodule
