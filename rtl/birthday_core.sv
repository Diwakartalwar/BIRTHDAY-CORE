module birthday_core (
    input  logic        clk,
    input  logic        rst_n,
    output logic        i_req_valid,
    input  logic        i_req_ready,
    output logic [31:0] i_req_addr,
    input  logic        i_resp_valid,
    input  logic [31:0] i_resp_rdata,

    output logic        d_req_valid,
    input  logic        d_req_ready,
    output logic        d_req_write,
    output logic [31:0] d_req_addr,
    output logic [31:0] d_req_wdata,
    output logic [3:0]  d_req_wstrb,
    input  logic        d_resp_valid,
    input  logic [31:0] d_resp_rdata,

    output logic [31:0] pc_debug,
    output logic        trap
);
    typedef enum logic [2:0] {FETCH_REQ, FETCH_WAIT, EXEC, MEM_REQ, MEM_WAIT, HALT} state_t;
    state_t state;

    logic [31:0] regs [0:31];
    logic [31:0] pc, instr;
    logic [31:0] mem_addr_q, mem_wdata_q;
    logic [3:0]  mem_wstrb_q;
    logic        mem_write_q;
    logic [4:0]  load_rd_q;
    logic [2:0]  load_funct3_q;
    logic [1:0]  load_offset_q;
    logic [31:0] pc_next;
    logic [31:0] rs1, rs2, imm, alu_a, alu_b, alu_y;
    logic [6:0] opcode;
    logic [4:0] rd, rs1_idx, rs2_idx;
    logic [2:0] funct3;
    logic [6:0] funct7;
    logic branch_taken;
    logic [31:0] load_shifted;
    integer n;

    assign opcode = instr[6:0];
    assign rd = instr[11:7];
    assign funct3 = instr[14:12];
    assign rs1_idx = instr[19:15];
    assign rs2_idx = instr[24:20];
    assign funct7 = instr[31:25];
    assign rs1 = (rs1_idx == 0) ? 32'b0 : regs[rs1_idx];
    assign rs2 = (rs2_idx == 0) ? 32'b0 : regs[rs2_idx];
    assign pc_debug = pc;

    always_comb begin
        imm = 32'b0;
        case (opcode)
            7'b0010011, 7'b0000011, 7'b1100111:
                imm = {{20{instr[31]}}, instr[31:20]};
            7'b0100011:
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            7'b1100011:
                imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            7'b1101111:
                imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            7'b0110111, 7'b0010111:
                imm = {instr[31:12], 12'b0};
            default: imm = 32'b0;
        endcase
    end

    always_comb begin
        alu_a = rs1;
        alu_b = rs2;
        alu_y = 32'b0;
        branch_taken = 1'b0;
        case (opcode)
            7'b0110111: alu_y = imm;                 // LUI
            7'b0010111: alu_y = pc + imm;            // AUIPC
            7'b0010011: begin                        // OP-IMM
                alu_b = imm;
                case (funct3)
                    3'b000: alu_y = rs1 + imm;
                    3'b010: alu_y = ($signed(rs1) < $signed(imm)) ? 1 : 0;
                    3'b011: alu_y = (rs1 < imm) ? 1 : 0;
                    3'b100: alu_y = rs1 ^ imm;
                    3'b110: alu_y = rs1 | imm;
                    3'b111: alu_y = rs1 & imm;
                    3'b001: alu_y = rs1 << instr[24:20];
                    3'b101: alu_y = instr[30] ? ($signed(rs1) >>> instr[24:20]) : (rs1 >> instr[24:20]);
                    default: alu_y = 0;
                endcase
            end
            7'b0110011: begin                        // OP
                case (funct3)
                    3'b000: alu_y = instr[30] ? (rs1 - rs2) : (rs1 + rs2);
                    3'b001: alu_y = rs1 << rs2[4:0];
                    3'b010: alu_y = ($signed(rs1) < $signed(rs2)) ? 1 : 0;
                    3'b011: alu_y = (rs1 < rs2) ? 1 : 0;
                    3'b100: alu_y = rs1 ^ rs2;
                    3'b101: alu_y = instr[30] ? ($signed(rs1) >>> rs2[4:0]) : (rs1 >> rs2[4:0]);
                    3'b110: alu_y = rs1 | rs2;
                    3'b111: alu_y = rs1 & rs2;
                    default: alu_y = 0;
                endcase
            end
            7'b1100011: begin                        // BRANCH
                case (funct3)
                    3'b000: branch_taken = (rs1 == rs2);
                    3'b001: branch_taken = (rs1 != rs2);
                    3'b100: branch_taken = ($signed(rs1) < $signed(rs2));
                    3'b101: branch_taken = ($signed(rs1) >= $signed(rs2));
                    3'b110: branch_taken = (rs1 < rs2);
                    3'b111: branch_taken = (rs1 >= rs2);
                    default: branch_taken = 1'b0;
                endcase
            end
            default: alu_y = rs1 + rs2;
        endcase
    end

    assign i_req_valid = (state == FETCH_REQ);
    assign i_req_addr = pc;
    assign d_req_valid = (state == MEM_REQ);
    assign d_req_write = mem_write_q;
    assign d_req_addr = mem_addr_q;
    assign d_req_wdata = mem_wdata_q;
    assign d_req_wstrb = mem_wstrb_q;

    always_comb begin
        load_shifted = d_resp_rdata >> (load_offset_q * 8);
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= FETCH_REQ;
            pc <= 32'h0000_0000;
            instr <= 32'h0000_0013;
            trap <= 1'b0;
            mem_addr_q <= 0;
            mem_wdata_q <= 0;
            mem_wstrb_q <= 0;
            mem_write_q <= 0;
            load_rd_q <= 0;
            load_funct3_q <= 0;
            load_offset_q <= 0;
            for (n = 0; n < 32; n = n + 1) regs[n] <= 0;
        end else begin
            regs[0] <= 0;
            case (state)
                FETCH_REQ: if (i_req_ready) state <= FETCH_WAIT;
                FETCH_WAIT: if (i_resp_valid) begin instr <= i_resp_rdata; state <= EXEC; end
                EXEC: begin
                    pc_next = pc + 4;
                    case (opcode)
                        7'b0110111, 7'b0010111, 7'b0010011, 7'b0110011: begin
                            if (rd != 0) regs[rd] <= alu_y;
                        end
                        7'b1101111: begin
                            if (rd != 0) regs[rd] <= pc + 4;
                            pc_next = pc + imm;
                        end
                        7'b1100111: begin
                            if (funct3 != 0) begin trap <= 1; state <= HALT; end
                            else begin
                                if (rd != 0) regs[rd] <= pc + 4;
                                pc_next = (rs1 + imm) & 32'hffff_fffe;
                            end
                        end
                        7'b1100011: if (branch_taken) pc_next = pc + imm;
                        7'b0000011, 7'b0100011: begin
                            mem_addr_q <= rs1 + imm;
                            mem_write_q <= (opcode == 7'b0100011);
                            mem_wdata_q <= rs2 << (((rs1 + imm) & 32'd3) * 8);
                            mem_wstrb_q <= 4'b0000;
                            load_rd_q <= rd;
                            load_funct3_q <= funct3;
                            load_offset_q <= (rs1 + imm) & 2'b11;
                            state <= MEM_REQ;
                            if (opcode == 7'b0100011) begin
                                case (funct3)
                                    3'b000: mem_wstrb_q <= 4'b0001 << ((rs1 + imm) & 2'b11);
                                    3'b001: begin
                                        if ((rs1 + imm) & 32'd1) begin trap <= 1; state <= HALT; end
                                        else mem_wstrb_q <= 4'b0011 << ((rs1 + imm) & 2'b10);
                                    end
                                    3'b010: begin
                                        if ((rs1 + imm) & 32'd3) begin trap <= 1; state <= HALT; end
                                        else mem_wstrb_q <= 4'b1111;
                                    end
                                    default: begin trap <= 1; state <= HALT; end
                                endcase
                            end else begin
                                case (funct3)
                                    3'b000, 3'b100: mem_wstrb_q <= 0;
                                    3'b001, 3'b101: begin
                                        if ((rs1 + imm) & 1) begin trap <= 1; state <= HALT; end
                                    end
                                    3'b010: begin
                                        if ((rs1 + imm) & 3) begin trap <= 1; state <= HALT; end
                                    end
                                    default: begin trap <= 1; state <= HALT; end
                                endcase
                            end
                            pc <= pc_next;
                        end
                        7'b0001111: begin pc <= pc_next; state <= FETCH_REQ; end // FENCE no-op
                        7'b1110011: begin trap <= 1; state <= HALT; end
                        default: begin trap <= 1; state <= HALT; end
                    endcase
                    if ((opcode == 7'b0110111) || (opcode == 7'b0010111) ||
                        (opcode == 7'b0010011) || (opcode == 7'b0110011) ||
                        (opcode == 7'b1100011) || (opcode == 7'b1101111) ||
                        (opcode == 7'b0001111)) begin
                        pc <= pc_next;
                        state <= FETCH_REQ;
                    end
                    if (opcode == 7'b1100111 && funct3 == 0) begin
                        pc <= (rs1 + imm) & 32'hffff_fffe;
                        state <= FETCH_REQ;
                    end
                end
                MEM_REQ: if (d_req_ready) state <= MEM_WAIT;
                MEM_WAIT: if (d_resp_valid) begin
                    if (!mem_write_q && load_rd_q != 0) begin
                        case (load_funct3_q)
                            3'b000: regs[load_rd_q] <= {{24{load_shifted[7]}}, load_shifted[7:0]};
                            3'b001: regs[load_rd_q] <= {{16{load_shifted[15]}}, load_shifted[15:0]};
                            3'b010: regs[load_rd_q] <= d_resp_rdata;
                            3'b100: regs[load_rd_q] <= {24'b0, load_shifted[7:0]};
                            3'b101: regs[load_rd_q] <= {16'b0, load_shifted[15:0]};
                            default: begin trap <= 1; state <= HALT; end
                        endcase
                    end
                    if (state != HALT) state <= FETCH_REQ;
                end
                HALT: state <= HALT;
                default: state <= HALT;
            endcase
        end
    end
endmodule
