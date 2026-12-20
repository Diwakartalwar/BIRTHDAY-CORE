`timescale 1ns/1ps
module tb_rv32c;
    logic [15:0] insn16;
    logic        is_compressed;
    logic        illegal;
    logic [31:0] insn32;

    rv32c_expand dut (
        .insn16(insn16),
        .is_compressed(is_compressed),
        .illegal(illegal),
        .insn32(insn32)
    );

    task automatic check(input logic [15:0] c, input logic exp_comp, input logic exp_ill, input logic [31:0] exp32, input string name);
        begin
            insn16 = c;
            #1;
            if (is_compressed !== exp_comp || illegal !== exp_ill || (!exp_ill && exp_comp && insn32 !== exp32)) begin
                $fatal(1, "FAIL %s: in=%04h got (comp=%b ill=%b out=%08h) exp (comp=%b ill=%b out=%08h)",
                       name, c, is_compressed, illegal, insn32, exp_comp, exp_ill, exp32);
            end
        end
    endtask

    initial begin
        // C.NOP -> addi x0, x0, 0
        check(16'h0001, 1'b1, 1'b0, 32'h0000_0013, "C.NOP");
        // C.ADDI x10, 5 -> addi x10, x10, 5
        check(16'h0515, 1'b1, 1'b0, 32'h0055_0513, "C.ADDI");
        // C.LI x10, -1 -> addi x10, x0, -1
        check(16'h557d, 1'b1, 1'b0, 32'hfff0_0513, "C.LI -1");
        // C.LUI x10, 1 -> lui x10, 1
        check(16'h6505, 1'b1, 1'b0, 32'h0000_1537, "C.LUI");
        // C.ADDI4SPN x8, x2, 4 -> addi x8, x2, 4
        check(16'h0040, 1'b1, 1'b0, 32'h0041_0413, "C.ADDI4SPN");
        // C.ADDI4SPN illegal (nzuimm=0)
        check(16'h0000, 1'b1, 1'b1, 32'h0, "C.ADDI4SPN illegal");
        // C.LW x8, 0(x8) -> lw x8, 0(x8)
        check(16'h4000, 1'b1, 1'b0, 32'h0004_2403, "C.LW");
        // C.SW x8, 0(x8) -> sw x8, 0(x8)
        check(16'hc000, 1'b1, 1'b0, 32'h0084_2023, "C.SW");
        // C.MV x10, x11 -> add x10, x0, x11
        check(16'h852e, 1'b1, 1'b0, 32'h00b0_0533, "C.MV");
        // C.ADD x10, x11 -> add x10, x10, x11
        check(16'h952e, 1'b1, 1'b0, 32'h00b5_0533, "C.ADD");
        // C.SUB x8, x9 -> sub x8, x8, x9
        check(16'h8c05, 1'b1, 1'b0, 32'h4094_0433, "C.SUB");
        // C.EBREAK -> ebreak
        check(16'h9002, 1'b1, 1'b0, 32'h0010_0073, "C.EBREAK");
        // C.JR x1 -> jalr x0, 0(x1)
        check(16'h8082, 1'b1, 1'b0, 32'h0000_8067, "C.JR ra");
        // C.JALR x5 -> jalr x1, 0(x5)
        check(16'h9282, 1'b1, 1'b0, 32'h0002_80e7, "C.JALR t0");
        // C.JR x0 illegal
        check(16'h8002, 1'b1, 1'b1, 32'h0, "C.JR x0 illegal");
        // C.LWSP x0 illegal
        check(16'h4002, 1'b1, 1'b1, 32'h0, "C.LWSP x0 illegal");
        // C.J 0 -> jal x0, 0
        check(16'ha001, 1'b1, 1'b0, 32'h0000_006f, "C.J 0");
        // C.JAL 0 -> jal x1, 0
        check(16'h2001, 1'b1, 1'b0, 32'h0000_00ef, "C.JAL 0");
        // C.BEQZ x8, 0 -> beq x8, x0, 0
        check(16'hc001, 1'b1, 1'b0, 32'h0004_0063, "C.BEQZ 0");
        // C.BNEZ x8, 0 -> bne x8, x0, 0
        check(16'he001, 1'b1, 1'b0, 32'h0004_1063, "C.BNEZ 0");
        // Uncompressed quadrant 3 passthrough flag
        check(16'h0013, 1'b0, 1'b0, 32'h0, "uncompressed");

        $display("PASS tb_rv32c (21 checks)");
        $finish;
    end
endmodule
