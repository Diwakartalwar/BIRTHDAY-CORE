`timescale 1ns/1ps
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
    logic [31:0] mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip;
    logic [63:0] mcycle_cnt, minstret_cnt;
    logic [31:0] mcycle_lo, mcycle_hi, minstret_lo, minstret_hi;
    logic [31:0] mem_addr_q, mem_wdata_q;
    logic [3:0]  mem_wstrb_q;
    logic        mem_write_q;
    logic [4:0]  load_rd_q;
    logic [2:0]  load_funct3_q;
    logic [1:0]  load_offset_q;
    logic [31:0] rs1, rs2, imm, imm_i, imm_s, imm_b, imm_u, imm_j, alu_y;
    logic [31:0] pc_plus4, eff_addr, jump_target, branch_target;
    logic [6:0] opcode;
    logic [4:0] rd, rs1_idx, rs2_idx;
    logic [2:0] funct3;
    logic [6:0] funct7;
    logic branch_taken;
    logic alu_illegal;
    logic [11:0] csr_addr;
    logic [1:0]  csr_op;
    logic [31:0] csr_zimm, csr_src, csr_rdata, csr_wval;
    logic        csr_is_op, csr_do_read, csr_do_write, csr_ro, csr_valid, csr_illegal;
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
    assign pc_plus4 = pc + 32'd4;
    assign eff_addr = rs1 + imm;
    assign branch_target = pc + imm;
    assign jump_target = (opcode == 7'b1100111) ? (eff_addr & 32'hffff_fffe) : (pc + imm);

    assign mcycle_lo   = mcycle_cnt[31:0];
    assign mcycle_hi   = mcycle_cnt[63:32];
    assign minstret_lo = minstret_cnt[31:0];
    assign minstret_hi = minstret_cnt[63:32];

    assign csr_addr     = instr[31:20];
    assign csr_op       = funct3[1:0];
    assign csr_zimm     = {27'b0, rs1_idx};
    assign csr_src      = funct3[2] ? csr_zimm : rs1;
    assign csr_is_op    = (opcode == 7'b1110011) && (funct3 != 3'b000) && (funct3 != 3'b100);
    assign csr_do_read  = (csr_op != 2'b01) || (rd != 5'd0);
    assign csr_do_write = (csr_op == 2'b01) || (rs1_idx != 5'd0);
    assign csr_ro       = (csr_addr[11:10] == 2'b11);
    assign csr_illegal  = !csr_valid || (csr_ro && csr_do_write);

    assign imm_i = {{20{instr[31]}}, instr[31:20]};
    assign imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};
    assign imm_b = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
    assign imm_u = {instr[31:12], 12'b0};
    assign imm_j = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
    always_comb begin
        case (opcode)
            7'b0010011, 7'b0000011, 7'b1100111: imm = imm_i;
            7'b0100011:                         imm = imm_s;
            7'b1100011:                         imm = imm_b;
            7'b1101111:                         imm = imm_j;
            7'b0110111, 7'b0010111:             imm = imm_u;
            default:                            imm = 32'b0;
        endcase
    end

    always_comb begin
        alu_y = 32'b0;
        branch_taken = 1'b0;
        alu_illegal = 1'b0;
        case (opcode)
            7'b0110111: alu_y = imm;                 // LUI
            7'b0010111: alu_y = pc + imm;            // AUIPC
            7'b0010011: begin                        // OP-IMM
                case (funct3)
                    3'b000: alu_y = rs1 + imm;
                    3'b010: alu_y = ($signed(rs1) < $signed(imm)) ? 32'd1 : 32'd0;
                    3'b011: alu_y = (rs1 < imm) ? 32'd1 : 32'd0;
                    3'b100: alu_y = rs1 ^ imm;
                    3'b110: alu_y = rs1 | imm;
                    3'b111: alu_y = rs1 & imm;
                    3'b001: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 << instr[24:20];
                        else alu_illegal = 1'b1;
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 >> instr[24:20];
                        else if (funct7 == 7'b0100000) alu_y = $unsigned($signed(rs1) >>> instr[24:20]);
                        else alu_illegal = 1'b1;
                    end
                    default: alu_illegal = 1'b1;
                endcase
            end
            7'b0110011: begin                        // OP
                case (funct3)
                    3'b000: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 + rs2;
                        else if (funct7 == 7'b0100000) alu_y = rs1 - rs2;
                        else alu_illegal = 1'b1;
                    end
                    3'b001: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 << rs2[4:0];
                        else alu_illegal = 1'b1;
                    end
                    3'b010: begin
                        if (funct7 == 7'b0000000) alu_y = ($signed(rs1) < $signed(rs2)) ? 32'd1 : 32'd0;
                        else alu_illegal = 1'b1;
                    end
                    3'b011: begin
                        if (funct7 == 7'b0000000) alu_y = (rs1 < rs2) ? 32'd1 : 32'd0;
                        else alu_illegal = 1'b1;
                    end
                    3'b100: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 ^ rs2;
                        else alu_illegal = 1'b1;
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 >> rs2[4:0];
                        else if (funct7 == 7'b0100000) alu_y = $unsigned($signed(rs1) >>> rs2[4:0]);
                        else alu_illegal = 1'b1;
                    end
                    3'b110: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 | rs2;
                        else alu_illegal = 1'b1;
                    end
                    3'b111: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 & rs2;
                        else alu_illegal = 1'b1;
                    end
                    default: alu_illegal = 1'b1;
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
                    default: alu_illegal = 1'b1;
                endcase
            end
            default: alu_y = 32'b0;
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
            mstatus <= 32'h0000_0000;
            mtvec <= 32'h0000_0000;
            mepc <= 32'h0000_0000;
            mcause <= 32'h0000_0000;
            mtval <= 32'h0000_0000;
            mscratch <= 32'h0000_0000;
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
                    case (opcode)
                        7'b0110111, 7'b0010111, 7'b0010011, 7'b0110011: begin
                            if (alu_illegal) begin
                                mepc <= pc;
                                mcause <= 32'd2;
                                mtval <= instr;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else begin
                                if (rd != 0) regs[rd] <= alu_y;
                                pc <= pc_plus4;
                                state <= FETCH_REQ;
                            end
                        end
                        7'b1101111: begin
                            if (jump_target[1:0] != 2'b00) begin
                                mepc <= pc;
                                mcause <= 32'd0;
                                mtval <= jump_target;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else begin
                                if (rd != 0) regs[rd] <= pc_plus4;
                                pc <= jump_target;
                                state <= FETCH_REQ;
                            end
                        end
                        7'b1100111: begin
                            if (funct3 != 3'b000) begin
                                mepc <= pc;
                                mcause <= 32'd2;
                                mtval <= instr;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else if (jump_target[1:0] != 2'b00) begin
                                mepc <= pc;
                                mcause <= 32'd0;
                                mtval <= jump_target;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else begin
                                if (rd != 0) regs[rd] <= pc_plus4;
                                pc <= jump_target;
                                state <= FETCH_REQ;
                            end
                        end
                        7'b1100011: begin
                            if (alu_illegal) begin
                                mepc <= pc;
                                mcause <= 32'd2;
                                mtval <= instr;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else if (branch_taken && (branch_target[1:0] != 2'b00)) begin
                                mepc <= pc;
                                mcause <= 32'd0;
                                mtval <= branch_target;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else begin
                                pc <= branch_taken ? branch_target : pc_plus4;
                                state <= FETCH_REQ;
                            end
                        end
                        7'b0000011, 7'b0100011: begin
                            mem_addr_q <= eff_addr;
                            mem_write_q <= (opcode == 7'b0100011);
                            mem_wdata_q <= rs2 << (eff_addr[1:0] * 8);
                            mem_wstrb_q <= 4'b0000;
                            load_rd_q <= rd;
                            load_funct3_q <= funct3;
                            load_offset_q <= eff_addr[1:0];
                            if (opcode == 7'b0100011) begin
                                case (funct3)
                                    3'b000: begin
                                        mem_wstrb_q <= 4'b0001 << eff_addr[1:0];
                                        pc <= pc_plus4;
                                        state <= MEM_REQ;
                                    end
                                    3'b001: begin
                                        if (eff_addr[0]) begin
                                            mepc <= pc;
                                            mcause <= 32'd6;
                                            mtval <= eff_addr;
                                            mstatus[7] <= mstatus[3];
                                            mstatus[3] <= 1'b0;
                                            pc <= {mtvec[31:2], 2'b00};
                                            state <= FETCH_REQ;
                                        end else begin
                                            mem_wstrb_q <= 4'b0011 << {eff_addr[1], 1'b0};
                                            pc <= pc_plus4;
                                            state <= MEM_REQ;
                                        end
                                    end
                                    3'b010: begin
                                        if (eff_addr[1:0] != 2'b00) begin
                                            mepc <= pc;
                                            mcause <= 32'd6;
                                            mtval <= eff_addr;
                                            mstatus[7] <= mstatus[3];
                                            mstatus[3] <= 1'b0;
                                            pc <= {mtvec[31:2], 2'b00};
                                            state <= FETCH_REQ;
                                        end else begin
                                            mem_wstrb_q <= 4'b1111;
                                            pc <= pc_plus4;
                                            state <= MEM_REQ;
                                        end
                                    end
                                    default: begin
                                        mepc <= pc;
                                        mcause <= 32'd2;
                                        mtval <= instr;
                                        mstatus[7] <= mstatus[3];
                                        mstatus[3] <= 1'b0;
                                        pc <= {mtvec[31:2], 2'b00};
                                        state <= FETCH_REQ;
                                    end
                                endcase
                            end else begin
                                case (funct3)
                                    3'b000, 3'b100: begin
                                        pc <= pc_plus4;
                                        state <= MEM_REQ;
                                    end
                                    3'b001, 3'b101: begin
                                        if (eff_addr[0]) begin
                                            mepc <= pc;
                                            mcause <= 32'd4;
                                            mtval <= eff_addr;
                                            mstatus[7] <= mstatus[3];
                                            mstatus[3] <= 1'b0;
                                            pc <= {mtvec[31:2], 2'b00};
                                            state <= FETCH_REQ;
                                        end else begin
                                            pc <= pc_plus4;
                                            state <= MEM_REQ;
                                        end
                                    end
                                    3'b010: begin
                                        if (eff_addr[1:0] != 2'b00) begin
                                            mepc <= pc;
                                            mcause <= 32'd4;
                                            mtval <= eff_addr;
                                            mstatus[7] <= mstatus[3];
                                            mstatus[3] <= 1'b0;
                                            pc <= {mtvec[31:2], 2'b00};
                                            state <= FETCH_REQ;
                                        end else begin
                                            pc <= pc_plus4;
                                            state <= MEM_REQ;
                                        end
                                    end
                                    default: begin
                                        mepc <= pc;
                                        mcause <= 32'd2;
                                        mtval <= instr;
                                        mstatus[7] <= mstatus[3];
                                        mstatus[3] <= 1'b0;
                                        pc <= {mtvec[31:2], 2'b00};
                                        state <= FETCH_REQ;
                                    end
                                endcase
                            end
                        end
                        7'b0001111: begin pc <= pc_plus4; state <= FETCH_REQ; end // FENCE no-op
                        7'b1110011: begin
                            if (instr == 32'h0000_0073) begin // ECALL
                                mepc <= pc;
                                mcause <= 32'd11;
                                mtval <= 32'b0;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else if (instr == 32'h0010_0073) begin // EBREAK
                                mepc <= pc;
                                mcause <= 32'd3;
                                mtval <= pc;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else if (instr == 32'h3020_0073) begin // MRET
                                pc <= mepc;
                                mstatus[3] <= mstatus[7];
                                mstatus[7] <= 1'b1;
                                state <= FETCH_REQ;
                            end else if (instr == 32'h1050_0073) begin // WFI no-op
                                pc <= pc_plus4;
                                state <= FETCH_REQ;
                            end else begin
                                mepc <= pc;
                                mcause <= 32'd2;
                                mtval <= instr;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end
                        end
                        default: begin
                            mepc <= pc;
                            mcause <= 32'd2;
                            mtval <= instr;
                            mstatus[7] <= mstatus[3];
                            mstatus[3] <= 1'b0;
                            pc <= {mtvec[31:2], 2'b00};
                            state <= FETCH_REQ;
                        end
                    endcase
                end
                MEM_REQ: if (d_req_ready) state <= MEM_WAIT;
                MEM_WAIT: if (d_resp_valid) begin
                    if (!mem_write_q) begin
                        case (load_funct3_q)
                            3'b000: begin
                                if (load_rd_q != 0) regs[load_rd_q] <= {{24{load_shifted[7]}}, load_shifted[7:0]};
                                state <= FETCH_REQ;
                            end
                            3'b001: begin
                                if (load_rd_q != 0) regs[load_rd_q] <= {{16{load_shifted[15]}}, load_shifted[15:0]};
                                state <= FETCH_REQ;
                            end
                            3'b010: begin
                                if (load_rd_q != 0) regs[load_rd_q] <= d_resp_rdata;
                                state <= FETCH_REQ;
                            end
                            3'b100: begin
                                if (load_rd_q != 0) regs[load_rd_q] <= {24'b0, load_shifted[7:0]};
                                state <= FETCH_REQ;
                            end
                            3'b101: begin
                                if (load_rd_q != 0) regs[load_rd_q] <= {16'b0, load_shifted[15:0]};
                                state <= FETCH_REQ;
                            end
                            default: begin
                                trap <= 1'b1;
                                state <= HALT;
                            end
                        endcase
                    end else begin
                        state <= FETCH_REQ;
                    end
                end
                HALT: state <= HALT;
                default: state <= HALT;
            endcase
        end
    end
endmodule
