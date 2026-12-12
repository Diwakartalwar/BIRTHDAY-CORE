`timescale 1ns/1ps
module birthday_core (
    input  logic        clk,
    input  logic        rst_n,
    output logic        i_req_valid,
    input  logic        i_req_ready,
    output logic [31:0] i_req_addr,
    input  logic        i_resp_valid,
    input  logic        i_resp_err,
    input  logic [31:0] i_resp_rdata,

    output logic        d_req_valid,
    input  logic        d_req_ready,
    output logic        d_req_write,
    output logic [31:0] d_req_addr,
    output logic [31:0] d_req_wdata,
    output logic [3:0]  d_req_wstrb,
    input  logic        d_resp_valid,
    input  logic        d_resp_err,
    input  logic [31:0] d_resp_rdata,

    output logic        icache_inv,

    input  logic        irq_timer,
    input  logic        irq_soft,
    input  logic        irq_ext,

    output logic [31:0] pc_debug,
    output logic        trap
);
    typedef enum logic [2:0] {FETCH_REQ, FETCH_WAIT, EXEC, MEM_REQ, MEM_WAIT, HALT, MULDIV_WAIT} state_t;
    state_t state;

    logic [31:0] regs [0:31];
    logic [31:0] pc, instr;
    logic [31:0] mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip;
    logic [63:0] mcycle_cnt, minstret_cnt;
    logic [31:0] mcycle_lo, mcycle_hi, minstret_lo, minstret_hi;
    logic [31:0] mem_addr_q, mem_wdata_q, mem_pc_q;
    logic [3:0]  mem_wstrb_q;
    logic        mem_write_q;
    logic [4:0]  load_rd_q;
    logic [2:0]  load_funct3_q;
    logic [1:0]  load_offset_q;
    logic [31:0] rs1, rs2, imm, imm_i, imm_s, imm_b, imm_u, imm_j, alu_y;
    logic [31:0] pc_plus4, eff_addr, jump_target, branch_target;
    logic [6:0] opcode;
    logic [4:0] rd, rs1_idx, rs2_idx, shamt_i, shamt_r;
    logic [2:0] funct3;
    logic [6:0] funct7;
    logic branch_taken;
    logic alu_illegal;
    logic [11:0] csr_addr;
    logic [1:0]  csr_op;
    logic [31:0] csr_zimm, csr_src, csr_rdata, csr_wval;
    logic        csr_is_op, csr_do_read, csr_do_write, csr_ro, csr_valid, csr_illegal;
    logic [31:0] load_shifted;
    logic [31:0] irq_pending;
    logic        irq_take;
    logic [3:0]  irq_code;
    logic        is_m_op, md_start, md_done;
    logic [31:0] md_y;
    logic [4:0]  muldiv_rd_q;
    logic        csr_wr_mcycle, csr_wr_minstret;
    logic        pf_inflight, pf_valid, pf_err, pf_discard;
    logic [31:0] pf_data, exec_pf_addr, pf_data_now;
    logic        exec_pf_en, exec_launch_pf, pf_ready_now, pf_err_now;
    logic        jump_aligned, branch_aligned, eff_half_ok, eff_word_ok;
    integer n;

    assign opcode = instr[6:0];
    assign rd = instr[11:7];
    assign funct3 = instr[14:12];
    assign rs1_idx = instr[19:15];
    assign rs2_idx = instr[24:20];
    assign funct7 = instr[31:25];
    assign shamt_i = instr[24:20];
    assign shamt_r = rs2[4:0];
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
                        if (funct7 == 7'b0000000) alu_y = rs1 << shamt_i;
                        else alu_illegal = 1'b1;
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000) alu_y = rs1 >> shamt_i;
                        else if (funct7 == 7'b0100000) alu_y = $unsigned($signed(rs1) >>> shamt_i);
                        else alu_illegal = 1'b1;
                    end
                    default: alu_illegal = 1'b1;
                endcase
            end
            7'b0110011: begin                        // OP
                if (funct7 == 7'b0000001) begin
                    alu_illegal = 1'b0;
                end else begin
                    case (funct3)
                        3'b000: begin
                            if (funct7 == 7'b0000000) alu_y = rs1 + rs2;
                            else if (funct7 == 7'b0100000) alu_y = rs1 - rs2;
                            else alu_illegal = 1'b1;
                        end
                        3'b001: begin
                            if (funct7 == 7'b0000000) alu_y = rs1 << shamt_r;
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
                            if (funct7 == 7'b0000000) alu_y = rs1 >> shamt_r;
                            else if (funct7 == 7'b0100000) alu_y = $unsigned($signed(rs1) >>> shamt_r);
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

    assign mip = {20'b0, irq_ext, 3'b0, irq_timer, 3'b0, irq_soft, 3'b0};
    assign irq_pending = mip & mie;
    assign irq_take = mstatus[3] && (irq_pending != 32'b0);

    assign irq_code = irq_pending[11] ? 4'd11 :
                      irq_pending[3]  ? 4'd3  : 4'd7;

    assign is_m_op = (opcode == 7'b0110011) && (funct7 == 7'b0000001);
    assign md_start = (state == EXEC) && is_m_op;

    birthday_muldiv u_muldiv (
        .clk(clk), .rst_n(rst_n),
        .start(md_start), .op(funct3), .a(rs1), .b(rs2),
        .done(md_done), .y(md_y)
    );

    assign icache_inv = (state == EXEC) && (opcode == 7'b0001111) && (funct3 == 3'b001);
    assign csr_wr_mcycle = (state == EXEC) && csr_is_op && !csr_illegal && csr_do_write &&
                           ((csr_addr == 12'hB00) || (csr_addr == 12'hB80));
    assign csr_wr_minstret = (state == EXEC) && csr_is_op && !csr_illegal && csr_do_write &&
                             ((csr_addr == 12'hB02) || (csr_addr == 12'hB82));

    assign jump_aligned   = (jump_target[1:0] == 2'b00);
    assign branch_aligned = (branch_target[1:0] == 2'b00);
    assign eff_half_ok    = !eff_addr[0];
    assign eff_word_ok    = (eff_addr[1:0] == 2'b00);

    always_comb begin
        exec_pf_en   = 1'b0;
        exec_pf_addr = pc_plus4;
        case (opcode)
            7'b0110111, 7'b0010111, 7'b0010011, 7'b0110011: begin
                exec_pf_en   = !alu_illegal;
                exec_pf_addr = pc_plus4;
            end
            7'b1101111: begin
                exec_pf_en   = jump_aligned;
                exec_pf_addr = jump_target;
            end
            7'b1100111: begin
                exec_pf_en   = (funct3 == 3'b000) && jump_aligned;
                exec_pf_addr = jump_target;
            end
            7'b1100011: begin
                exec_pf_en   = !alu_illegal && !(branch_taken && !branch_aligned);
                exec_pf_addr = branch_taken ? branch_target : pc_plus4;
            end
            7'b0000011: begin
                case (funct3)
                    3'b000, 3'b100: exec_pf_en = 1'b1;
                    3'b001, 3'b101: exec_pf_en = eff_half_ok;
                    3'b010:         exec_pf_en = eff_word_ok;
                    default:        exec_pf_en = 1'b0;
                endcase
                exec_pf_addr = pc_plus4;
            end
            7'b0100011: begin
                case (funct3)
                    3'b000:  exec_pf_en = 1'b1;
                    3'b001:  exec_pf_en = eff_half_ok;
                    3'b010:  exec_pf_en = eff_word_ok;
                    default: exec_pf_en = 1'b0;
                endcase
                exec_pf_addr = pc_plus4;
            end
            7'b0001111: begin
                exec_pf_en   = (funct3 == 3'b000);
                exec_pf_addr = pc_plus4;
            end
            default: exec_pf_en = 1'b0;
        endcase
    end

    assign exec_launch_pf = (state == EXEC) && exec_pf_en && !irq_take && !pf_valid && !pf_inflight && !pf_discard && i_req_ready;
    assign pf_ready_now   = pf_valid || (pf_inflight && !pf_discard && i_resp_valid);
    assign pf_data_now    = pf_valid ? pf_data : i_resp_rdata;
    assign pf_err_now     = pf_valid ? pf_err  : i_resp_err;

    assign i_req_valid = ((state == FETCH_REQ) && !irq_take && !pf_valid && !pf_inflight && !pf_discard) ||
                         ((state == EXEC) && exec_pf_en && !irq_take && !pf_valid && !pf_inflight && !pf_discard);
    assign i_req_addr  = (state == EXEC) ? exec_pf_addr : pc;
    assign d_req_valid = (state == MEM_REQ);
    assign d_req_write = mem_write_q;
    assign d_req_addr = mem_addr_q;
    assign d_req_wdata = mem_wdata_q;
    assign d_req_wstrb = mem_wstrb_q;

    always_comb begin
        csr_valid = 1'b1;
        csr_rdata = 32'b0;
        case (csr_addr)
            12'h300: csr_rdata = mstatus;
            12'h301: csr_rdata = 32'h4000_1100; // misa: RV32IM
            12'h304: csr_rdata = mie;
            12'h305: csr_rdata = mtvec;
            12'h340: csr_rdata = mscratch;
            12'h341: csr_rdata = mepc;
            12'h342: csr_rdata = mcause;
            12'h343: csr_rdata = mtval;
            12'h344: csr_rdata = mip;
            12'hB00, 12'hC00: csr_rdata = mcycle_lo;
            12'hB80, 12'hC80: csr_rdata = mcycle_hi;
            12'hB02, 12'hC02: csr_rdata = minstret_lo;
            12'hB82, 12'hC82: csr_rdata = minstret_hi;
            12'hF11, 12'hF12, 12'hF13, 12'hF14: csr_rdata = 32'h0000_0000; // mvendorid, marchid, mimpid, mhartid = 0
            default: csr_valid = 1'b0;
        endcase
    end

    always_comb begin
        case (csr_op)
            2'b01:   csr_wval = csr_src;
            2'b10:   csr_wval = csr_rdata | csr_src;
            2'b11:   csr_wval = csr_rdata & ~csr_src;
            default: csr_wval = csr_rdata;
        endcase
    end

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
            mie <= 32'h0000_0000;
            mtvec <= 32'h0000_0000;
            mscratch <= 32'h0000_0000;
            mepc <= 32'h0000_0000;
            mcause <= 32'h0000_0000;
            mtval <= 32'h0000_0000;
            mcycle_cnt <= 64'd0;
            minstret_cnt <= 64'd0;
            mem_addr_q <= 0;
            mem_wdata_q <= 0;
            mem_pc_q <= 0;
            mem_wstrb_q <= 0;
            mem_write_q <= 0;
            load_rd_q <= 0;
            load_funct3_q <= 0;
            load_offset_q <= 0;
            muldiv_rd_q <= 0;
            pf_inflight <= 1'b0;
            pf_valid <= 1'b0;
            pf_err <= 1'b0;
            pf_discard <= 1'b0;
            pf_data <= 32'b0;
            for (n = 0; n < 32; n = n + 1) regs[n] <= 0;
        end else begin
            regs[0] <= 0;
            if (!csr_wr_mcycle)
                mcycle_cnt <= mcycle_cnt + 64'd1;
            if ((state != FETCH_WAIT) && pf_inflight && i_resp_valid) begin
                pf_inflight <= 1'b0;
                if (pf_discard) begin
                    pf_discard <= 1'b0;
                end else begin
                    pf_valid <= 1'b1;
                    pf_data  <= i_resp_rdata;
                    pf_err   <= i_resp_err;
                end
            end
            case (state)
                FETCH_REQ: begin
                    if (irq_take) begin
                        mepc <= pc;
                        mcause <= {1'b1, 27'b0, irq_code};
                        mtval <= 32'b0;
                        mstatus[7] <= mstatus[3];
                        mstatus[3] <= 1'b0;
                        pc <= {mtvec[31:2], 2'b00};
                        pf_valid <= 1'b0;
                        if (pf_inflight && !i_resp_valid)
                            pf_discard <= 1'b1;
                        state <= FETCH_REQ;
                    end else if (pf_ready_now) begin
                        pf_valid <= 1'b0;
                        if (pf_err_now) begin
                            mepc <= pc;
                            mcause <= 32'd1;
                            mtval <= pc;
                            mstatus[7] <= mstatus[3];
                            mstatus[3] <= 1'b0;
                            pc <= {mtvec[31:2], 2'b00};
                            state <= FETCH_REQ;
                        end else begin
                            instr <= pf_data_now;
                            state <= EXEC;
                        end
                    end else if (!pf_discard && !pf_inflight && i_req_ready) begin
                        state <= FETCH_WAIT;
                    end
                end
                FETCH_WAIT: if (i_resp_valid) begin
                    if (irq_take) begin
                        state <= FETCH_REQ;
                    end else if (i_resp_err) begin
                        mepc <= pc;
                        mcause <= 32'd1;
                        mtval <= pc;
                        mstatus[7] <= mstatus[3];
                        mstatus[3] <= 1'b0;
                        pc <= {mtvec[31:2], 2'b00};
                        state <= FETCH_REQ;
                    end else begin
                        instr <= i_resp_rdata;
                        state <= EXEC;
                    end
                end
                EXEC: begin
                    case (opcode)
                        7'b0110111, 7'b0010111, 7'b0010011, 7'b0110011: begin
                            if (is_m_op) begin
                                muldiv_rd_q <= rd;
                                if (exec_launch_pf) pf_inflight <= 1'b1;
                                state <= MULDIV_WAIT;
                            end else if (alu_illegal) begin
                                mepc <= pc;
                                mcause <= 32'd2;
                                mtval <= instr;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else begin
                                if (rd != 0) regs[rd] <= alu_y;
                                minstret_cnt <= minstret_cnt + 64'd1;
                                pc <= pc_plus4;
                                if (exec_launch_pf) state <= FETCH_WAIT;
                                else state <= FETCH_REQ;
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
                                minstret_cnt <= minstret_cnt + 64'd1;
                                pc <= jump_target;
                                if (exec_launch_pf) state <= FETCH_WAIT;
                                else state <= FETCH_REQ;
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
                                minstret_cnt <= minstret_cnt + 64'd1;
                                pc <= jump_target;
                                if (exec_launch_pf) state <= FETCH_WAIT;
                                else state <= FETCH_REQ;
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
                                minstret_cnt <= minstret_cnt + 64'd1;
                                pc <= branch_taken ? branch_target : pc_plus4;
                                if (exec_launch_pf) state <= FETCH_WAIT;
                                else state <= FETCH_REQ;
                            end
                        end
                        7'b0000011, 7'b0100011: begin
                            mem_addr_q <= eff_addr;
                            mem_pc_q <= pc;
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
                                        if (exec_launch_pf) pf_inflight <= 1'b1;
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
                                            if (exec_launch_pf) pf_inflight <= 1'b1;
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
                                            if (exec_launch_pf) pf_inflight <= 1'b1;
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
                                        if (exec_launch_pf) pf_inflight <= 1'b1;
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
                                            if (exec_launch_pf) pf_inflight <= 1'b1;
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
                                            if (exec_launch_pf) pf_inflight <= 1'b1;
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
                        7'b0001111: begin
                            if (funct3 == 3'b000 || funct3 == 3'b001) begin
                                minstret_cnt <= minstret_cnt + 64'd1;
                                pc <= pc_plus4;
                                if (exec_launch_pf) state <= FETCH_WAIT;
                                else state <= FETCH_REQ;
                            end else begin
                                mepc <= pc;
                                mcause <= 32'd2;
                                mtval <= instr;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end
                        end // FENCE / FENCE.I
                        7'b1110011: begin
                            if (csr_is_op) begin
                                if (csr_illegal) begin
                                    mepc <= pc;
                                    mcause <= 32'd2;
                                    mtval <= instr;
                                    mstatus[7] <= mstatus[3];
                                    mstatus[3] <= 1'b0;
                                    pc <= {mtvec[31:2], 2'b00};
                                    state <= FETCH_REQ;
                                end else begin
                                    if (csr_do_read && (rd != 5'd0))
                                        regs[rd] <= csr_rdata;
                                    if (!csr_wr_minstret)
                                        minstret_cnt <= minstret_cnt + 64'd1;
                                    if (csr_do_write) begin
                                        case (csr_addr)
                                            12'h300: mstatus  <= csr_wval & 32'h0000_0088;
                                            12'h301: ; // misa WARL
                                            12'h304: mie      <= csr_wval & 32'h0000_0888;
                                            12'h305: mtvec    <= {csr_wval[31:2], 2'b00};
                                            12'h340: mscratch <= csr_wval;
                                            12'h341: mepc     <= {csr_wval[31:2], 2'b00};
                                            12'h342: mcause   <= csr_wval;
                                            12'h343: mtval    <= csr_wval;
                                            12'h344: ; // mip driven by interrupt lines
                                            12'hB00: mcycle_cnt[31:0]    <= csr_wval;
                                            12'hB80: mcycle_cnt[63:32]   <= csr_wval;
                                            12'hB02: minstret_cnt[31:0]  <= csr_wval;
                                            12'hB82: minstret_cnt[63:32] <= csr_wval;
                                            default: ;
                                        endcase
                                    end
                                    pc <= pc_plus4;
                                    state <= FETCH_REQ;
                                end
                            end else if (instr == 32'h0000_0073) begin // ECALL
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
                                minstret_cnt <= minstret_cnt + 64'd1;
                                pc <= mepc;
                                mstatus[3] <= mstatus[7];
                                mstatus[7] <= 1'b1;
                                state <= FETCH_REQ;
                            end else if (instr == 32'h1050_0073) begin // WFI no-op
                                minstret_cnt <= minstret_cnt + 64'd1;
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
                    if (d_resp_err) begin
                        mepc <= mem_pc_q;
                        mcause <= mem_write_q ? 32'd7 : 32'd5;
                        mtval <= mem_addr_q;
                        mstatus[7] <= mstatus[3];
                        mstatus[3] <= 1'b0;
                        pc <= {mtvec[31:2], 2'b00};
                        pf_valid <= 1'b0;
                        if (pf_inflight && !i_resp_valid)
                            pf_discard <= 1'b1;
                        state <= FETCH_REQ;
                    end else if (!mem_write_q && !(load_funct3_q == 3'b000 || load_funct3_q == 3'b001 || load_funct3_q == 3'b010 || load_funct3_q == 3'b100 || load_funct3_q == 3'b101)) begin
                        pf_valid <= 1'b0;
                        if (pf_inflight && !i_resp_valid)
                            pf_discard <= 1'b1;
                        trap <= 1'b1;
                        state <= HALT;
                    end else begin
                        if (!mem_write_q && (load_rd_q != 0)) begin
                            case (load_funct3_q)
                                3'b000: regs[load_rd_q] <= {{24{load_shifted[7]}}, load_shifted[7:0]};
                                3'b001: regs[load_rd_q] <= {{16{load_shifted[15]}}, load_shifted[15:0]};
                                3'b010: regs[load_rd_q] <= d_resp_rdata;
                                3'b100: regs[load_rd_q] <= {24'b0, load_shifted[7:0]};
                                3'b101: regs[load_rd_q] <= {16'b0, load_shifted[15:0]};
                                default: ;
                            endcase
                        end
                        minstret_cnt <= minstret_cnt + 64'd1;
                        if (irq_take) begin
                            pf_valid <= 1'b0;
                            if (pf_inflight && !i_resp_valid)
                                pf_discard <= 1'b1;
                            state <= FETCH_REQ;
                        end else if (pf_ready_now) begin
                            pf_valid <= 1'b0;
                            if (pf_err_now) begin
                                mepc <= pc;
                                mcause <= 32'd1;
                                mtval <= pc;
                                mstatus[7] <= mstatus[3];
                                mstatus[3] <= 1'b0;
                                pc <= {mtvec[31:2], 2'b00};
                                state <= FETCH_REQ;
                            end else begin
                                instr <= pf_data_now;
                                state <= EXEC;
                            end
                        end else if (pf_inflight) begin
                            pf_inflight <= 1'b0;
                            state <= FETCH_WAIT;
                        end else begin
                            state <= FETCH_REQ;
                        end
                    end
                end
                MULDIV_WAIT: if (md_done) begin
                    if (muldiv_rd_q != 0) regs[muldiv_rd_q] <= md_y;
                    minstret_cnt <= minstret_cnt + 64'd1;
                    pc <= pc_plus4;
                    if (irq_take) begin
                        pf_valid <= 1'b0;
                        if (pf_inflight && !i_resp_valid)
                            pf_discard <= 1'b1;
                        state <= FETCH_REQ;
                    end else if (pf_ready_now) begin
                        pf_valid <= 1'b0;
                        if (pf_err_now) begin
                            mepc <= pc_plus4;
                            mcause <= 32'd1;
                            mtval <= pc_plus4;
                            mstatus[7] <= mstatus[3];
                            mstatus[3] <= 1'b0;
                            pc <= {mtvec[31:2], 2'b00};
                            state <= FETCH_REQ;
                        end else begin
                            instr <= pf_data_now;
                            state <= EXEC;
                        end
                    end else if (pf_inflight) begin
                        pf_inflight <= 1'b0;
                        state <= FETCH_WAIT;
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
