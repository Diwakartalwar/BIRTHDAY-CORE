`timescale 1ns/1ps
// Full RV32C (16-bit compressed) -> RV32I (32-bit) instruction expander.
// Standalone module ready to pair with a halfword-aligning IF front-end.
// Kept separate from birthday_core so rv32mi-p-ma_fetch (which requires
// PC[1:0] != 0 to trap when C is disabled) continues to pass.
module rv32c_expand (
    input  logic [15:0] insn16,
    output logic        is_compressed,
    output logic        illegal,
    output logic [31:0] insn32
);
    logic [1:0]  quad;
    logic [2:0]  funct3;
    logic [4:0]  rd_rs1, rs2;
    logic [4:0]  rd_p, rs1_p, rs2_p;

    assign quad          = insn16[1:0];
    assign funct3        = insn16[15:13];
    assign rd_rs1        = insn16[11:7];
    assign rs2           = insn16[6:2];
    assign rd_p          = {2'b01, insn16[4:2]};
    assign rs1_p         = {2'b01, insn16[9:7]};
    assign rs2_p         = {2'b01, insn16[4:2]};
    assign is_compressed = (quad != 2'b11);

    // Pre-decoded compressed immediates
    logic [11:0] imm_ci;
    logic [11:0] imm_addi4spn;
    logic [11:0] imm_lw_sw;
    logic [11:0] imm_addi16sp;
    logic [19:0] imm_lui;
    logic [20:0] imm_cj;
    logic [12:0] imm_cb;
    logic [11:0] imm_lwsp;
    logic [11:0] imm_swsp;
    logic [4:0]  shamt;

    assign imm_ci       = {{6{insn16[12]}}, insn16[12], insn16[6:2]};
    assign imm_addi4spn = {2'b00, insn16[10:7], insn16[12:11], insn16[5], insn16[6], 2'b00};
    assign imm_lw_sw    = {5'b00000, insn16[5], insn16[12:10], insn16[6], 2'b00};
    assign imm_addi16sp = {{2{insn16[12]}}, insn16[12], insn16[4:3], insn16[5], insn16[2], insn16[6], 4'b0000};
    assign imm_lui      = {{14{insn16[12]}}, insn16[12], insn16[6:2]};
    assign imm_cj       = {{9{insn16[12]}}, insn16[12], insn16[8], insn16[10:9], insn16[6], insn16[7], insn16[2], insn16[11], insn16[5:3], 1'b0};
    assign imm_cb       = {{4{insn16[12]}}, insn16[12], insn16[6:5], insn16[2], insn16[11:10], insn16[4:3], 1'b0};
    assign imm_lwsp     = {4'b0000, insn16[3:2], insn16[12], insn16[6:4], 2'b00};
    assign imm_swsp     = {4'b0000, insn16[8:7], insn16[12:9], 2'b00};
    assign shamt        = insn16[6:2];

    always_comb begin
        illegal = 1'b0;
        insn32  = 32'h0000_0013; // NOP default

        case (quad)
            // Quadrant 0
            2'b00: begin
                case (funct3)
                    3'b000: begin // C.ADDI4SPN -> addi rd', x2, nzuimm
                        if (imm_addi4spn == 12'd0)
                            illegal = 1'b1;
                        else
                            insn32 = {imm_addi4spn, 5'd2, 3'b000, rd_p, 7'b0010011};
                    end
                    3'b010: begin // C.LW -> lw rd', uimm(rs1')
                        insn32 = {imm_lw_sw, rs1_p, 3'b010, rd_p, 7'b0000011};
                    end
                    3'b110: begin // C.SW -> sw rs2', uimm(rs1')
                        insn32 = {imm_lw_sw[11:5], rs2_p, rs1_p, 3'b010, imm_lw_sw[4:0], 7'b0100011};
                    end
                    default: illegal = 1'b1;
                endcase
            end

            // Quadrant 1
            2'b01: begin
                case (funct3)
                    3'b000: begin // C.NOP / C.ADDI -> addi rd, rd, imm
                        insn32 = {imm_ci, rd_rs1, 3'b000, rd_rs1, 7'b0010011};
                    end
                    3'b001: begin // C.JAL (RV32) -> jal x1, offset
                        insn32 = {imm_cj[20], imm_cj[10:1], imm_cj[11], imm_cj[19:12], 5'd1, 7'b1101111};
                    end
                    3'b010: begin // C.LI -> addi rd, x0, imm
                        insn32 = {imm_ci, 5'd0, 3'b000, rd_rs1, 7'b0010011};
                    end
                    3'b011: begin
                        if (rd_rs1 == 5'd2) begin // C.ADDI16SP -> addi x2, x2, nzimm
                            if (imm_addi16sp == 12'd0)
                                illegal = 1'b1;
                            else
                                insn32 = {imm_addi16sp, 5'd2, 3'b000, 5'd2, 7'b0010011};
                        end else begin // C.LUI -> lui rd, nzimm
                            if (imm_lui == 20'd0)
                                illegal = 1'b1;
                            else
                                insn32 = {imm_lui, rd_rs1, 7'b0110111};
                        end
                    end
                    3'b100: begin
                        case (insn16[11:10])
                            2'b00: begin // C.SRLI -> srli rd', rd', shamt
                                if (insn16[12])
                                    illegal = 1'b1;
                                else
                                    insn32 = {7'b0000000, shamt, rs1_p, 3'b101, rs1_p, 7'b0010011};
                            end
                            2'b01: begin // C.SRAI -> srai rd', rd', shamt
                                if (insn16[12])
                                    illegal = 1'b1;
                                else
                                    insn32 = {7'b0100000, shamt, rs1_p, 3'b101, rs1_p, 7'b0010011};
                            end
                            2'b10: begin // C.ANDI -> andi rd', rd', imm
                                insn32 = {imm_ci, rs1_p, 3'b111, rs1_p, 7'b0010011};
                            end
                            2'b11: begin
                                if (!insn16[12]) begin
                                    case (insn16[6:5])
                                        2'b00: insn32 = {7'b0100000, rs2_p, rs1_p, 3'b000, rs1_p, 7'b0110011}; // C.SUB
                                        2'b01: insn32 = {7'b0000000, rs2_p, rs1_p, 3'b100, rs1_p, 7'b0110011}; // C.XOR
                                        2'b10: insn32 = {7'b0000000, rs2_p, rs1_p, 3'b110, rs1_p, 7'b0110011}; // C.OR
                                        2'b11: insn32 = {7'b0000000, rs2_p, rs1_p, 3'b111, rs1_p, 7'b0110011}; // C.AND
                                    endcase
                                end else begin
                                    illegal = 1'b1;
                                end
                            end
                        endcase
                    end
                    3'b101: begin // C.J -> jal x0, offset
                        insn32 = {imm_cj[20], imm_cj[10:1], imm_cj[11], imm_cj[19:12], 5'd0, 7'b1101111};
                    end
                    3'b110: begin // C.BEQZ -> beq rs1', x0, offset
                        insn32 = {imm_cb[12], imm_cb[10:5], 5'd0, rs1_p, 3'b000, imm_cb[4:1], imm_cb[11], 7'b1100011};
                    end
                    3'b111: begin // C.BNEZ -> bne rs1', x0, offset
                        insn32 = {imm_cb[12], imm_cb[10:5], 5'd0, rs1_p, 3'b001, imm_cb[4:1], imm_cb[11], 7'b1100011};
                    end
                endcase
            end

            // Quadrant 2
            2'b10: begin
                case (funct3)
                    3'b000: begin // C.SLLI -> slli rd, rd, shamt
                        if (insn16[12])
                            illegal = 1'b1;
                        else
                            insn32 = {7'b0000000, shamt, rd_rs1, 3'b001, rd_rs1, 7'b0010011};
                    end
                    3'b010: begin // C.LWSP -> lw rd, uimm(x2)
                        if (rd_rs1 == 5'd0)
                            illegal = 1'b1;
                        else
                            insn32 = {imm_lwsp, 5'd2, 3'b010, rd_rs1, 7'b0000011};
                    end
                    3'b100: begin
                        if (!insn16[12]) begin
                            if (rs2 == 5'd0) begin // C.JR -> jalr x0, 0(rs1)
                                if (rd_rs1 == 5'd0)
                                    illegal = 1'b1;
                                else
                                    insn32 = {12'd0, rd_rs1, 3'b000, 5'd0, 7'b1100111};
                            end else begin // C.MV -> add rd, x0, rs2
                                insn32 = {7'b0000000, rs2, 5'd0, 3'b000, rd_rs1, 7'b0110011};
                            end
                        end else begin
                            if (rs2 == 5'd0) begin
                                if (rd_rs1 == 5'd0) // C.EBREAK -> ebreak
                                    insn32 = 32'h0010_0073;
                                else // C.JALR -> jalr x1, 0(rs1)
                                    insn32 = {12'd0, rd_rs1, 3'b000, 5'd1, 7'b1100111};
                            end else begin // C.ADD -> add rd, rd, rs2
                                insn32 = {7'b0000000, rs2, rd_rs1, 3'b000, rd_rs1, 7'b0110011};
                            end
                        end
                    end
                    3'b110: begin // C.SWSP -> sw rs2, uimm(x2)
                        insn32 = {imm_swsp[11:5], rs2, 5'd2, 3'b010, imm_swsp[4:0], 7'b0100011};
                    end
                    default: illegal = 1'b1;
                endcase
            end

            // Quadrant 3: 32-bit uncompressed instruction passthrough
            2'b11: begin
                illegal = 1'b0;
                insn32  = 32'h0000_0013;
            end
        endcase
    end
endmodule
