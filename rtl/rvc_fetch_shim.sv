`timescale 1ns/1ps
// Halfword-aligning RV32C fetch/expand front-end shim wrapping rv32c_expand.
// Converts a 16-bit halfword stream (mixed 16-bit compressed and 32-bit
// uncompressed instructions, including 32-bit instructions straddling word
// boundaries) into clean 32-bit RV32I instructions with exact instruction size.
module rvc_fetch_shim (
    input  logic [31:0] word_lo,       // Word containing PC[1] halfword
    input  logic [31:0] word_hi,       // Next word (PC[31:2] + 1)
    input  logic        half_sel,      // PC[1] (0 = low halfword, 1 = high halfword)
    output logic [31:0] insn32,        // Expanded/assembled 32-bit instruction
    output logic        is_compressed, // 1 = 16-bit instruction (next PC = PC + 2)
    output logic        illegal        // 1 = illegal compressed encoding
);
    logic [15:0] h0, h1;
    logic [31:0] exp32;

    assign h0 = half_sel ? word_lo[31:16] : word_lo[15:0];
    assign h1 = half_sel ? word_hi[15:0]  : word_lo[31:16];

    rv32c_expand u_exp (
        .insn16(h0),
        .is_compressed(is_compressed),
        .illegal(illegal),
        .insn32(exp32)
    );

    assign insn32 = is_compressed ? exp32 : {h1, h0};
endmodule
