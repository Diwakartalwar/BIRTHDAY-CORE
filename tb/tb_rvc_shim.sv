`timescale 1ns/1ps
// Tests rvc_fetch_shim with mixed 16-bit compressed, 32-bit aligned, and
// 32-bit word-straddling instructions.
module tb_rvc_shim;
    logic [31:0] word_lo, word_hi, insn32;
    logic        half_sel, is_compressed, illegal;

    rvc_fetch_shim dut (
        .word_lo(word_lo), .word_hi(word_hi), .half_sel(half_sel),
        .insn32(insn32), .is_compressed(is_compressed), .illegal(illegal)
    );

    integer errs = 0;
    task automatic check(input string name, input [31:0] wlo, input [31:0] whi, input hs,
                         input [31:0] exp_i, input exp_c, input exp_ill);
        begin
            word_lo = wlo; word_hi = whi; half_sel = hs; #1;
            if (insn32 !== exp_i || is_compressed !== exp_c || illegal !== exp_ill) begin
                $display("FAIL %s: got insn=%08h c=%b ill=%b (exp %08h c=%b ill=%b)",
                         name, insn32, is_compressed, illegal, exp_i, exp_c, exp_ill);
                errs = errs + 1;
            end
        end
    endtask

    initial begin
        // 1. C.NOP (0x0001) at half_sel=0 -> addi x0, x0, 0
        check("c.nop_lo", 32'h0000_0001, 32'd0, 1'b0, 32'h0000_0013, 1'b1, 1'b0);
        // 2. C.LI x10, 5 (0x4515) at half_sel=1 -> addi x10, x0, 5
        check("c.li_hi",  32'h4515_0001, 32'd0, 1'b1, 32'h0050_0513, 1'b1, 1'b0);
        // 3. Aligned 32-bit ADDI x1, x0, 7 (0x0070_0093) at half_sel=0
        check("rv32_lo",  32'h0070_0093, 32'hAAAA_BBBB, 1'b0, 32'h0070_0093, 1'b0, 1'b0);
        // 4. Word-straddling 32-bit ADDI x1, x0, 7 at half_sel=1
        check("rv32_straddle", 32'h0093_0001, 32'hDEAD_0070, 1'b1, 32'h0070_0093, 1'b0, 1'b0);
        // 5. Illegal C.ADDI4SPN (0x0000)
        check("c.illegal", 32'h0000_0000, 32'd0, 1'b0, 32'h0000_0013, 1'b1, 1'b1);

        if (errs != 0) $fatal(1);
        $display("PASS tb_rvc_shim (5 checks: aligned, high-half, straddle, illegal)");
        $finish;
    end
endmodule
