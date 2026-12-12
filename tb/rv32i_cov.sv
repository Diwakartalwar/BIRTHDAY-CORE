`timescale 1ns/1ps
module rv32i_cov (
    input logic        clk,
    input logic        rst_n,
    input logic [2:0]  state,
    input logic [31:0] instr
);
    integer cnt [0:44];
    integer idx;

    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    function automatic [8*6-1:0] insn_name(input integer i);
        case (i)
            0:  insn_name = "lui   ";
            1:  insn_name = "auipc ";
            2:  insn_name = "jal   ";
            3:  insn_name = "jalr  ";
            4:  insn_name = "beq   ";
            5:  insn_name = "bne   ";
            6:  insn_name = "blt   ";
            7:  insn_name = "bge   ";
            8:  insn_name = "bltu  ";
            9:  insn_name = "bgeu  ";
            10: insn_name = "lb    ";
            11: insn_name = "lh    ";
            12: insn_name = "lw    ";
            13: insn_name = "lbu   ";
            14: insn_name = "lhu   ";
            15: insn_name = "sb    ";
            16: insn_name = "sh    ";
            17: insn_name = "sw    ";
            18: insn_name = "addi  ";
            19: insn_name = "slti  ";
            20: insn_name = "sltiu ";
            21: insn_name = "xori  ";
            22: insn_name = "ori   ";
            23: insn_name = "andi  ";
            24: insn_name = "slli  ";
            25: insn_name = "srli  ";
            26: insn_name = "srai  ";
            27: insn_name = "add   ";
            28: insn_name = "sub   ";
            29: insn_name = "sll   ";
            30: insn_name = "slt   ";
            31: insn_name = "sltu  ";
            32: insn_name = "xor   ";
            33: insn_name = "srl   ";
            34: insn_name = "sra   ";
            35: insn_name = "or    ";
            36: insn_name = "and   ";
            37: insn_name = "mul   ";
            38: insn_name = "mulh  ";
            39: insn_name = "mulhsu";
            40: insn_name = "mulhu ";
            41: insn_name = "div   ";
            42: insn_name = "divu  ";
            43: insn_name = "rem   ";
            44: insn_name = "remu  ";
            default: insn_name = "?     ";
        endcase
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (idx = 0; idx < 45; idx = idx + 1)
                cnt[idx] <= 0;
        end else if (state == 3'd2) begin
            case (opcode)
                7'b0110111: cnt[0] <= cnt[0] + 1;
                7'b0010111: cnt[1] <= cnt[1] + 1;
                7'b1101111: cnt[2] <= cnt[2] + 1;
                7'b1100111: if (funct3 == 3'b000) cnt[3] <= cnt[3] + 1;
                7'b1100011: begin
                    case (funct3)
                        3'b000: cnt[4] <= cnt[4] + 1;
                        3'b001: cnt[5] <= cnt[5] + 1;
                        3'b100: cnt[6] <= cnt[6] + 1;
                        3'b101: cnt[7] <= cnt[7] + 1;
                        3'b110: cnt[8] <= cnt[8] + 1;
                        3'b111: cnt[9] <= cnt[9] + 1;
                        default: ;
                    endcase
                end
                7'b0000011: begin
                    case (funct3)
                        3'b000: cnt[10] <= cnt[10] + 1;
                        3'b001: cnt[11] <= cnt[11] + 1;
                        3'b010: cnt[12] <= cnt[12] + 1;
                        3'b100: cnt[13] <= cnt[13] + 1;
                        3'b101: cnt[14] <= cnt[14] + 1;
                        default: ;
                    endcase
                end
                7'b0100011: begin
                    case (funct3)
                        3'b000: cnt[15] <= cnt[15] + 1;
                        3'b001: cnt[16] <= cnt[16] + 1;
                        3'b010: cnt[17] <= cnt[17] + 1;
                        default: ;
                    endcase
                end
                7'b0010011: begin
                    case (funct3)
                        3'b000: cnt[18] <= cnt[18] + 1;
                        3'b010: cnt[19] <= cnt[19] + 1;
                        3'b011: cnt[20] <= cnt[20] + 1;
                        3'b100: cnt[21] <= cnt[21] + 1;
                        3'b110: cnt[22] <= cnt[22] + 1;
                        3'b111: cnt[23] <= cnt[23] + 1;
                        3'b001: if (funct7 == 7'b0000000) cnt[24] <= cnt[24] + 1;
                        3'b101: begin
                            if (funct7 == 7'b0000000) cnt[25] <= cnt[25] + 1;
                            else if (funct7 == 7'b0100000) cnt[26] <= cnt[26] + 1;
                        end
                        default: ;
                    endcase
                end
                7'b0110011: begin
                    if (funct7 == 7'b0000001) begin
                        case (funct3)
                            3'b000: cnt[37] <= cnt[37] + 1;
                            3'b001: cnt[38] <= cnt[38] + 1;
                            3'b010: cnt[39] <= cnt[39] + 1;
                            3'b011: cnt[40] <= cnt[40] + 1;
                            3'b100: cnt[41] <= cnt[41] + 1;
                            3'b101: cnt[42] <= cnt[42] + 1;
                            3'b110: cnt[43] <= cnt[43] + 1;
                            3'b111: cnt[44] <= cnt[44] + 1;
                            default: ;
                        endcase
                    end else begin
                        case (funct3)
                            3'b000: begin
                                if (funct7 == 7'b0000000) cnt[27] <= cnt[27] + 1;
                                else if (funct7 == 7'b0100000) cnt[28] <= cnt[28] + 1;
                            end
                            3'b001: if (funct7 == 7'b0000000) cnt[29] <= cnt[29] + 1;
                            3'b010: if (funct7 == 7'b0000000) cnt[30] <= cnt[30] + 1;
                            3'b011: if (funct7 == 7'b0000000) cnt[31] <= cnt[31] + 1;
                            3'b100: if (funct7 == 7'b0000000) cnt[32] <= cnt[32] + 1;
                            3'b101: begin
                                if (funct7 == 7'b0000000) cnt[33] <= cnt[33] + 1;
                                else if (funct7 == 7'b0100000) cnt[34] <= cnt[34] + 1;
                            end
                            3'b110: if (funct7 == 7'b0000000) cnt[35] <= cnt[35] + 1;
                            3'b111: if (funct7 == 7'b0000000) cnt[36] <= cnt[36] + 1;
                            default: ;
                        endcase
                    end
                end
                default: ;
            endcase
        end
    end

    task report;
`ifdef VERBOSE
        integer k, ran_i, ran_m;
        begin
            ran_i = 0;
            ran_m = 0;
            for (k = 0; k < 37; k = k + 1)
                if (cnt[k] > 0) ran_i = ran_i + 1;
            for (k = 37; k < 45; k = k + 1)
                if (cnt[k] > 0) ran_m = ran_m + 1;
            $display("  Coverage: %0d/37 RV32I, %0d/8 M instructions ran at least once.", ran_i, ran_m);
            $write("  Counts :");
            for (k = 0; k < 45; k = k + 1)
                if (cnt[k] > 0) $write(" %0s=%0d", insn_name(k), cnt[k]);
            $write("\n");
            $write("  Missing:");
            if (ran_i + ran_m == 45) begin
                $write(" none");
            end else begin
                for (k = 0; k < 45; k = k + 1)
                    if (cnt[k] == 0) $write(" %0s", insn_name(k));
            end
            $write("\n");
        end
`endif
    endtask
endmodule
