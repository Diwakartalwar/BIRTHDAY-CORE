`timescale 1ns/1ps
// BIRTHDAY-CORE: 2-wide in-order superscalar RV32IMA + Zicsr + Zifencei core.
//
// Microarchitecture:
//   - 5-stage pipeline (IF, ID, EX, MEM, WB) with dual-bank 64-bit I-cache fetch
//     and a 4-entry instruction buffer (ibuf).
//   - Pipe 0 (primary): full RV32IMA, CSRs, traps, branches/jumps, loads/stores,
//     1-cycle MUL* / leading-zero-skip DIV-REM, FENCE/FENCE.I.
//   - Pipe 1 (secondary): pairs any independent non-trapping RV32I ALU op
//     (LUI, AUIPC, OP-IMM, non-M OP) behind Pipe 0 with full forwarding
//     (MEM1 > MEM0 > WB1 > WB0 > regs), slot-swapped (ALU, MEM/BR/JAL/JALR),
//     or dual opposite-bank RAM (MEM, MEM) ((L,L),(S,S),(L,S),(S,L)) with
//     clean Pipe 1 miss/bank-conflict replay, dual commit (IPC up to 2.0),
//     and precise squashing on any Pipe 0 trap or redirect.
//   - Branch prediction: 64-entry 2-bit BHT + direct-mapped BTB + 16-entry RAS.
//   - Full d_req_ready backpressure support and decoupled IF stall.
module birthday_core #(
    parameter logic [31:0] HART_ID           = 32'd0,
    parameter integer      ENABLE_SUPERVISOR = 0,
    parameter integer      ENABLE_RVC_MISA   = 0,
    parameter integer      ENABLE_BITMANIP   = 1,
    parameter integer      ENABLE_PMP        = 1,
    parameter integer      NUM_PMP           = 16,
    parameter integer      ENABLE_TRIG       = 1,
    parameter integer      ENABLE_DEBUG      = 1,
    parameter integer      ENABLE_MISALIGNED_DATA = 1
) (
    input  logic        clk,
    input  logic        rst_n,
    output logic        i_req_valid,
    input  logic        i_req_ready,
    output logic [31:0] i_req_addr,
    input  logic        i_resp_valid,
    input  logic        i_resp_valid2,
    input  logic        i_resp_err,
    input  logic [31:0] i_resp_rdata,
    input  logic [31:0] i_resp_rdata2,

    output logic        d_req_valid,
    input  logic        d_req_ready,
    output logic        d_req_write,
    output logic [31:0] d_req_addr,
    output logic [31:0] d_req_wdata,
    output logic [3:0]  d_req_wstrb,
    output logic        d_req_bypass,
    output logic        d_req_is_lr,
    output logic        d_req_is_sc,
    output logic        d_req_lock,
    output logic        d_req_valid2,
    output logic        d_req_write2,
    output logic [31:0] d_req_addr2,
    output logic [31:0] d_req_wdata2,
    output logic [3:0]  d_req_wstrb2,
    input  logic        d_resp_valid,
    input  logic        d_resp_valid2,
    input  logic        d_resp_err,
    input  logic [31:0] d_resp_rdata,
    input  logic [31:0] d_resp_rdata2,

    output logic        icache_inv,
    output logic        sfence_vma,
    output logic [31:0] csr_satp,
    output logic [1:0]  csr_priv_mode,
    output logic        csr_mstatus_sum,
    output logic        csr_mstatus_mxr,
    input  logic        i_page_fault,
    input  logic        d_page_fault,

    input  logic        irq_timer,
    input  logic        irq_soft,
    input  logic        irq_ext,

    input  logic        dbg_halt_req,
    input  logic        dbg_resume_req,
    output logic        dbg_halted,
    input  logic        dbg_reg_req,
    input  logic        dbg_reg_write,
    input  logic [15:0] dbg_reg_addr,
    input  logic [31:0] dbg_reg_wdata,
    output logic [31:0] dbg_reg_rdata,
    output logic        dbg_reg_ready,

    output logic [31:0] pc_debug,
    output logic        trap
);
    // Compatibility state encoding observed by testbenches and coverage monitor
    localparam logic [2:0] S_FETCH_REQ   = 3'd0;
    localparam logic [2:0] S_FETCH_WAIT  = 3'd1;
    localparam logic [2:0] S_EXEC        = 3'd2;
    localparam logic [2:0] S_MEM_WAIT    = 3'd4;
    localparam logic [2:0] S_HALT        = 3'd5;
    localparam logic [2:0] S_MULDIV_WAIT = 3'd6;

    typedef enum logic [1:0] {CTRL_RUN, CTRL_IRQ_DRAIN, CTRL_IRQ_WAIT, CTRL_TRAP_ENTRY} ctrl_t;
    ctrl_t ctrl_state;

    typedef enum logic [1:0] {AMO_IDLE, AMO_RD_WAIT, AMO_WR_SEND, AMO_ERR} amo_t;
    amo_t amo_state;

    // Hardware misaligned load/store 2-beat state machine
    typedef enum logic [1:0] {MA_IDLE, MA_BEAT1_WAIT, MA_BEAT2_SEND} ma_t;
    ma_t         ma_state;
    logic [31:0] ma_lo_q;
    logic        ex_is_ma_ld, ex_is_ma_st, ex_is_ma_cross, ex_ma_busy;
    logic [7:0]  ex_ma_wstrb64;
    logic [63:0] ex_ma_wdata64;
    logic [63:0] mem_ma_shifted64;
    logic [31:0] mem_ma_load_val;
    logic        mem_is_ma_cross, mem_is_ma_cross_q;
    logic [31:0] mem_ma_lo_q;

    localparam logic [31:0] MISA_VAL     = ((ENABLE_SUPERVISOR != 0) ? 32'h4014_1101 : 32'h4000_1101) |
                                           ((ENABLE_RVC_MISA != 0)   ? 32'h0000_0004 : 32'h0000_0000);
    localparam logic [31:0] MSTATUS_MASK = (ENABLE_SUPERVISOR != 0) ? 32'h000C_19AA : 32'h0000_0088;
    localparam logic [31:0] SSTATUS_MASK = 32'h000C_0122; // MXR, SUM, SPP, SPIE, SIE
    localparam logic [31:0] MIE_MASK     = (ENABLE_SUPERVISOR != 0) ? 32'h0000_0AAA : 32'h0000_0888;
    localparam logic [31:0] SIE_MASK     = 32'h0000_0222;

    // Architectural state
    logic [31:0] regs [0:31];
    logic [31:0] mstatus, mie, mtvec, mscratch, mepc, mcause, mtval, mip;
    logic [31:0] medeleg, mideleg, stvec, sscratch, sepc, scause, stval, satp;
    logic [1:0]  priv_mode_q;
    logic        trap_to_s;
    logic [63:0] mcycle_cnt, minstret_cnt;
    logic [31:0] mcycle_lo, mcycle_hi, minstret_lo, minstret_hi;
    logic [31:0] next_pc_q;
    logic        halted_q;

    // PMP state (RV32: 16 entries, pmpcfg0..3 + pmpaddr0..15, grain G=0 / 4-byte)
    logic [7:0]  pmpcfg_q  [0:15];
    logic [31:0] pmpaddr_q [0:15];
    logic        ex_pmp_i_deny, ex_pmp_d_deny, ex1_pmp_d_deny, pmp_any_en;
    logic        ex_pmp_d_r_deny, ex_pmp_d_w_deny, ex1_pmp_d_r_deny, ex1_pmp_d_w_deny;
    integer      pmp_i;

    // Sdtrig hardware trigger state (1 mcontrol trigger, type=2)
    logic [31:0] tdata1_q, tdata2_q;
    logic        trig_priv_en, ex_trig_exec_hit, ex_trig_load_hit, ex_trig_store_hit;
    logic        ex_trig_hit, ex_trig_to_dbg;
    logic [31:0] ex_trig_tval;

    // Hardware debug mode state (RISC-V Debug Spec 0.13 minimal)
    logic [31:0] dcsr_q, dpc_q, dscratch0_q, dscratch1_q;
    logic        debug_mode_q, dbg_step_pending_q, dbg_ebreak_to_dbg;
    logic        dbg_halt_now, dbg_ex_enter, dbg_step_done;
    logic [31:0] dbg_csr_rdata;
    logic [11:0] dbg_csr_addr;
    logic [4:0]  dbg_gpr_idx;
    logic        dbg_is_gpr, dbg_is_csr;

    // Compatibility probe signals
    logic [2:0]  state;
    logic [31:0] pc;
    logic [31:0] instr;

    // Interrupt control
    logic [31:0] irq_pending;
    logic        irq_take;
    logic [3:0]  irq_code;

    // IF stage + 4-entry instruction buffer (ibuf)
    logic [31:0] if_pc, if_req_pc_q;
    logic        if_outstanding, if_req_poison_q;
    logic        if_issue, if_resp_good, if_resp_dual_good, if_skid_valid;

    logic [31:0] ib_pc   [0:3];
    logic [31:0] ib_data [0:3];
    logic        ib_err  [0:3];
    logic        ib_pf   [0:3];
    logic        ib_pt   [0:3];
    logic [31:0] ib_ptgt [0:3];
    logic [1:0]  ib_rd_ptr, ib_wr_ptr;
    logic [2:0]  ibuf_cnt;
    logic [2:0]  push_cnt, pop_cnt;
    logic [1:0]  ib_rd_next, ib_wr_next;
    logic        ib_byp0, ib_byp1_r0, ib_byp1_r1;
    logic        if_ras_fwd_call, if_ras_fwd_ret, if_ras_eff_valid;
    logic [3:0]  if_ras_eff_idx;
    logic [31:0] if_ras_eff_tgt;

    // 512-entry BTB + 512-entry gshare 2-bit PHT + 16-entry RAS
    logic [511:0] bp_valid_q, bp_is_ret_q, bp_is_cond_q;
    logic [20:0]  bp_tag_q    [0:511];
    logic [29:0]  bp_target_q [0:511];
    logic [1:0]   pht_ctr_q   [0:511];
    logic [8:0]   ghr_q;
    logic [29:0]  ras_stack_q [0:15];
    logic [3:0]   ras_sp_q, if_ras_idx, ras_top_idx;
    logic [4:0]   ras_cnt_q;
    logic [8:0]   if_bp_idx, if1_bp_idx, ex_bp_idx;
    logic [8:0]   if_pht_idx, if1_pht_idx, ex_pht_idx;
    logic         if_bp_raw_hit, if1_bp_raw_hit, if_ras_valid;
    logic         if_pred_taken, if_req_pred_taken_q;
    logic [31:0]  if_pred_tgt,   if_req_pred_tgt_q;
    logic [31:0]  if_req_pc1;
    logic         if_pred1_taken;
    logic [31:0]  if_pred1_tgt;
    logic         ex_rd_link, ex_rs1_link, ex_is_call, ex_is_ret;
    logic         ex_is_ctrl_cf, ex_bp_hit, ex_actual_taken;
    logic [31:0]  ex_actual_target;
    logic [8:0]   ex_ghr_q;
    logic         if_req_ghr_dummy;
    integer       bp_i, pht_i, ras_i, ib_i;

    // ID0 (Pipe 0 decode) — compatibility aliases id_valid, id_pc, id_instr
    logic        id_valid, id_fetch_err, id_fetch_pf, id_pred_taken;
    logic [31:0] id_pc, id_instr, id_pred_tgt;
    logic [6:0]  id_opcode, id_funct7;
    logic [4:0]  id_rd, id_rs1_idx, id_rs2_idx;
    logic [2:0]  id_funct3;
    logic [31:0] id_imm, id_imm_i, id_imm_u, id_imm_s, id_imm_b, id_imm_j;
    logic [31:0] id_rs1_raw, id_rs2_raw;
    logic        id_uses_rs1, id_uses_rs2, id_is_load, id_is_serial, id_writes_rd;

    // ID1 (Pipe 1 ALU decode)
    logic        id1_valid, id1_fetch_err, id1_pred_taken;
    logic [31:0] id1_pc, id1_instr;
    logic [6:0]  id1_opcode, id1_funct7;
    logic [4:0]  id1_rd, id1_rs1_idx, id1_rs2_idx;
    logic [2:0]  id1_funct3;
    logic [31:0] id1_imm, id1_imm_i, id1_imm_s, id1_imm_b, id1_imm_u, id1_imm_j;
    logic [31:0] id1_rs1_raw, id1_rs2_raw;
    logic        id_is_alu_simple, id_is_mem_simple, id1_is_mem_simple;
    logic        id1_uses_rs1, id1_uses_rs2, id1_writes_rd, id1_is_alu_simple, id1_is_swap_ok;
    logic        id1_load_use, intra_raw, intra_waw, can_pair_norm, can_pair_swap, can_pair_mem, can_dual_issue;

    // ID/EX pipeline registers — Pipe 0
    logic        ex_valid, ex_fetch_err, ex_fetch_pf, ex_pred_taken;
    logic [31:0] ex_pc, ex_instr, ex_imm, ex_rs1_val, ex_rs2_val, ex_pred_tgt;
    logic [6:0]  ex_opcode, ex_funct7;
    logic [4:0]  ex_rd, ex_rs1_idx, ex_rs2_idx;
    logic [2:0]  ex_funct3;
    logic        ex_is_serial;

    // ID/EX pipeline registers — Pipe 1
    logic        ex1_valid, ex1_swapped;
    logic        ex1_fwd_rs1_ex0, ex1_fwd_rs2_ex0;
    logic        ex0_fwd_rs1_ex1, ex0_fwd_rs2_ex1;
    logic [31:0] fwd_rs1_base, fwd_rs2_base, fwd1_rs1_base, fwd1_rs2_base;
    logic [31:0] ex1_pc, ex1_imm, ex1_rs1_val, ex1_rs2_val;
    logic [6:0]  ex1_opcode, ex1_funct7;
    logic [4:0]  ex1_rd, ex1_rs1_idx, ex1_rs2_idx;
    logic [2:0]  ex1_funct3;

    // EX0 combinational decode, forwarding, execution
    logic [31:0] fwd_rs1, fwd_rs2, ex_pc_plus4, ex_eff_addr, ex_jump_target, ex_branch_target;
    logic [4:0]  ex_shamt_i, ex_shamt_r;
    logic        ex_jump_aligned, ex_branch_aligned, ex_eff_half_ok, ex_eff_word_ok;
    logic [31:0] ex_alu_y;
    logic        ex_branch_taken, ex_alu_illegal;
    logic        ex_is_m_op, md_start, md_done, ex_md_busy, md_busy_q, md_done_q;
    logic [31:0] md_y, md_y_q;
    logic        ex_is_load, ex_is_store, ex_is_mem;
    logic        ex_is_amo, ex_is_lr, ex_is_sc, ex_is_amo_rmw, ex_amo_busy;
    logic        ex_mem_bypass, ex_mem_lock;
    logic [4:0]  ex_amo_funct5;
    logic [31:0] amo_old_q, ex_amo_new;
    logic [3:0]  ex_mem_wstrb;
    logic [31:0] ex_mem_wdata, mem_lb_sext, mem_lh_sext, mem_lb_zext, mem_lh_zext, mtvec_base;
    logic [1:0]  ex_eff_off;
    logic        ex_eff_off1;
    logic [11:0] ex_csr_addr;
    logic [1:0]  ex_csr_op;
    logic [31:0] ex_csr_zimm, ex_csr_src, ex_csr_rdata, ex_csr_wval;
    logic        ex_csr_is_op, ex_csr_do_read, ex_csr_do_write, ex_csr_ro, ex_csr_valid, ex_csr_illegal;
    logic        ex_is_ecall, ex_is_ebreak, ex_is_mret, ex_is_sret, ex_is_wfi, ex_is_fence, ex_is_fencei, ex_is_sfence_vma;
    logic        ex_wr_mcycle, ex_wr_minstret_lo, ex_wr_minstret_hi;
    logic        ex_rf_we;
    logic [31:0] ex_res;
    logic        ex_trap;
    logic [31:0] ex_mcause, ex_mtval;
    logic        ex_redirect;
    logic [31:0] ex_next_pc;

    // EX1 combinational forwarding, ALU & memory
    logic [31:0] fwd1_rs1, fwd1_rs2, ex1_alu_y;
    logic [4:0]  ex1_shamt_i, ex1_shamt_r;
    logic        ex1_is_load, ex1_is_store, ex1_is_mem, ex1_trap;
    logic [31:0] ex1_eff_addr, ex1_mem_wdata, ex1_mcause, ex1_mtval;
    logic [3:0]  ex1_mem_wstrb;
    logic [1:0]  ex1_eff_off;
    logic        ex1_eff_off1;

    // EX/MEM pipeline registers — Pipe 0
    logic        mem_valid, mem_is_mem, mem_is_store, mem_is_sc, mem_is_lock, mem_rf_we, mem_trap;
    logic        mem_wr_minstret_lo, mem_wr_minstret_hi;
    logic [31:0] mem_pc, mem_instr, mem_alu_res, mem_addr, mem_wdata, mem_mcause, mem_mtval, mem_next_pc, mem_csr_wval;
    logic [3:0]  mem_wstrb;
    logic [4:0]  mem_rd;
    logic [2:0]  mem_funct3;
    logic [1:0]  mem_offset;

    // EX/MEM pipeline registers — Pipe 1
    logic        mem1_valid, mem1_swapped, mem1_rf_we, mem1_is_mem, mem1_is_store, mem1_trap;
    logic [4:0]  mem1_rd;
    logic [2:0]  mem1_funct3;
    logic [1:0]  mem1_offset;
    logic [3:0]  mem1_wstrb;
    logic [31:0] mem1_pc, mem1_addr, mem1_wdata, mem1_mcause, mem1_mtval, mem1_alu_res, mem1_next_pc;

    // Pipe 1 memory replay & load completion
    logic        mem_replay_req_q, replay_d_issue_en, mem1_fast_issue_en, mem1_replay_now, mem_hold_ex;
    logic [31:0] mem1_load_shifted, mem1_lb_sext, mem1_lh_sext, mem1_lb_zext, mem1_lh_zext, mem1_load_val, mem1_wb_data;
    logic        ex_d_req_valid2;

    // MEM/WB pipeline registers — Pipe 0 & Pipe 1
    logic        wb_valid, wb_rf_we;
    logic [4:0]  wb_rd;
    logic [31:0] wb_wdata;
    logic        wb1_valid, wb1_rf_we;
    logic [4:0]  wb1_rd;
    logic [31:0] wb1_wdata;

    // MEM combinational completion & trap
    logic [31:0] mem_load_shifted, mem_load_val, mem_wb_data;
    logic        mem_load_funct3_bad, mem_trap_any, mem_commit_ok;
    logic [31:0] mem_final_mcause, mem_final_mtval;

    // Stall & control signals
    logic        stall_mem, stall_ex, load_use_stall, serial_drain_stall, d_issue_stall;
    logic        stall_id, stall_if;
    logic        flush_if_pipe, trap_commit, ex_redirect_now;
    logic        any_redirect, d_issue_en;

    integer n;

    // Interrupt detection
    assign mip         = {20'b0, irq_ext, 3'b0, irq_timer, 3'b0, irq_soft, 3'b0};
    assign irq_pending = mip & mie;
    assign irq_take    = mstatus[3] && (irq_pending != 32'b0);
    assign irq_code    = irq_pending[11] ? 4'd11 :
                         irq_pending[3]  ? 4'd3  : 4'd7;

    assign mcycle_lo   = mcycle_cnt[31:0];
    assign mcycle_hi   = mcycle_cnt[63:32];
    assign minstret_lo = minstret_cnt[31:0];
    assign minstret_hi = minstret_cnt[63:32];

    // -------------------------------------------------------------------------
    // IF Dual-Fetch Response & BTB/RAS Prediction
    // -------------------------------------------------------------------------
    assign ib_rd_next        = ib_rd_ptr + 2'd1;
    assign ib_wr_next        = ib_wr_ptr + 2'd1;
    assign if_skid_valid     = (ibuf_cnt != 3'd0);
    assign if_resp_good      = if_outstanding && i_resp_valid && !if_req_poison_q;
    assign if_resp_dual_good = if_resp_good && !if_req_pred_taken_q && i_resp_valid2 && !i_resp_err && (ibuf_cnt <= 3'd2);

    assign if_req_pc1     = if_req_pc_q + 32'd4;
    assign if1_bp_idx     = if_req_pc1[10:2];
    assign if1_pht_idx    = ghr_q ^ if_req_pc1[10:2];
    assign if1_bp_raw_hit = bp_valid_q[if1_bp_idx] && (bp_tag_q[if1_bp_idx] == if_req_pc1[31:11]);
    assign if_ras_idx     = ras_sp_q - 4'd1;
    assign ras_top_idx    = ras_sp_q - 4'd1;
    assign if_ras_valid   = (ras_cnt_q != 5'd0);
    // Speculative EX->IF RAS bypass for back-to-back call/ret
    assign if_ras_fwd_call  = (ctrl_state == CTRL_RUN) && ex_valid && !ex_fetch_err && !ex_trap && ex_is_call && !ex_is_ret;
    assign if_ras_fwd_ret   = (ctrl_state == CTRL_RUN) && ex_valid && !ex_fetch_err && !ex_trap && ex_is_ret && !ex_is_call;
    assign if_ras_eff_idx   = if_ras_fwd_ret ? (ras_sp_q - 4'd2) : if_ras_idx;
    assign if_ras_eff_valid = if_ras_fwd_call ? 1'b1 : (if_ras_fwd_ret ? (ras_cnt_q >= 5'd2) : if_ras_valid);
    assign if_ras_eff_tgt   = if_ras_fwd_call ? ex_pc_plus4 : {ras_stack_q[if_ras_eff_idx], 2'b00};
    assign if_pred1_taken = if1_bp_raw_hit && (bp_is_ret_q[if1_bp_idx] ? if_ras_eff_valid :
                                               (bp_is_cond_q[if1_bp_idx] ? pht_ctr_q[if1_pht_idx][1] : 1'b1));
    assign if_pred1_tgt   = (if1_bp_raw_hit && bp_is_ret_q[if1_bp_idx] && if_ras_eff_valid)
                            ? if_ras_eff_tgt
                            : {bp_target_q[if1_bp_idx], 2'b00};

    // Next fetch address (supports 2-word/cycle fetch streaming!)
    assign i_req_addr     = if_resp_dual_good
                            ? (if_pred1_taken ? if_pred1_tgt : (if_req_pc_q + 32'd8))
                            : if_pc;
    assign if_bp_idx      = i_req_addr[10:2];
    assign if_pht_idx     = ghr_q ^ i_req_addr[10:2];
    assign if_bp_raw_hit  = bp_valid_q[if_bp_idx] && (bp_tag_q[if_bp_idx] == i_req_addr[31:11]);
    assign if_pred_taken  = if_bp_raw_hit && (bp_is_ret_q[if_bp_idx] ? if_ras_eff_valid :
                                              (bp_is_cond_q[if_bp_idx] ? pht_ctr_q[if_pht_idx][1] : 1'b1));
    assign if_pred_tgt    = (if_bp_raw_hit && bp_is_ret_q[if_bp_idx] && if_ras_eff_valid)
                            ? if_ras_eff_tgt
                            : {bp_target_q[if_bp_idx], 2'b00};

    // -------------------------------------------------------------------------
    // ID0 Decode with zero-cycle IF->ID bypass & RF bypass (WB1 > WB0 > regs)
    // -------------------------------------------------------------------------
    assign ib_byp0       = (ibuf_cnt == 3'd0) && if_resp_good;
    assign ib_byp1_r0    = (ibuf_cnt == 3'd1) && if_resp_good;
    assign ib_byp1_r1    = (ibuf_cnt == 3'd0) && if_resp_dual_good;

    assign id_valid      = (ibuf_cnt != 3'd0) || if_resp_good;
    assign id_pc         = ib_byp0 ? if_req_pc_q         : ib_pc[ib_rd_ptr];
    assign id_instr      = ib_byp0 ? i_resp_rdata        : ib_data[ib_rd_ptr];
    assign id_fetch_err  = ib_byp0 ? i_resp_err          : ib_err[ib_rd_ptr];
    assign id_fetch_pf   = ib_byp0 ? i_page_fault        : ib_pf[ib_rd_ptr];
    assign id_pred_taken = ib_byp0 ? if_req_pred_taken_q : ib_pt[ib_rd_ptr];
    assign id_pred_tgt   = ib_byp0 ? if_req_pred_tgt_q   : ib_ptgt[ib_rd_ptr];

    assign id_opcode  = id_instr[6:0];
    assign id_rd      = id_instr[11:7];
    assign id_funct3  = id_instr[14:12];
    assign id_rs1_idx = id_instr[19:15];
    assign id_rs2_idx = id_instr[24:20];
    assign id_funct7  = id_instr[31:25];

    assign id_imm_i = {{20{id_instr[31]}}, id_instr[31:20]};
    assign id_imm_s = {{20{id_instr[31]}}, id_instr[31:25], id_instr[11:7]};
    assign id_imm_b = {{19{id_instr[31]}}, id_instr[31], id_instr[7], id_instr[30:25], id_instr[11:8], 1'b0};
    assign id_imm_u = {id_instr[31:12], 12'b0};
    assign id_imm_j = {{11{id_instr[31]}}, id_instr[31], id_instr[19:12], id_instr[20], id_instr[30:21], 1'b0};

    always_comb begin
        case (id_opcode)
            7'b0010011, 7'b0000011, 7'b1100111: id_imm = id_imm_i;
            7'b0100011:                         id_imm = id_imm_s;
            7'b1100011:                         id_imm = id_imm_b;
            7'b1101111:                         id_imm = id_imm_j;
            7'b0110111, 7'b0010111:             id_imm = id_imm_u;
            7'b0101111:                         id_imm = 32'b0;
            default:                            id_imm = 32'b0;
        endcase
    end

    assign id_is_load   = (id_opcode == 7'b0000011);
    assign id_is_serial = (id_opcode == 7'b1110011) || (id_opcode == 7'b0101111) ||
                          ((id_opcode == 7'b0001111) && (id_funct3 == 3'b001));
    assign id_uses_rs1  = (id_opcode == 7'b0010011) || (id_opcode == 7'b0110011) ||
                          (id_opcode == 7'b1100111) || (id_opcode == 7'b1100011) ||
                          (id_opcode == 7'b0000011) || (id_opcode == 7'b0100011) ||
                          (id_opcode == 7'b0101111) ||
                          ((id_opcode == 7'b1110011) && (id_funct3 != 3'b000) && !id_funct3[2]);
    assign id_uses_rs2  = (id_opcode == 7'b0110011) || (id_opcode == 7'b1100011) ||
                          (id_opcode == 7'b0100011) || (id_opcode == 7'b0101111);
    assign id_writes_rd = (id_opcode == 7'b0110111) || (id_opcode == 7'b0010111) ||
                          (id_opcode == 7'b0010011) || (id_opcode == 7'b0110011) ||
                          (id_opcode == 7'b1101111) || (id_opcode == 7'b1100111) ||
                          (id_opcode == 7'b0000011) || (id_opcode == 7'b0101111) ||
                          ((id_opcode == 7'b1110011) && (id_funct3 != 3'b000));

    assign id_rs1_raw = (id_rs1_idx == 5'd0) ? 32'b0 :
                        ((wb1_valid && wb1_rf_we && (wb1_rd == id_rs1_idx)) ? wb1_wdata :
                         ((wb_valid && wb_rf_we && (wb_rd == id_rs1_idx)) ? wb_wdata : regs[id_rs1_idx]));
    assign id_rs2_raw = (id_rs2_idx == 5'd0) ? 32'b0 :
                        ((wb1_valid && wb1_rf_we && (wb1_rd == id_rs2_idx)) ? wb1_wdata :
                         ((wb_valid && wb_rf_we && (wb_rd == id_rs2_idx)) ? wb_wdata : regs[id_rs2_idx]));

    // -------------------------------------------------------------------------
    // ID1 Decode (with IF->ID bypass) & Dual-Issue Pairing Rules
    // -------------------------------------------------------------------------
    assign id1_valid      = (ibuf_cnt >= 3'd2) || ib_byp1_r0 || ib_byp1_r1;
    assign id1_pc         = ib_byp1_r1 ? if_req_pc1     : (ib_byp1_r0 ? if_req_pc_q         : ib_pc[ib_rd_next]);
    assign id1_instr      = ib_byp1_r1 ? i_resp_rdata2  : (ib_byp1_r0 ? i_resp_rdata        : ib_data[ib_rd_next]);
    assign id1_fetch_err  = ib_byp1_r1 ? 1'b0           : (ib_byp1_r0 ? i_resp_err          : ib_err[ib_rd_next]);
    assign id1_pred_taken = ib_byp1_r1 ? if_pred1_taken : (ib_byp1_r0 ? if_req_pred_taken_q : ib_pt[ib_rd_next]);

    assign id1_opcode  = id1_instr[6:0];
    assign id1_rd      = id1_instr[11:7];
    assign id1_funct3  = id1_instr[14:12];
    assign id1_rs1_idx = id1_instr[19:15];
    assign id1_rs2_idx = id1_instr[24:20];
    assign id1_funct7  = id1_instr[31:25];

    assign id1_imm_i = {{20{id1_instr[31]}}, id1_instr[31:20]};
    assign id1_imm_s = {{20{id1_instr[31]}}, id1_instr[31:25], id1_instr[11:7]};
    assign id1_imm_b = {{19{id1_instr[31]}}, id1_instr[31], id1_instr[7], id1_instr[30:25], id1_instr[11:8], 1'b0};
    assign id1_imm_u = {id1_instr[31:12], 12'b0};
    assign id1_imm_j = {{11{id1_instr[31]}}, id1_instr[31], id1_instr[19:12], id1_instr[20], id1_instr[30:21], 1'b0};

    always_comb begin
        case (id1_opcode)
            7'b0010011, 7'b0000011, 7'b1100111: id1_imm = id1_imm_i;
            7'b0100011:                         id1_imm = id1_imm_s;
            7'b1100011:                         id1_imm = id1_imm_b;
            7'b1101111:                         id1_imm = id1_imm_j;
            7'b0110111, 7'b0010111:             id1_imm = id1_imm_u;
            default:                            id1_imm = 32'b0;
        endcase
    end

    assign id1_uses_rs1  = (id1_opcode == 7'b0010011) || (id1_opcode == 7'b0110011) ||
                           (id1_opcode == 7'b1100111) || (id1_opcode == 7'b1100011) ||
                           (id1_opcode == 7'b0000011) || (id1_opcode == 7'b0100011);
    assign id1_uses_rs2  = (id1_opcode == 7'b0110011) || (id1_opcode == 7'b1100011) ||
                           (id1_opcode == 7'b0100011);
    assign id1_writes_rd = (id1_opcode == 7'b0110111) || (id1_opcode == 7'b0010111) ||
                           (id1_opcode == 7'b0010011) || (id1_opcode == 7'b0110011) ||
                           (id1_opcode == 7'b1101111) || (id1_opcode == 7'b1100111) ||
                           (id1_opcode == 7'b0000011);

    always_comb begin
        id_is_alu_simple = 1'b0;
        case (id_opcode)
            7'b0110111, 7'b0010111: id_is_alu_simple = 1'b1;
            7'b0010011: begin
                case (id_funct3)
                    3'b000, 3'b010, 3'b011, 3'b100, 3'b110, 3'b111: id_is_alu_simple = 1'b1;
                    3'b001: id_is_alu_simple = (id_funct7 == 7'b0000000);
                    3'b101: id_is_alu_simple = (id_funct7 == 7'b0000000) || (id_funct7 == 7'b0100000);
                    default: id_is_alu_simple = 1'b0;
                endcase
            end
            7'b0110011: begin
                case (id_funct3)
                    3'b000, 3'b101: id_is_alu_simple = (id_funct7 == 7'b0000000) || (id_funct7 == 7'b0100000);
                    default:        id_is_alu_simple = (id_funct7 == 7'b0000000);
                endcase
            end
            default: id_is_alu_simple = 1'b0;
        endcase
    end

    always_comb begin
        id1_is_alu_simple = 1'b0;
        case (id1_opcode)
            7'b0110111, 7'b0010111: id1_is_alu_simple = 1'b1;
            7'b0010011: begin
                case (id1_funct3)
                    3'b000, 3'b010, 3'b011, 3'b100, 3'b110, 3'b111: id1_is_alu_simple = 1'b1;
                    3'b001: id1_is_alu_simple = (id1_funct7 == 7'b0000000);
                    3'b101: id1_is_alu_simple = (id1_funct7 == 7'b0000000) || (id1_funct7 == 7'b0100000);
                    default: id1_is_alu_simple = 1'b0;
                endcase
            end
            7'b0110011: begin
                case (id1_funct3)
                    3'b000, 3'b101: id1_is_alu_simple = (id1_funct7 == 7'b0000000) || (id1_funct7 == 7'b0100000);
                    default:        id1_is_alu_simple = (id1_funct7 == 7'b0000000);
                endcase
            end
            default: id1_is_alu_simple = 1'b0;
        endcase
    end

    assign id1_is_swap_ok = (id1_opcode == 7'b0000011) || (id1_opcode == 7'b0100011) ||
                            (id1_opcode == 7'b1100011) || (id1_opcode == 7'b1101111) ||
                            (id1_opcode == 7'b1100111);
    assign id_is_mem_simple = ((id_opcode == 7'b0000011) &&
                               ((id_funct3 == 3'b000) || (id_funct3 == 3'b001) || (id_funct3 == 3'b010) ||
                                (id_funct3 == 3'b100) || (id_funct3 == 3'b101))) ||
                              ((id_opcode == 7'b0100011) &&
                               ((id_funct3 == 3'b000) || (id_funct3 == 3'b001) || (id_funct3 == 3'b010)));
    assign id1_is_mem_simple = ((id1_opcode == 7'b0000011) &&
                                ((id1_funct3 == 3'b000) || (id1_funct3 == 3'b001) || (id1_funct3 == 3'b010) ||
                                 (id1_funct3 == 3'b100) || (id1_funct3 == 3'b101))) ||
                               ((id1_opcode == 7'b0100011) &&
                                ((id1_funct3 == 3'b000) || (id1_funct3 == 3'b001) || (id1_funct3 == 3'b010)));

    assign id1_rs1_raw = (id1_rs1_idx == 5'd0) ? 32'b0 :
                         ((wb1_valid && wb1_rf_we && (wb1_rd == id1_rs1_idx)) ? wb1_wdata :
                          ((wb_valid && wb_rf_we && (wb_rd == id1_rs1_idx)) ? wb_wdata : regs[id1_rs1_idx]));
    assign id1_rs2_raw = (id1_rs2_idx == 5'd0) ? 32'b0 :
                         ((wb1_valid && wb1_rf_we && (wb1_rd == id1_rs2_idx)) ? wb1_wdata :
                          ((wb_valid && wb_rf_we && (wb_rd == id1_rs2_idx)) ? wb_wdata : regs[id1_rs2_idx]));

    assign id1_load_use = (ex_valid && (ex_is_load || ex_is_sc) && (ex_rd != 5'd0) &&
                           ((id1_uses_rs1 && (id1_rs1_idx == ex_rd)) ||
                            (id1_uses_rs2 && (id1_rs2_idx == ex_rd)))) ||
                          (ex1_valid && ex1_is_load && (ex1_rd != 5'd0) &&
                           ((id1_uses_rs1 && (id1_rs1_idx == ex1_rd)) ||
                            (id1_uses_rs2 && (id1_rs2_idx == ex1_rd))));
    assign intra_raw    = id_writes_rd && (id_rd != 5'd0) &&
                          ((id1_uses_rs1 && (id1_rs1_idx == id_rd)) ||
                           (id1_uses_rs2 && (id1_rs2_idx == id_rd)));
    assign intra_waw    = id_writes_rd && id1_writes_rd && (id_rd != 5'd0) && (id_rd == id1_rd);

    // Normal pair: (id0 -> EX0, id1=ALU -> EX1); allow ALU->ALU RAW cascade
    assign can_pair_norm  = id1_valid && !id_fetch_err && !id1_fetch_err &&
                            !id_pred_taken && !id1_pred_taken &&
                            !id_is_serial && id1_is_alu_simple &&
                            !id1_load_use && (!intra_raw || id_is_alu_simple);
    // Swapped pair: (id1=MEM/BR/JAL/JALR -> EX0, id0=ALU -> EX1); allow ALU->MEM/BR/JALR RAW cascade
    assign can_pair_swap  = id1_valid && !id_fetch_err && !id1_fetch_err &&
                            !id_pred_taken && !id_is_serial &&
                            id_is_alu_simple && id1_is_swap_ok &&
                            !id1_load_use && !intra_waw;
    // Dual-MEM pair: (id0=L/S -> EX0, id1=L/S -> EX1); runtime bank/RAM check + clean replay on conflict/miss
    assign can_pair_mem   = id1_valid && !id_fetch_err && !id1_fetch_err &&
                            !id_pred_taken && !id1_pred_taken &&
                            !id_is_serial && id_is_mem_simple && id1_is_mem_simple &&
                            !id1_load_use && !intra_raw && !intra_waw;
    assign can_dual_issue = can_pair_norm || can_pair_swap || can_pair_mem;

    // -------------------------------------------------------------------------
    // EX Forwarding (MEM1 > MEM0 > WB1 > WB0 > latched ex_rs_val) + EX0<->EX1 cascade
    // -------------------------------------------------------------------------
    always_comb begin
        if (mem1_valid && !mem_trap_any && !mem1_is_mem && mem1_rf_we && (mem1_rd != 5'd0) && (mem1_rd == ex_rs1_idx))
            fwd_rs1_base = mem1_alu_res;
        else if (mem_valid && !mem_trap && !(mem_is_mem && (!mem_is_store || mem_is_sc)) && mem_rf_we && (mem_rd != 5'd0) && (mem_rd == ex_rs1_idx))
            fwd_rs1_base = mem_alu_res;
        else if (wb1_valid && wb1_rf_we && (wb1_rd != 5'd0) && (wb1_rd == ex_rs1_idx))
            fwd_rs1_base = wb1_wdata;
        else if (wb_valid && wb_rf_we && (wb_rd != 5'd0) && (wb_rd == ex_rs1_idx))
            fwd_rs1_base = wb_wdata;
        else
            fwd_rs1_base = ex_rs1_val;

        if (mem1_valid && !mem_trap_any && !mem1_is_mem && mem1_rf_we && (mem1_rd != 5'd0) && (mem1_rd == ex_rs2_idx))
            fwd_rs2_base = mem1_alu_res;
        else if (mem_valid && !mem_trap && !(mem_is_mem && (!mem_is_store || mem_is_sc)) && mem_rf_we && (mem_rd != 5'd0) && (mem_rd == ex_rs2_idx))
            fwd_rs2_base = mem_alu_res;
        else if (wb1_valid && wb1_rf_we && (wb1_rd != 5'd0) && (wb1_rd == ex_rs2_idx))
            fwd_rs2_base = wb1_wdata;
        else if (wb_valid && wb_rf_we && (wb_rd != 5'd0) && (wb_rd == ex_rs2_idx))
            fwd_rs2_base = wb_wdata;
        else
            fwd_rs2_base = ex_rs2_val;

        if (mem1_valid && !mem_trap_any && !mem1_is_mem && mem1_rf_we && (mem1_rd != 5'd0) && (mem1_rd == ex1_rs1_idx))
            fwd1_rs1_base = mem1_alu_res;
        else if (mem_valid && !mem_trap && !(mem_is_mem && (!mem_is_store || mem_is_sc)) && mem_rf_we && (mem_rd != 5'd0) && (mem_rd == ex1_rs1_idx))
            fwd1_rs1_base = mem_alu_res;
        else if (wb1_valid && wb1_rf_we && (wb1_rd != 5'd0) && (wb1_rd == ex1_rs1_idx))
            fwd1_rs1_base = wb1_wdata;
        else if (wb_valid && wb_rf_we && (wb_rd != 5'd0) && (wb_rd == ex1_rs1_idx))
            fwd1_rs1_base = wb_wdata;
        else
            fwd1_rs1_base = ex1_rs1_val;

        if (mem1_valid && !mem_trap_any && !mem1_is_mem && mem1_rf_we && (mem1_rd != 5'd0) && (mem1_rd == ex1_rs2_idx))
            fwd1_rs2_base = mem1_alu_res;
        else if (mem_valid && !mem_trap && !(mem_is_mem && (!mem_is_store || mem_is_sc)) && mem_rf_we && (mem_rd != 5'd0) && (mem_rd == ex1_rs2_idx))
            fwd1_rs2_base = mem_alu_res;
        else if (wb1_valid && wb1_rf_we && (wb1_rd != 5'd0) && (wb1_rd == ex1_rs2_idx))
            fwd1_rs2_base = wb1_wdata;
        else if (wb_valid && wb_rf_we && (wb_rd != 5'd0) && (wb_rd == ex1_rs2_idx))
            fwd1_rs2_base = wb_wdata;
        else
            fwd1_rs2_base = ex1_rs2_val;
    end

    // Acyclic EX0<->EX1 cascade (mutually exclusive: normal uses ex0->ex1, swapped uses ex1->ex0)
    assign fwd_rs1  = ex0_fwd_rs1_ex1 ? ex1_alu_y : fwd_rs1_base;
    assign fwd_rs2  = ex0_fwd_rs2_ex1 ? ex1_alu_y : fwd_rs2_base;
    assign fwd1_rs1 = ex1_fwd_rs1_ex0 ? ex_alu_y  : fwd1_rs1_base;
    assign fwd1_rs2 = ex1_fwd_rs2_ex0 ? ex_alu_y  : fwd1_rs2_base;

    // EX1 secondary ALU + memory address/alignment
    assign ex1_shamt_i  = ex1_rs2_idx;
    assign ex1_shamt_r  = fwd1_rs2[4:0];
    assign ex1_eff_addr = fwd1_rs1 + ex1_imm;
    assign ex1_eff_off  = ex1_eff_addr[1:0];
    assign ex1_eff_off1 = ex1_eff_addr[1];
    assign ex1_is_load  = ex1_valid && (ex1_opcode == 7'b0000011);
    assign ex1_is_store = ex1_valid && (ex1_opcode == 7'b0100011);
    assign ex1_is_mem   = ex1_is_load || ex1_is_store;
    always_comb begin
        ex1_mem_wstrb = 4'b0000;
        ex1_mem_wdata = fwd1_rs2 << ({ex1_eff_off, 3'b000});
        ex1_trap      = 1'b0;
        ex1_mcause    = 32'd0;
        ex1_mtval     = 32'd0;
        if (ex1_is_load) begin
            case (ex1_funct3)
                3'b001, 3'b101: if (ex1_eff_addr[0]) begin ex1_trap = 1'b1; ex1_mcause = 32'd4; ex1_mtval = ex1_eff_addr; end
                3'b010:         if (ex1_eff_addr[1:0] != 2'b00) begin ex1_trap = 1'b1; ex1_mcause = 32'd4; ex1_mtval = ex1_eff_addr; end
                default: ;
            endcase
        end else if (ex1_is_store) begin
            case (ex1_funct3)
                3'b000: ex1_mem_wstrb = 4'b0001 << ex1_eff_off;
                3'b001: if (ex1_eff_addr[0]) begin ex1_trap = 1'b1; ex1_mcause = 32'd6; ex1_mtval = ex1_eff_addr; end
                        else ex1_mem_wstrb = 4'b0011 << {ex1_eff_off1, 1'b0};
                3'b010: if (ex1_eff_addr[1:0] != 2'b00) begin ex1_trap = 1'b1; ex1_mcause = 32'd6; ex1_mtval = ex1_eff_addr; end
                        else ex1_mem_wstrb = 4'b1111;
                default: ;
            endcase
        end
    end
    always_comb begin
        ex1_alu_y = 32'b0;
        case (ex1_opcode)
            7'b0110111: ex1_alu_y = ex1_imm;
            7'b0010111: ex1_alu_y = ex1_pc + ex1_imm;
            7'b0010011: begin
                case (ex1_funct3)
                    3'b000: ex1_alu_y = fwd1_rs1 + ex1_imm;
                    3'b010: ex1_alu_y = ($signed(fwd1_rs1) < $signed(ex1_imm)) ? 32'd1 : 32'd0;
                    3'b011: ex1_alu_y = (fwd1_rs1 < ex1_imm) ? 32'd1 : 32'd0;
                    3'b100: ex1_alu_y = fwd1_rs1 ^ ex1_imm;
                    3'b110: ex1_alu_y = fwd1_rs1 | ex1_imm;
                    3'b111: ex1_alu_y = fwd1_rs1 & ex1_imm;
                    3'b001: ex1_alu_y = fwd1_rs1 << ex1_shamt_i;
                    3'b101: ex1_alu_y = (ex1_funct7 == 7'b0100000) ? $unsigned($signed(fwd1_rs1) >>> ex1_shamt_i) : (fwd1_rs1 >> ex1_shamt_i);
                    default: ex1_alu_y = 32'b0;
                endcase
            end
            7'b0110011: begin
                case (ex1_funct3)
                    3'b000: ex1_alu_y = (ex1_funct7 == 7'b0100000) ? (fwd1_rs1 - fwd1_rs2) : (fwd1_rs1 + fwd1_rs2);
                    3'b001: ex1_alu_y = fwd1_rs1 << ex1_shamt_r;
                    3'b010: ex1_alu_y = ($signed(fwd1_rs1) < $signed(fwd1_rs2)) ? 32'd1 : 32'd0;
                    3'b011: ex1_alu_y = (fwd1_rs1 < fwd1_rs2) ? 32'd1 : 32'd0;
                    3'b100: ex1_alu_y = fwd1_rs1 ^ fwd1_rs2;
                    3'b101: ex1_alu_y = (ex1_funct7 == 7'b0100000) ? $unsigned($signed(fwd1_rs1) >>> ex1_shamt_r) : (fwd1_rs1 >> ex1_shamt_r);
                    3'b110: ex1_alu_y = fwd1_rs1 | fwd1_rs2;
                    3'b111: ex1_alu_y = fwd1_rs1 & fwd1_rs2;
                    default: ex1_alu_y = 32'b0;
                endcase
            end
            default: ex1_alu_y = 32'b0;
        endcase
    end

    // EX0 primary ALU, branch, MULDIV, CSR, AMO
    assign ex_shamt_i       = ex_rs2_idx;
    assign ex_shamt_r       = fwd_rs2[4:0];
    assign ex_pc_plus4      = ex_pc + 32'd4;
    assign ex_eff_addr      = fwd_rs1 + ex_imm;
    assign ex_branch_target = ex_pc + ex_imm;
    assign ex_jump_target   = (ex_opcode == 7'b1100111) ? (ex_eff_addr & 32'hffff_fffe) : (ex_pc + ex_imm);

    assign ex_eff_off        = ex_eff_addr[1:0];
    assign ex_eff_off1       = ex_eff_addr[1];
    assign mtvec_base        = {mtvec[31:2], 2'b00};
    assign ex_jump_aligned   = (ENABLE_RVC_MISA != 0) ? !ex_jump_target[0]   : (ex_jump_target[1:0] == 2'b00);
    assign ex_branch_aligned = (ENABLE_RVC_MISA != 0) ? !ex_branch_target[0] : (ex_branch_target[1:0] == 2'b00);
    assign ex_eff_half_ok    = !ex_eff_addr[0];
    assign ex_eff_word_ok    = (ex_eff_addr[1:0] == 2'b00);

    // Misaligned load/store classification & 64-bit byte-aligned shift helpers
    assign ex_is_ma_ld = (ENABLE_MISALIGNED_DATA != 0) && ex_valid && !ex_fetch_err && (ex_opcode == 7'b0000011) &&
                         ((((ex_funct3 == 3'b001) || (ex_funct3 == 3'b101)) && ex_eff_addr[0]) ||
                          ((ex_funct3 == 3'b010) && (ex_eff_addr[1:0] != 2'b00)));
    assign ex_is_ma_st = (ENABLE_MISALIGNED_DATA != 0) && ex_valid && !ex_fetch_err && (ex_opcode == 7'b0100011) &&
                         (((ex_funct3 == 3'b001) && ex_eff_addr[0]) ||
                          ((ex_funct3 == 3'b010) && (ex_eff_addr[1:0] != 2'b00)));
    assign ex_ma_wstrb64 = ((ex_funct3 == 3'b001 || ex_funct3 == 3'b101) ? 8'h03 : 8'h0F) << ex_eff_off;
    assign ex_ma_wdata64 = {32'd0, fwd_rs2} << ({ex_eff_off, 3'b000});
    assign ex_is_ma_cross = (ex_is_ma_ld || ex_is_ma_st) && (ex_ma_wstrb64[7:4] != 4'b0000);
    assign ex_ma_busy     = ex_is_ma_cross && ((ma_state == MA_IDLE) || (ma_state == MA_BEAT1_WAIT));

    // Synthesizable Zbb bit-manipulation helper functions
    function automatic logic [31:0] bm_clz(input logic [31:0] x);
        integer bi; logic f;
        begin bm_clz = 32'd32; f = 1'b0; for (bi = 31; bi >= 0; bi = bi - 1) if (!f && x[bi]) begin bm_clz = 31 - bi; f = 1'b1; end end
    endfunction
    function automatic logic [31:0] bm_ctz(input logic [31:0] x);
        integer bi; logic f;
        begin bm_ctz = 32'd32; f = 1'b0; for (bi = 0; bi < 32; bi = bi + 1) if (!f && x[bi]) begin bm_ctz = bi; f = 1'b1; end end
    endfunction
    function automatic logic [31:0] bm_cpop(input logic [31:0] x);
        integer bi; logic [31:0] s;
        begin s = 32'd0; for (bi = 0; bi < 32; bi = bi + 1) s = s + {31'd0, x[bi]}; bm_cpop = s; end
    endfunction
    function automatic logic [31:0] bm_orc_b(input logic [31:0] x);
        begin
            bm_orc_b = {{8{|x[31:24]}}, {8{|x[23:16]}}, {8{|x[15:8]}}, {8{|x[7:0]}}};
        end
    endfunction
    function automatic logic [31:0] bm_rev8(input logic [31:0] x);
        begin bm_rev8 = {x[7:0], x[15:8], x[23:16], x[31:24]}; end
    endfunction
    function automatic logic [31:0] bm_rol(input logic [31:0] x, input logic [4:0] sh);
        begin bm_rol = (sh == 5'd0) ? x : ((x << sh) | (x >> (6'd32 - {1'b0, sh}))); end
    endfunction
    function automatic logic [31:0] bm_ror(input logic [31:0] x, input logic [4:0] sh);
        begin bm_ror = (sh == 5'd0) ? x : ((x >> sh) | (x << (6'd32 - {1'b0, sh}))); end
    endfunction

    always_comb begin
        ex_alu_y        = 32'b0;
        ex_branch_taken = 1'b0;
        ex_alu_illegal  = 1'b0;
        case (ex_opcode)
            7'b0110111: ex_alu_y = ex_imm;
            7'b0010111: ex_alu_y = ex_pc + ex_imm;
            7'b0010011: begin
                case (ex_funct3)
                    3'b000: ex_alu_y = fwd_rs1 + ex_imm;
                    3'b010: ex_alu_y = ($signed(fwd_rs1) < $signed(ex_imm)) ? 32'd1 : 32'd0;
                    3'b011: ex_alu_y = (fwd_rs1 < ex_imm) ? 32'd1 : 32'd0;
                    3'b100: ex_alu_y = fwd_rs1 ^ ex_imm;
                    3'b110: ex_alu_y = fwd_rs1 | ex_imm;
                    3'b111: ex_alu_y = fwd_rs1 & ex_imm;
                    3'b001: begin
                        if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 << ex_shamt_i;
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000) && (ex_rs2_idx == 5'd0)) ex_alu_y = bm_clz(fwd_rs1);
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000) && (ex_rs2_idx == 5'd1)) ex_alu_y = bm_ctz(fwd_rs1);
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000) && (ex_rs2_idx == 5'd2)) ex_alu_y = bm_cpop(fwd_rs1);
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000) && (ex_rs2_idx == 5'd4)) ex_alu_y = {{24{fwd_rs1[7]}}, fwd_rs1[7:0]};
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000) && (ex_rs2_idx == 5'd5)) ex_alu_y = {{16{fwd_rs1[15]}}, fwd_rs1[15:0]};
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0010100)) ex_alu_y = fwd_rs1 | (32'd1 << ex_shamt_i);  // BSETI
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100100)) ex_alu_y = fwd_rs1 & ~(32'd1 << ex_shamt_i); // BCLRI
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110100)) ex_alu_y = fwd_rs1 ^ (32'd1 << ex_shamt_i);  // BINVI
                        else ex_alu_illegal = 1'b1;
                    end
                    3'b101: begin
                        if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 >> ex_shamt_i;
                        else if (ex_funct7 == 7'b0100000) ex_alu_y = $unsigned($signed(fwd_rs1) >>> ex_shamt_i);
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000)) ex_alu_y = bm_ror(fwd_rs1, ex_shamt_i); // RORI
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0010100) && (ex_rs2_idx == 5'd7)) ex_alu_y = bm_orc_b(fwd_rs1); // ORC.B
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110100) && (ex_rs2_idx == 5'd24)) ex_alu_y = bm_rev8(fwd_rs1); // REV8
                        else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100100)) ex_alu_y = {31'd0, fwd_rs1[ex_shamt_i]}; // BEXTI
                        else ex_alu_illegal = 1'b1;
                    end
                    default: ex_alu_illegal = 1'b1;
                endcase
            end
            7'b0110011: begin
                if (ex_funct7 == 7'b0000001) begin
                    ex_alu_illegal = 1'b0;
                end else begin
                    case (ex_funct3)
                        3'b000: if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 + fwd_rs2;
                                else if (ex_funct7 == 7'b0100000) ex_alu_y = fwd_rs1 - fwd_rs2;
                                else ex_alu_illegal = 1'b1;
                        3'b001: if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 << ex_shamt_r;
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000)) ex_alu_y = bm_rol(fwd_rs1, ex_shamt_r); // ROL
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0010100)) ex_alu_y = fwd_rs1 | (32'd1 << ex_shamt_r); // BSET
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100100)) ex_alu_y = fwd_rs1 & ~(32'd1 << ex_shamt_r); // BCLR
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110100)) ex_alu_y = fwd_rs1 ^ (32'd1 << ex_shamt_r); // BINV
                                else ex_alu_illegal = 1'b1;
                        3'b010: if (ex_funct7 == 7'b0000000) ex_alu_y = ($signed(fwd_rs1) < $signed(fwd_rs2)) ? 32'd1 : 32'd0;
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0010000)) ex_alu_y = (fwd_rs1 << 1) + fwd_rs2; // SH1ADD
                                else ex_alu_illegal = 1'b1;
                        3'b011: if (ex_funct7 == 7'b0000000) ex_alu_y = (fwd_rs1 < fwd_rs2) ? 32'd1 : 32'd0; else ex_alu_illegal = 1'b1;
                        3'b100: if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 ^ fwd_rs2;
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100000)) ex_alu_y = ~(fwd_rs1 ^ fwd_rs2); // XNOR
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0010000)) ex_alu_y = (fwd_rs1 << 2) + fwd_rs2; // SH2ADD
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0000101)) ex_alu_y = ($signed(fwd_rs1) < $signed(fwd_rs2)) ? fwd_rs1 : fwd_rs2; // MIN
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0000100) && (ex_rs2_idx == 5'd0)) ex_alu_y = {16'd0, fwd_rs1[15:0]}; // ZEXT.H
                                else ex_alu_illegal = 1'b1;
                        3'b101: if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 >> ex_shamt_r;
                                else if (ex_funct7 == 7'b0100000) ex_alu_y = $unsigned($signed(fwd_rs1) >>> ex_shamt_r);
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0110000)) ex_alu_y = bm_ror(fwd_rs1, ex_shamt_r); // ROR
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0000101)) ex_alu_y = (fwd_rs1 < fwd_rs2) ? fwd_rs1 : fwd_rs2; // MINU
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100100)) ex_alu_y = {31'd0, fwd_rs1[ex_shamt_r]}; // BEXT
                                else ex_alu_illegal = 1'b1;
                        3'b110: if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 | fwd_rs2;
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100000)) ex_alu_y = fwd_rs1 | ~fwd_rs2; // ORN
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0010000)) ex_alu_y = (fwd_rs1 << 3) + fwd_rs2; // SH3ADD
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0000101)) ex_alu_y = ($signed(fwd_rs1) >= $signed(fwd_rs2)) ? fwd_rs1 : fwd_rs2; // MAX
                                else ex_alu_illegal = 1'b1;
                        3'b111: if (ex_funct7 == 7'b0000000) ex_alu_y = fwd_rs1 & fwd_rs2;
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0100000)) ex_alu_y = fwd_rs1 & ~fwd_rs2; // ANDN
                                else if ((ENABLE_BITMANIP != 0) && (ex_funct7 == 7'b0000101)) ex_alu_y = (fwd_rs1 >= fwd_rs2) ? fwd_rs1 : fwd_rs2; // MAXU
                                else ex_alu_illegal = 1'b1;
                        default: ex_alu_illegal = 1'b1;
                    endcase
                end
            end
            7'b1100011: begin
                case (ex_funct3)
                    3'b000: ex_branch_taken = (fwd_rs1 == fwd_rs2);
                    3'b001: ex_branch_taken = (fwd_rs1 != fwd_rs2);
                    3'b100: ex_branch_taken = ($signed(fwd_rs1) < $signed(fwd_rs2));
                    3'b101: ex_branch_taken = ($signed(fwd_rs1) >= $signed(fwd_rs2));
                    3'b110: ex_branch_taken = (fwd_rs1 < fwd_rs2);
                    3'b111: ex_branch_taken = (fwd_rs1 >= fwd_rs2);
                    default: ex_alu_illegal = 1'b1;
                endcase
            end
            default: ex_alu_y = 32'b0;
        endcase
    end

    // MULDIV in EX0
    assign ex_is_m_op = ex_valid && !ex_fetch_err && (ex_opcode == 7'b0110011) && (ex_funct7 == 7'b0000001);
    assign md_start   = ex_is_m_op && !md_busy_q && !md_done_q && !mem_trap_any;
    assign ex_md_busy = ex_is_m_op && !(md_done || md_done_q);

    birthday_muldiv u_muldiv (
        .clk(clk), .rst_n(rst_n),
        .start(md_start), .op(ex_funct3), .a(fwd_rs1), .b(fwd_rs2),
        .done(md_done), .y(md_y)
    );

    // PMP address-match & permission checker (combinational, grain G=0)
    function automatic logic pmp_match_addr(
        input logic [31:0] addr_w,
        input logic [31:0] entry_addr,
        input logic [31:0] prev_addr,
        input logic [1:0]  cfg_a
    );
        logic [31:0] napot_mask;
        begin
            case (cfg_a)
                2'b00:   pmp_match_addr = 1'b0; // OFF
                2'b01:   pmp_match_addr = (addr_w >= prev_addr) && (addr_w < entry_addr); // TOR
                2'b10:   pmp_match_addr = (addr_w == entry_addr); // NA4
                2'b11: begin // NAPOT
                    napot_mask = ~(entry_addr ^ (entry_addr + 32'd1));
                    pmp_match_addr = ((addr_w & napot_mask) == (entry_addr & napot_mask));
                end
                default: pmp_match_addr = 1'b0;
            endcase
        end
    endfunction

    function automatic logic pmp_check_deny(
        input logic [31:0] phys_addr,
        input logic        is_exec,
        input logic        is_write,
        input logic        is_read,
        input logic [1:0]  priv
    );
        logic [31:0] addr_w, prev_w;
        logic        matched, allow;
        logic [7:0]  cfg;
        integer      k;
        begin
            addr_w  = {2'b00, phys_addr[31:2]};
            matched = 1'b0;
            allow   = (priv == 2'b11); // Default: M-mode allow, S/U-mode deny
            for (k = 0; k < 16; k = k + 1) begin
                if (!matched && (k < NUM_PMP)) begin
                    prev_w = (k == 0) ? 32'd0 : pmpaddr_q[k - 1];
                    cfg    = pmpcfg_q[k];
                    if (pmp_match_addr(addr_w, pmpaddr_q[k], prev_w, cfg[4:3])) begin
                        matched = 1'b1;
                        if ((priv == 2'b11) && !cfg[7]) begin
                            allow = 1'b1; // Unlocked M-mode always permitted
                        end else begin
                            allow = (is_exec  && cfg[2]) ||
                                    (is_write && cfg[1]) ||
                                    (is_read  && cfg[0]);
                        end
                    end
                end
            end
            pmp_check_deny = !allow;
        end
    endfunction

    always_comb begin
        pmp_any_en = 1'b0;
        for (pmp_i = 0; pmp_i < 16; pmp_i = pmp_i + 1)
            if (pmp_i < NUM_PMP && pmpcfg_q[pmp_i][4:3] != 2'b00)
                pmp_any_en = 1'b1;
    end

    always_comb begin
        ex_pmp_i_deny    = 1'b0;
        ex_pmp_d_r_deny  = 1'b0;
        ex_pmp_d_w_deny  = 1'b0;
        ex1_pmp_d_r_deny = 1'b0;
        ex1_pmp_d_w_deny = 1'b0;
        if ((ENABLE_PMP != 0) && !debug_mode_q && (pmp_any_en || (priv_mode_q != 2'b11))) begin
            ex_pmp_i_deny    = pmp_check_deny(ex_pc, 1'b1, 1'b0, 1'b0, priv_mode_q);
            ex_pmp_d_r_deny  = pmp_check_deny(ex_eff_addr, 1'b0, 1'b0, 1'b1, priv_mode_q);
            ex_pmp_d_w_deny  = pmp_check_deny(ex_eff_addr, 1'b0, 1'b1, 1'b0, priv_mode_q);
            ex1_pmp_d_r_deny = pmp_check_deny(ex1_eff_addr, 1'b0, 1'b0, 1'b1, priv_mode_q);
            ex1_pmp_d_w_deny = pmp_check_deny(ex1_eff_addr, 1'b0, 1'b1, 1'b0, priv_mode_q);
        end
    end

    assign ex_pmp_d_deny  = (ex_is_store  && ex_pmp_d_w_deny)  || (ex_is_load  && ex_pmp_d_r_deny);
    assign ex1_pmp_d_deny = (ex1_is_store && ex1_pmp_d_w_deny) || (ex1_is_load && ex1_pmp_d_r_deny);

    // Sdtrig trigger matching (type=2 mcontrol, exact match)
    assign trig_priv_en = (priv_mode_q == 2'b11 && tdata1_q[6]) ||
                          (priv_mode_q == 2'b01 && tdata1_q[4]) ||
                          (priv_mode_q == 2'b00 && tdata1_q[3]);
    assign ex_trig_exec_hit  = (ENABLE_TRIG != 0) && !debug_mode_q && ex_valid && !ex_fetch_err &&
                               (tdata1_q[31:28] == 4'd2) && trig_priv_en && tdata1_q[2] && (ex_pc == tdata2_q);
    assign ex_trig_load_hit  = (ENABLE_TRIG != 0) && !debug_mode_q && ex_valid && !ex_fetch_err &&
                               (tdata1_q[31:28] == 4'd2) && trig_priv_en && tdata1_q[0] && (ex_opcode == 7'b0000011) && (ex_eff_addr == tdata2_q);
    assign ex_trig_store_hit = (ENABLE_TRIG != 0) && !debug_mode_q && ex_valid && !ex_fetch_err &&
                               (tdata1_q[31:28] == 4'd2) && trig_priv_en && tdata1_q[1] && (ex_opcode == 7'b0100011) && (ex_eff_addr == tdata2_q);
    assign ex_trig_hit       = ex_trig_exec_hit || ex_trig_load_hit || ex_trig_store_hit;
    assign ex_trig_tval      = ex_trig_exec_hit ? ex_pc : ex_eff_addr;
    assign ex_trig_to_dbg    = (ENABLE_DEBUG != 0) && ex_trig_hit && (tdata1_q[15:12] == 4'd1);
    assign dbg_ebreak_to_dbg = (ENABLE_DEBUG != 0) && !debug_mode_q && ex_valid && !ex_fetch_err && ex_is_ebreak &&
                               ((priv_mode_q == 2'b11 && dcsr_q[15]) ||
                                (priv_mode_q == 2'b01 && dcsr_q[13]) ||
                                (priv_mode_q == 2'b00 && dcsr_q[12]));
    assign dbg_ex_enter      = (ENABLE_DEBUG != 0) && (ctrl_state == CTRL_RUN) && !debug_mode_q && !mem_hold_ex && !stall_ex &&
                               !mem_trap_any && (ex_trig_to_dbg || dbg_ebreak_to_dbg);
    assign dbg_halt_now      = (ENABLE_DEBUG != 0) && (ctrl_state == CTRL_RUN) && !debug_mode_q && !halted_q &&
                               dbg_halt_req && !mem_valid && !ex_valid;
    assign dbg_halted        = debug_mode_q;

    // Debug abstract register access decoding
    assign dbg_is_gpr   = (dbg_reg_addr[15:5] == 11'h080); // 0x1000..0x101F
    assign dbg_is_csr   = (dbg_reg_addr[15:12] == 4'h0);   // 0x0000..0x0FFF
    assign dbg_gpr_idx  = dbg_reg_addr[4:0];
    assign dbg_csr_addr = dbg_reg_addr[11:0];

    always_comb begin
        dbg_csr_rdata = 32'd0;
        case (dbg_csr_addr)
            12'h300: dbg_csr_rdata = mstatus;
            12'h301: dbg_csr_rdata = MISA_VAL;
            12'h304: dbg_csr_rdata = mie;
            12'h305: dbg_csr_rdata = mtvec;
            12'h340: dbg_csr_rdata = mscratch;
            12'h341: dbg_csr_rdata = mepc;
            12'h342: dbg_csr_rdata = mcause;
            12'h343: dbg_csr_rdata = mtval;
            12'h344: dbg_csr_rdata = mip;
            12'h3A0: if (ENABLE_PMP != 0) dbg_csr_rdata = {pmpcfg_q[3],  pmpcfg_q[2],  pmpcfg_q[1],  pmpcfg_q[0]};
            12'h3A1: if (ENABLE_PMP != 0) dbg_csr_rdata = {pmpcfg_q[7],  pmpcfg_q[6],  pmpcfg_q[5],  pmpcfg_q[4]};
            12'h3A2: if (ENABLE_PMP != 0) dbg_csr_rdata = {pmpcfg_q[11], pmpcfg_q[10], pmpcfg_q[9],  pmpcfg_q[8]};
            12'h3A3: if (ENABLE_PMP != 0) dbg_csr_rdata = {pmpcfg_q[15], pmpcfg_q[14], pmpcfg_q[13], pmpcfg_q[12]};
            12'h3B0, 12'h3B1, 12'h3B2, 12'h3B3,
            12'h3B4, 12'h3B5, 12'h3B6, 12'h3B7,
            12'h3B8, 12'h3B9, 12'h3BA, 12'h3BB,
            12'h3BC, 12'h3BD, 12'h3BE, 12'h3BF:
                if (ENABLE_PMP != 0) dbg_csr_rdata = pmpaddr_q[dbg_csr_addr[3:0]];
            12'h7A0: dbg_csr_rdata = 32'd0;
            12'h7A1: if (ENABLE_TRIG != 0) dbg_csr_rdata = tdata1_q;
            12'h7A2: if (ENABLE_TRIG != 0) dbg_csr_rdata = tdata2_q;
            12'h7A4: if (ENABLE_TRIG != 0) dbg_csr_rdata = 32'h0000_0004;
            12'h7B0: dbg_csr_rdata = dcsr_q;
            12'h7B1: dbg_csr_rdata = dpc_q;
            12'h7B2: dbg_csr_rdata = dscratch0_q;
            12'h7B3: dbg_csr_rdata = dscratch1_q;
            12'hF14: dbg_csr_rdata = HART_ID;
            default: dbg_csr_rdata = 32'd0;
        endcase
    end

    assign dbg_reg_rdata = dbg_is_gpr ? ((dbg_gpr_idx == 5'd0) ? 32'd0 : regs[dbg_gpr_idx]) : dbg_csr_rdata;
    assign dbg_reg_ready = debug_mode_q && dbg_reg_req;

    // CSR decode in EX0
    assign ex_csr_addr     = ex_instr[31:20];
    assign ex_csr_op       = ex_funct3[1:0];
    assign ex_csr_zimm     = {27'b0, ex_rs1_idx};
    assign ex_csr_src      = ex_funct3[2] ? ex_csr_zimm : fwd_rs1;
    assign ex_csr_is_op    = (ex_opcode == 7'b1110011) && (ex_funct3 != 3'b000) && (ex_funct3 != 3'b100);
    assign ex_csr_do_read  = (ex_csr_op != 2'b01) || (ex_rd != 5'd0);
    assign ex_csr_do_write = (ex_csr_op == 2'b01) || (ex_rs1_idx != 5'd0);
    assign ex_csr_ro       = (ex_csr_addr[11:10] == 2'b11);
    assign ex_csr_illegal  = !ex_csr_valid || (ex_csr_ro && ex_csr_do_write);

    always_comb begin
        ex_csr_valid = 1'b1;
        ex_csr_rdata = 32'b0;
        case (ex_csr_addr)
            12'h100: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = mstatus & SSTATUS_MASK; else ex_csr_valid = 1'b0;
            12'h104: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = mie & mideleg & SIE_MASK; else ex_csr_valid = 1'b0;
            12'h105: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = stvec; else ex_csr_valid = 1'b0;
            12'h140: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = sscratch; else ex_csr_valid = 1'b0;
            12'h141: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = sepc; else ex_csr_valid = 1'b0;
            12'h142: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = scause; else ex_csr_valid = 1'b0;
            12'h143: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = stval; else ex_csr_valid = 1'b0;
            12'h144: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = mip & mideleg & SIE_MASK; else ex_csr_valid = 1'b0;
            12'h180: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = satp; else ex_csr_valid = 1'b0;
            12'h300: ex_csr_rdata = mstatus;
            12'h301: ex_csr_rdata = MISA_VAL;
            12'h302: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = medeleg; else ex_csr_valid = 1'b0;
            12'h303: if (ENABLE_SUPERVISOR != 0) ex_csr_rdata = mideleg; else ex_csr_valid = 1'b0;
            12'h304: ex_csr_rdata = mie;
            12'h305: ex_csr_rdata = mtvec;
            12'h340: ex_csr_rdata = mscratch;
            12'h341: ex_csr_rdata = mepc;
            12'h342: ex_csr_rdata = mcause;
            12'h343: ex_csr_rdata = mtval;
            12'h344: ex_csr_rdata = mip;
            12'h3A0: if (ENABLE_PMP != 0) ex_csr_rdata = {pmpcfg_q[3],  pmpcfg_q[2],  pmpcfg_q[1],  pmpcfg_q[0]};  else ex_csr_valid = 1'b0;
            12'h3A1: if (ENABLE_PMP != 0) ex_csr_rdata = {pmpcfg_q[7],  pmpcfg_q[6],  pmpcfg_q[5],  pmpcfg_q[4]};  else ex_csr_valid = 1'b0;
            12'h3A2: if (ENABLE_PMP != 0) ex_csr_rdata = {pmpcfg_q[11], pmpcfg_q[10], pmpcfg_q[9],  pmpcfg_q[8]};  else ex_csr_valid = 1'b0;
            12'h3A3: if (ENABLE_PMP != 0) ex_csr_rdata = {pmpcfg_q[15], pmpcfg_q[14], pmpcfg_q[13], pmpcfg_q[12]}; else ex_csr_valid = 1'b0;
            12'h3B0, 12'h3B1, 12'h3B2, 12'h3B3,
            12'h3B4, 12'h3B5, 12'h3B6, 12'h3B7,
            12'h3B8, 12'h3B9, 12'h3BA, 12'h3BB,
            12'h3BC, 12'h3BD, 12'h3BE, 12'h3BF:
                if (ENABLE_PMP != 0) ex_csr_rdata = pmpaddr_q[ex_csr_addr[3:0]]; else ex_csr_valid = 1'b0;
            12'h7A0: if (ENABLE_TRIG != 0) ex_csr_rdata = 32'd0;         else ex_csr_valid = 1'b0;
            12'h7A1: if (ENABLE_TRIG != 0) ex_csr_rdata = tdata1_q;      else ex_csr_valid = 1'b0;
            12'h7A2: if (ENABLE_TRIG != 0) ex_csr_rdata = tdata2_q;      else ex_csr_valid = 1'b0;
            12'h7A4: if (ENABLE_TRIG != 0) ex_csr_rdata = 32'h0000_0004; else ex_csr_valid = 1'b0;
            12'h7B0: if ((ENABLE_DEBUG != 0) && debug_mode_q) ex_csr_rdata = dcsr_q;      else ex_csr_valid = 1'b0;
            12'h7B1: if ((ENABLE_DEBUG != 0) && debug_mode_q) ex_csr_rdata = dpc_q;       else ex_csr_valid = 1'b0;
            12'h7B2: if ((ENABLE_DEBUG != 0) && debug_mode_q) ex_csr_rdata = dscratch0_q; else ex_csr_valid = 1'b0;
            12'h7B3: if ((ENABLE_DEBUG != 0) && debug_mode_q) ex_csr_rdata = dscratch1_q; else ex_csr_valid = 1'b0;
            12'hB00, 12'hC00: ex_csr_rdata = mcycle_lo;
            12'hB80, 12'hC80: ex_csr_rdata = mcycle_hi;
            12'hB02, 12'hC02: ex_csr_rdata = minstret_lo;
            12'hB82, 12'hC82: ex_csr_rdata = minstret_hi;
            12'hF11, 12'hF12, 12'hF13: ex_csr_rdata = 32'h0000_0000;
            12'hF14: ex_csr_rdata = HART_ID;
            default: ex_csr_valid = 1'b0;
        endcase
    end

    always_comb begin
        case (ex_csr_op)
            2'b01:   ex_csr_wval = ex_csr_src;
            2'b10:   ex_csr_wval = ex_csr_rdata | ex_csr_src;
            2'b11:   ex_csr_wval = ex_csr_rdata & ~ex_csr_src;
            default: ex_csr_wval = ex_csr_rdata;
        endcase
    end

    assign ex_is_ecall      = (ex_instr == 32'h0000_0073);
    assign ex_is_ebreak     = (ex_instr == 32'h0010_0073);
    assign ex_is_mret       = (ex_instr == 32'h3020_0073);
    assign ex_is_sret       = (ENABLE_SUPERVISOR != 0) && (ex_instr == 32'h1020_0073);
    assign ex_is_wfi        = (ex_instr == 32'h1050_0073);
    assign ex_is_fence      = (ex_opcode == 7'b0001111) && (ex_funct3 == 3'b000);
    assign ex_is_fencei     = (ex_opcode == 7'b0001111) && (ex_funct3 == 3'b001);
    assign ex_is_sfence_vma = (ENABLE_SUPERVISOR != 0) && (ex_opcode == 7'b1110011) &&
                              (ex_funct3 == 3'b000) && (ex_instr[31:25] == 7'b0001001);

    assign csr_satp        = satp;
    assign csr_priv_mode   = priv_mode_q;
    assign csr_mstatus_sum = mstatus[18];
    assign csr_mstatus_mxr = mstatus[19];
    assign sfence_vma      = (ctrl_state == CTRL_RUN) && ex_valid && !ex_fetch_err && ex_is_sfence_vma &&
                             !stall_ex && !mem_hold_ex && !mem_trap_any;

    assign ex_wr_mcycle      = ex_valid && !ex_fetch_err && (ex_opcode == 7'b1110011) && ex_csr_is_op && !ex_csr_illegal && ex_csr_do_write &&
                               ((ex_csr_addr == 12'hB00) || (ex_csr_addr == 12'hB80)) && !stall_ex && !mem_hold_ex && !mem_trap_any;
    assign ex_wr_minstret_lo = ex_valid && !ex_fetch_err && (ex_opcode == 7'b1110011) && ex_csr_is_op && !ex_csr_illegal && ex_csr_do_write &&
                               (ex_csr_addr == 12'hB02);
    assign ex_wr_minstret_hi = ex_valid && !ex_fetch_err && (ex_opcode == 7'b1110011) && ex_csr_is_op && !ex_csr_illegal && ex_csr_do_write &&
                               (ex_csr_addr == 12'hB82);

    assign icache_inv = (ctrl_state == CTRL_RUN) && ex_valid && !ex_fetch_err && ex_is_fencei && !mem_hold_ex && !mem_trap_any;

    assign ex_amo_funct5 = ex_instr[31:27];
    assign ex_is_amo     = ex_valid && !ex_fetch_err && (ex_opcode == 7'b0101111);
    always_comb begin
        case (ex_amo_funct5)
            5'b00001: ex_amo_new = fwd_rs2;
            5'b00000: ex_amo_new = amo_old_q + fwd_rs2;
            5'b00100: ex_amo_new = amo_old_q ^ fwd_rs2;
            5'b01100: ex_amo_new = amo_old_q & fwd_rs2;
            5'b01000: ex_amo_new = amo_old_q | fwd_rs2;
            5'b10000: ex_amo_new = ($signed(amo_old_q) < $signed(fwd_rs2)) ? amo_old_q : fwd_rs2;
            5'b10100: ex_amo_new = ($signed(amo_old_q) > $signed(fwd_rs2)) ? amo_old_q : fwd_rs2;
            5'b11000: ex_amo_new = (amo_old_q < fwd_rs2) ? amo_old_q : fwd_rs2;
            5'b11100: ex_amo_new = (amo_old_q > fwd_rs2) ? amo_old_q : fwd_rs2;
            default:  ex_amo_new = fwd_rs2;
        endcase
    end

    assign ex_bp_idx   = ex_pc[10:2];
    assign ex_pht_idx  = ex_ghr_q ^ ex_pc[10:2];
    assign ex_bp_hit   = bp_valid_q[ex_bp_idx] && (bp_tag_q[ex_bp_idx] == ex_pc[31:11]);
    assign ex_rd_link  = (ex_rd == 5'd1) || (ex_rd == 5'd5);
    assign ex_rs1_link = (ex_rs1_idx == 5'd1) || (ex_rs1_idx == 5'd5);
    assign ex_is_call  = ((ex_opcode == 7'b1101111) && ex_rd_link) ||
                         ((ex_opcode == 7'b1100111) && ex_rd_link && (!ex_rs1_link || (ex_rd != ex_rs1_idx)));
    assign ex_is_ret   = (ex_opcode == 7'b1100111) && ex_rs1_link && (!ex_rd_link || (ex_rd != ex_rs1_idx));

    // EX0 outcome, traps, redirects, D-cache request
    always_comb begin
        ex_is_load       = 1'b0;
        ex_is_store      = 1'b0;
        ex_is_lr         = 1'b0;
        ex_is_sc         = 1'b0;
        ex_is_amo_rmw    = 1'b0;
        ex_mem_bypass    = 1'b0;
        ex_mem_lock      = 1'b0;
        ex_mem_wstrb     = 4'b0;
        ex_mem_wdata     = fwd_rs2 << ({ex_eff_off, 3'b000});
        ex_rf_we         = 1'b0;
        ex_res           = ex_alu_y;
        ex_trap          = 1'b0;
        ex_mcause        = 32'd0;
        ex_mtval         = 32'd0;
        ex_redirect      = 1'b0;
        ex_next_pc       = ex_pc_plus4;
        ex_is_ctrl_cf    = 1'b0;
        ex_actual_taken  = 1'b0;
        ex_actual_target = ex_pc_plus4;

        if (ex_valid) begin
            if (ex_fetch_err) begin
                ex_trap   = 1'b1;
                ex_mcause = ((ENABLE_SUPERVISOR != 0) && ex_fetch_pf) ? 32'd12 : 32'd1;
                ex_mtval  = ex_pc;
            end else if ((ENABLE_PMP != 0) && ex_pmp_i_deny) begin
                ex_trap   = 1'b1;
                ex_mcause = 32'd1; // Instruction access fault (PMP)
                ex_mtval  = ex_pc;
            end else if ((ENABLE_TRIG != 0) && ex_trig_exec_hit && !ex_trig_to_dbg) begin
                ex_trap   = 1'b1;
                ex_mcause = 32'd3; // Breakpoint (Sdtrig execute trigger)
                ex_mtval  = ex_pc;
            end else begin
                case (ex_opcode)
                    7'b0110111, 7'b0010111, 7'b0010011: begin
                        if (ex_alu_illegal) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        else begin ex_rf_we = 1'b1; ex_res = ex_alu_y; end
                    end
                    7'b0110011: begin
                        if (ex_is_m_op) begin ex_rf_we = 1'b1; ex_res = md_done ? md_y : md_y_q; end
                        else if (ex_alu_illegal) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        else begin ex_rf_we = 1'b1; ex_res = ex_alu_y; end
                    end
                    7'b1101111: begin
                        if (!ex_jump_aligned) begin ex_trap = 1'b1; ex_mcause = 32'd0; ex_mtval = ex_jump_target; end
                        else begin
                            ex_rf_we = 1'b1; ex_res = ex_pc_plus4;
                            ex_is_ctrl_cf = 1'b1; ex_actual_taken = 1'b1;
                            ex_actual_target = ex_jump_target; ex_next_pc = ex_jump_target;
                            ex_redirect = !ex_pred_taken || (ex_pred_tgt != ex_jump_target);
                        end
                    end
                    7'b1100111: begin
                        if (ex_funct3 != 3'b000) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        else if (!ex_jump_aligned) begin ex_trap = 1'b1; ex_mcause = 32'd0; ex_mtval = ex_jump_target; end
                        else begin
                            ex_rf_we = 1'b1; ex_res = ex_pc_plus4;
                            ex_is_ctrl_cf = 1'b1; ex_actual_taken = 1'b1;
                            ex_actual_target = ex_jump_target; ex_next_pc = ex_jump_target;
                            ex_redirect = !ex_pred_taken || (ex_pred_tgt != ex_jump_target);
                        end
                    end
                    7'b1100011: begin
                        if (ex_alu_illegal) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        else if (ex_branch_taken && !ex_branch_aligned) begin ex_trap = 1'b1; ex_mcause = 32'd0; ex_mtval = ex_branch_target; end
                        else begin
                            ex_is_ctrl_cf = 1'b1; ex_actual_taken = ex_branch_taken;
                            ex_actual_target = ex_branch_taken ? ex_branch_target : ex_pc_plus4;
                            ex_next_pc = ex_actual_target;
                            ex_redirect = (ex_pred_taken != ex_branch_taken) ||
                                          (ex_branch_taken && (ex_pred_tgt != ex_branch_target));
                        end
                    end
                    7'b0000011: begin
                        case (ex_funct3)
                            3'b000, 3'b100: begin ex_is_load = 1'b1; ex_rf_we = 1'b1; end
                            3'b001, 3'b101: if (!ex_eff_half_ok && (ENABLE_MISALIGNED_DATA == 0)) begin ex_trap = 1'b1; ex_mcause = 32'd4; ex_mtval = ex_eff_addr; end
                                            else begin ex_is_load = 1'b1; ex_rf_we = 1'b1; end
                            3'b010:         if (!ex_eff_word_ok && (ENABLE_MISALIGNED_DATA == 0)) begin ex_trap = 1'b1; ex_mcause = 32'd4; ex_mtval = ex_eff_addr; end
                                            else begin ex_is_load = 1'b1; ex_rf_we = 1'b1; end
                            default:        begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        endcase
                    end
                    7'b0100011: begin
                        case (ex_funct3)
                            3'b000: begin ex_is_store = 1'b1; ex_mem_wstrb = 4'b0001 << ex_eff_off; end
                            3'b001: if (!ex_eff_half_ok && (ENABLE_MISALIGNED_DATA == 0)) begin ex_trap = 1'b1; ex_mcause = 32'd6; ex_mtval = ex_eff_addr; end
                                    else begin
                                        ex_is_store = 1'b1;
                                        ex_mem_wstrb = (ex_is_ma_cross && ma_state == MA_BEAT2_SEND) ? ex_ma_wstrb64[7:4] : ex_ma_wstrb64[3:0];
                                        ex_mem_wdata = (ex_is_ma_cross && ma_state == MA_BEAT2_SEND) ? ex_ma_wdata64[63:32] : ex_ma_wdata64[31:0];
                                    end
                            3'b010: if (!ex_eff_word_ok && (ENABLE_MISALIGNED_DATA == 0)) begin ex_trap = 1'b1; ex_mcause = 32'd6; ex_mtval = ex_eff_addr; end
                                    else begin
                                        ex_is_store = 1'b1;
                                        ex_mem_wstrb = (ex_is_ma_cross && ma_state == MA_BEAT2_SEND) ? ex_ma_wstrb64[7:4] : ex_ma_wstrb64[3:0];
                                        ex_mem_wdata = (ex_is_ma_cross && ma_state == MA_BEAT2_SEND) ? ex_ma_wdata64[63:32] : ex_ma_wdata64[31:0];
                                    end
                            default: begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        endcase
                    end
                    7'b0101111: begin
                        if (ex_funct3 != 3'b010) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                        else begin
                            case (ex_amo_funct5)
                                5'b00010: begin
                                    if (ex_rs2_idx != 5'd0) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                                    else if (!ex_eff_word_ok) begin ex_trap = 1'b1; ex_mcause = 32'd4; ex_mtval = ex_eff_addr; end
                                    else begin ex_is_load = 1'b1; ex_is_lr = 1'b1; ex_mem_bypass = 1'b1; ex_rf_we = 1'b1; end
                                end
                                5'b00011: begin
                                    if (!ex_eff_word_ok) begin ex_trap = 1'b1; ex_mcause = 32'd6; ex_mtval = ex_eff_addr; end
                                    else begin ex_is_store = 1'b1; ex_is_sc = 1'b1; ex_mem_bypass = 1'b1; ex_mem_wstrb = 4'b1111; ex_mem_wdata = fwd_rs2; ex_rf_we = 1'b1; end
                                end
                                5'b00001, 5'b00000, 5'b00100, 5'b01100, 5'b01000,
                                5'b10000, 5'b10100, 5'b11000, 5'b11100: begin
                                    if (!ex_eff_word_ok) begin ex_trap = 1'b1; ex_mcause = 32'd6; ex_mtval = ex_eff_addr; end
                                    else if (amo_state == AMO_ERR) begin ex_trap = 1'b1; ex_mcause = 32'd5; ex_mtval = ex_eff_addr; end
                                    else begin
                                        ex_is_amo_rmw = 1'b1; ex_mem_bypass = 1'b1; ex_mem_lock = 1'b1;
                                        ex_rf_we = 1'b1; ex_res = amo_old_q;
                                        if (amo_state == AMO_WR_SEND) begin ex_is_store = 1'b1; ex_mem_wstrb = 4'b1111; ex_mem_wdata = ex_amo_new; end
                                        else ex_is_load = 1'b1;
                                    end
                                end
                                default: begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                            endcase
                        end
                    end
                    7'b0001111: begin
                        if (ex_is_fence) begin end
                        else if (ex_is_fencei) begin ex_redirect = 1'b1; ex_next_pc = ex_pc_plus4; end
                        else begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                    end
                    7'b1110011: begin
                        if (ex_csr_is_op) begin
                            if (ex_csr_illegal) begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                            else begin ex_rf_we = ex_csr_do_read; ex_res = ex_csr_rdata; ex_redirect = 1'b1; ex_next_pc = ex_pc_plus4; end
                        end else if (ex_is_ecall)      begin ex_trap = 1'b1; ex_mcause = (ENABLE_SUPERVISOR != 0) ? ((priv_mode_q == 2'b00) ? 32'd8 : ((priv_mode_q == 2'b01) ? 32'd9 : 32'd11)) : 32'd11; ex_mtval = 32'd0; end
                        else if (ex_is_ebreak)         begin ex_trap = 1'b1; ex_mcause = 32'd3;  ex_mtval = ex_pc; end
                        else if (ex_is_mret)           begin ex_redirect = 1'b1; ex_next_pc = mepc; end
                        else if (ex_is_sret)           begin ex_redirect = 1'b1; ex_next_pc = sepc; end
                        else if (ex_is_sfence_vma)     begin ex_redirect = 1'b1; ex_next_pc = ex_pc_plus4; end
                        else if (ex_is_wfi)            begin ex_redirect = 1'b1; ex_next_pc = ex_pc_plus4; end
                        else begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                    end
                    default: begin ex_trap = 1'b1; ex_mcause = 32'd2; ex_mtval = ex_instr; end
                endcase
                if (!ex_trap && (ENABLE_TRIG != 0) && (ex_trig_load_hit || ex_trig_store_hit) && !ex_trig_to_dbg) begin
                    ex_trap   = 1'b1;
                    ex_mcause = 32'd3; // Breakpoint (Sdtrig load/store trigger)
                    ex_mtval  = ex_eff_addr;
                end else if (!ex_trap && (ENABLE_PMP != 0) &&
                             ((ex_is_store && ex_pmp_d_w_deny) || (ex_is_load && ex_pmp_d_r_deny))) begin
                    ex_trap   = 1'b1;
                    ex_mcause = ex_is_store ? 32'd7 : 32'd5; // Store/Load access fault (PMP)
                    ex_mtval  = ex_eff_addr;
                end
                if (!ex_trap && !ex_is_ctrl_cf && !ex_redirect && ex_pred_taken) begin
                    ex_redirect = 1'b1;
                    ex_next_pc  = ex_pc_plus4;
                end
            end
        end
    end

    assign ex_is_mem = ex_is_load || ex_is_store;

    // -------------------------------------------------------------------------
    // MEM Stage Completion & Single Commit Point (Pipe 0 + squashed/paired Pipe 1)
    // -------------------------------------------------------------------------
    assign mem_load_shifted = d_resp_rdata >> ({mem_offset, 3'b000});
    assign mem_lb_sext = {{24{mem_load_shifted[7]}},  mem_load_shifted[7:0]};
    assign mem_lh_sext = {{16{mem_load_shifted[15]}}, mem_load_shifted[15:0]};
    assign mem_lb_zext = {24'b0, mem_load_shifted[7:0]};
    assign mem_lh_zext = {16'b0, mem_load_shifted[15:0]};

    assign mem_ma_shifted64 = {d_resp_rdata, mem_ma_lo_q} >> ({mem_offset, 3'b000});
    always_comb begin
        mem_load_val        = 32'b0;
        mem_load_funct3_bad = 1'b0;
        case (mem_funct3)
            3'b000: mem_load_val = mem_lb_sext;
            3'b001: mem_load_val = mem_is_ma_cross_q ? {{16{mem_ma_shifted64[15]}}, mem_ma_shifted64[15:0]} : mem_lh_sext;
            3'b010: mem_load_val = mem_is_ma_cross_q ? mem_ma_shifted64[31:0] : d_resp_rdata;
            3'b100: mem_load_val = mem_lb_zext;
            3'b101: mem_load_val = mem_is_ma_cross_q ? {16'b0, mem_ma_shifted64[15:0]} : mem_lh_zext;
            default: mem_load_funct3_bad = 1'b1;
        endcase
    end

    assign mem_trap_any     = mem_valid && (mem_trap || (mem_is_mem && !mem_replay_req_q && d_resp_valid && (d_resp_err || ((ENABLE_SUPERVISOR != 0) && d_page_fault))));
    assign mem_final_mcause = mem_trap ? mem_mcause :
                              (((ENABLE_SUPERVISOR != 0) && d_page_fault) ? (mem_is_store ? 32'd15 : 32'd13)
                                                                          : (mem_is_store ? 32'd7  : 32'd5));
    assign trap_to_s        = (ENABLE_SUPERVISOR != 0) && (priv_mode_q != 2'b11) && medeleg[mem_final_mcause[4:0]];
    assign mem_final_mtval  = mem_trap ? mem_mtval  : mem_addr;
    assign mem_wb_data      = mem_is_sc ? d_resp_rdata :
                              ((mem_is_mem && !mem_is_store) ? mem_load_val : mem_alu_res);
    assign mem_commit_ok    = mem_valid && !mem_trap_any && (!mem_is_mem || (!mem_replay_req_q && d_resp_valid && !d_resp_err && (mem_is_store || !mem_load_funct3_bad)));

    // Pipe 1 load extension (dual-MEM fast path)
    assign mem1_load_shifted = d_resp_rdata2 >> ({mem1_offset, 3'b000});
    assign mem1_lb_sext      = {{24{mem1_load_shifted[7]}},  mem1_load_shifted[7:0]};
    assign mem1_lh_sext      = {{16{mem1_load_shifted[15]}}, mem1_load_shifted[15:0]};
    assign mem1_lb_zext      = {24'b0, mem1_load_shifted[7:0]};
    assign mem1_lh_zext      = {16'b0, mem1_load_shifted[15:0]};
    always_comb begin
        case (mem1_funct3)
            3'b000: mem1_load_val = mem1_lb_sext;
            3'b001: mem1_load_val = mem1_lh_sext;
            3'b010: mem1_load_val = d_resp_rdata2;
            3'b100: mem1_load_val = mem1_lb_zext;
            3'b101: mem1_load_val = mem1_lh_zext;
            default: mem1_load_val = 32'b0;
        endcase
    end
    assign mem1_wb_data    = (mem1_is_mem && !mem1_is_store) ? mem1_load_val : mem1_alu_res;
    assign mem1_replay_now = mem_valid && !stall_mem && mem_commit_ok && !mem_trap_any &&
                             mem1_valid && mem1_is_mem && !d_resp_valid2;

    // -------------------------------------------------------------------------
    // Pipeline Stalls, Flushes, Memory Interfaces
    // -------------------------------------------------------------------------
    assign ex_amo_busy        = ex_is_amo_rmw && ((amo_state == AMO_IDLE) || (amo_state == AMO_RD_WAIT));
    assign replay_d_issue_en  = !halted_q && mem_replay_req_q && mem_valid && mem_is_mem && !mem_trap;
    assign mem1_fast_issue_en = !halted_q && mem1_replay_now && !mem1_trap;
    assign stall_mem          = mem_valid && mem_is_mem && (mem_replay_req_q || !d_resp_valid);
    assign mem_hold_ex        = stall_mem || mem1_replay_now;
    assign d_issue_en         = (ctrl_state == CTRL_RUN) && !halted_q && !debug_mode_q && !dbg_ex_enter && ex_valid && ex_is_mem && !ex_trap &&
                                !mem_hold_ex && !trap_commit && (amo_state != AMO_RD_WAIT) && (amo_state != AMO_ERR) &&
                                (ma_state != MA_BEAT1_WAIT);
    assign ex_d_req_valid2    = d_issue_en && ex1_valid && ex1_is_mem && !ex1_trap && !ex1_pmp_d_deny &&
                                !ex_is_amo_rmw && !ex_is_lr && !ex_is_sc && !ex_is_ma_ld && !ex_is_ma_st &&
                                (ex_eff_addr[31:20] == 12'h000) && (ex1_eff_addr[31:20] == 12'h000) &&
                                ((!ex_is_store && !ex1_is_store) || (ex_eff_addr[2] != ex1_eff_addr[2]));
    assign d_issue_stall      = d_issue_en && !d_req_ready;
    assign stall_ex           = ex_md_busy || ex_amo_busy || ex_ma_busy || d_issue_stall;
    assign load_use_stall     = id_valid &&
                                ((ex_valid && (ex_is_load || ex_is_sc) && (ex_rd != 5'd0) &&
                                  ((id_uses_rs1 && (id_rs1_idx == ex_rd)) ||
                                   (id_uses_rs2 && (id_rs2_idx == ex_rd)))) ||
                                 (ex1_valid && ex1_is_load && (ex1_rd != 5'd0) &&
                                  ((id_uses_rs1 && (id_rs1_idx == ex1_rd)) ||
                                   (id_uses_rs2 && (id_rs2_idx == ex1_rd)))));
    assign serial_drain_stall = id_valid && id_is_serial && (ex_valid || ex1_valid || mem_valid || mem1_valid || wb_valid || wb1_valid);

    assign stall_id = halted_q || debug_mode_q || dbg_ex_enter || dbg_halt_req || (ctrl_state != CTRL_RUN) || mem_hold_ex || stall_ex || load_use_stall || serial_drain_stall;
    assign stall_if = debug_mode_q || dbg_halt_req || if_req_poison_q || irq_take ||
                      (ibuf_cnt >= 3'd3) ||
                      ((ibuf_cnt == 3'd2) && if_outstanding);

    assign trap_commit     = (ctrl_state == CTRL_RUN) && mem_trap_any;
    assign ex_redirect_now = (ctrl_state == CTRL_RUN) && !trap_commit && !dbg_ex_enter && !mem_hold_ex && !stall_ex && ex_valid && ex_redirect;
    assign flush_if_pipe   = trap_commit || dbg_ex_enter || ex_redirect_now ||
                             ((ctrl_state == CTRL_RUN) && irq_take && !ex_md_busy && !ex_amo_busy && !d_issue_stall && !mem_hold_ex && !mem_trap_any);
    assign any_redirect    = trap_commit || dbg_ex_enter || ex_redirect_now;

    assign i_req_valid = (ctrl_state == CTRL_RUN) && !halted_q && !debug_mode_q && !stall_if;
    assign if_issue    = i_req_valid && i_req_ready;

    assign d_req_valid  = replay_d_issue_en || mem1_fast_issue_en || d_issue_en;
    assign d_req_write  = replay_d_issue_en ? mem_is_store : (mem1_fast_issue_en ? mem1_is_store : ex_is_store);
    assign d_req_addr   = replay_d_issue_en ? mem_addr     : (mem1_fast_issue_en ? mem1_addr     :
                          ((ex_is_ma_cross && ma_state == MA_BEAT2_SEND) ? ({ex_eff_addr[31:2], 2'b00} + 32'd4) :
                           ((ex_is_ma_ld || ex_is_ma_st) ? {ex_eff_addr[31:2], 2'b00} : ex_eff_addr)));
    assign d_req_wdata  = replay_d_issue_en ? mem_wdata    : (mem1_fast_issue_en ? mem1_wdata    : ex_mem_wdata);
    assign d_req_wstrb  = replay_d_issue_en ? mem_wstrb    : (mem1_fast_issue_en ? mem1_wstrb    : ex_mem_wstrb);
    assign d_req_bypass = (replay_d_issue_en || mem1_fast_issue_en) ? 1'b0 : ex_mem_bypass;
    assign d_req_is_lr  = (replay_d_issue_en || mem1_fast_issue_en) ? 1'b0 : ex_is_lr;
    assign d_req_is_sc  = (replay_d_issue_en || mem1_fast_issue_en) ? 1'b0 : ex_is_sc;
    assign d_req_lock   = (replay_d_issue_en || mem1_fast_issue_en) ? 1'b0 : (ex_mem_lock || (mem_valid && mem_is_lock));
    assign d_req_valid2 = !replay_d_issue_en && !mem1_fast_issue_en && ex_d_req_valid2;
    assign d_req_write2 = ex1_is_store;
    assign d_req_addr2  = ex1_eff_addr;
    assign d_req_wdata2 = ex1_mem_wdata;
    assign d_req_wstrb2 = ex1_mem_wstrb;

    // ibuf push/pop counts
    always_comb begin
        push_cnt = 3'd0;
        if ((ctrl_state == CTRL_RUN) && !halted_q && !ex_redirect_now && !trap_commit) begin
            if (if_resp_dual_good) push_cnt = 3'd2;
            else if (if_resp_good) push_cnt = 3'd1;
        end
        pop_cnt = 3'd0;
        if ((ctrl_state == CTRL_RUN) && !halted_q && !ex_redirect_now && !trap_commit && !stall_id && id_valid) begin
            pop_cnt = can_dual_issue ? 3'd2 : 3'd1;
        end
    end

    // Compatibility observability signals
    always_comb begin
        if (halted_q) begin
            state = S_HALT; pc = mem_pc; instr = mem_instr;
        end else if (ctrl_state == CTRL_IRQ_WAIT) begin
            state = S_FETCH_REQ; pc = next_pc_q; instr = 32'h0000_0013;
        end else if (ctrl_state == CTRL_TRAP_ENTRY) begin
            state = S_FETCH_REQ; pc = mtvec_base; instr = 32'h0000_0013;
        end else if (ex_is_m_op) begin
            state = S_MULDIV_WAIT; pc = ex_pc; instr = ex_instr;
        end else if (mem_valid && (!mem_is_mem || (!mem_replay_req_q && d_resp_valid))) begin
            state = S_EXEC; pc = mem_pc; instr = mem_instr;
        end else if (mem_valid && mem_is_mem && (mem_replay_req_q || !d_resp_valid)) begin
            state = S_MEM_WAIT; pc = mem_pc; instr = mem_instr;
        end else begin
            state = S_FETCH_WAIT;
            pc    = ex_valid ? ex_pc : (id_valid ? id_pc : if_pc);
            instr = 32'h0000_0013;
        end
    end
    assign pc_debug = pc;

    // -------------------------------------------------------------------------
    // Sequential Pipeline & Architectural State
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl_state      <= CTRL_RUN;
            amo_state       <= AMO_IDLE;
            amo_old_q       <= 32'd0;
            ma_state        <= MA_IDLE;
            ma_lo_q         <= 32'd0;
            mem_is_ma_cross_q <= 1'b0;
            mem_ma_lo_q     <= 32'd0;
            halted_q        <= 1'b0;
            trap            <= 1'b0;
            mstatus         <= 32'd0;
            mie             <= 32'd0;
            mtvec           <= 32'd0;
            mscratch        <= 32'd0;
            medeleg         <= 32'd0;
            mideleg         <= 32'd0;
            stvec           <= 32'd0;
            sscratch        <= 32'd0;
            sepc            <= 32'd0;
            scause          <= 32'd0;
            stval           <= 32'd0;
            satp            <= 32'd0;
            priv_mode_q     <= 2'b11;
            mepc            <= 32'd0;
            mcause          <= 32'd0;
            mtval           <= 32'd0;
            for (pmp_i = 0; pmp_i < 16; pmp_i = pmp_i + 1) begin
                pmpcfg_q[pmp_i]  <= 8'd0;
                pmpaddr_q[pmp_i] <= 32'd0;
            end
            tdata1_q        <= 32'h2000_0000; // type=2 (mcontrol), disabled
            tdata2_q        <= 32'd0;
            dcsr_q          <= 32'h4000_0003; // xdebugver=4, prv=M
            dpc_q           <= 32'd0;
            dscratch0_q     <= 32'd0;
            dscratch1_q     <= 32'd0;
            debug_mode_q    <= 1'b0;
            dbg_step_pending_q <= 1'b0;
            mcycle_cnt      <= 64'd0;
            minstret_cnt    <= 64'd0;
            next_pc_q       <= 32'd0;
            if_pc           <= 32'd0;
            if_req_pc_q     <= 32'd0;
            if_outstanding  <= 1'b0;
            if_req_poison_q <= 1'b0;
            if_req_pred_taken_q <= 1'b0;
            if_req_pred_tgt_q   <= 32'd0;
            ib_rd_ptr       <= 2'd0;
            ib_wr_ptr       <= 2'd0;
            ibuf_cnt        <= 3'd0;
            for (ib_i = 0; ib_i < 4; ib_i = ib_i + 1) begin
                ib_pc[ib_i]   <= 32'd0;
                ib_data[ib_i] <= 32'h0000_0013;
                ib_err[ib_i]  <= 1'b0;
                ib_pf[ib_i]   <= 1'b0;
                ib_pt[ib_i]   <= 1'b0;
                ib_ptgt[ib_i] <= 32'd0;
            end
            bp_valid_q      <= 512'd0;
            bp_is_ret_q     <= 512'd0;
            bp_is_cond_q    <= 512'd0;
            ghr_q           <= 9'd0;
            ex_ghr_q        <= 9'd0;
            ras_sp_q        <= 4'd0;
            ras_cnt_q       <= 5'd0;
            for (bp_i = 0; bp_i < 512; bp_i = bp_i + 1) begin
                bp_tag_q[bp_i]    <= 21'd0;
                bp_target_q[bp_i] <= 30'd0;
            end
            for (pht_i = 0; pht_i < 512; pht_i = pht_i + 1)
                pht_ctr_q[pht_i]  <= 2'b01;
            for (ras_i = 0; ras_i < 16; ras_i = ras_i + 1)
                ras_stack_q[ras_i] <= 30'd0;
            ex_valid        <= 1'b0;
            ex_fetch_err    <= 1'b0;
            ex_fetch_pf     <= 1'b0;
            ex_pred_taken   <= 1'b0;
            ex_pred_tgt     <= 32'd0;
            ex_pc           <= 32'd0;
            ex_instr        <= 32'h0000_0013;
            ex_imm          <= 32'd0;
            ex_rs1_val      <= 32'd0;
            ex_rs2_val      <= 32'd0;
            ex_opcode       <= 7'b0010011;
            ex_funct7       <= 7'd0;
            ex_rd           <= 5'd0;
            ex_rs1_idx      <= 5'd0;
            ex_rs2_idx      <= 5'd0;
            ex_funct3       <= 3'd0;
            ex_is_serial    <= 1'b0;
            ex1_valid       <= 1'b0;
            ex1_swapped     <= 1'b0;
            ex1_fwd_rs1_ex0 <= 1'b0;
            ex1_fwd_rs2_ex0 <= 1'b0;
            ex0_fwd_rs1_ex1 <= 1'b0;
            ex0_fwd_rs2_ex1 <= 1'b0;
            ex1_pc          <= 32'd0;
            ex1_imm         <= 32'd0;
            ex1_rs1_val     <= 32'd0;
            ex1_rs2_val     <= 32'd0;
            ex1_opcode      <= 7'b0010011;
            ex1_funct7      <= 7'd0;
            ex1_rd          <= 5'd0;
            ex1_rs1_idx     <= 5'd0;
            ex1_rs2_idx     <= 5'd0;
            ex1_funct3      <= 3'd0;
            md_busy_q       <= 1'b0;
            md_done_q       <= 1'b0;
            md_y_q          <= 32'd0;
            mem_valid       <= 1'b0;
            mem_is_mem      <= 1'b0;
            mem_is_store    <= 1'b0;
            mem_is_sc       <= 1'b0;
            mem_is_lock     <= 1'b0;
            mem_rf_we       <= 1'b0;
            mem_trap        <= 1'b0;
            mem_wr_minstret_lo <= 1'b0;
            mem_wr_minstret_hi <= 1'b0;
            mem_pc          <= 32'd0;
            mem_instr       <= 32'h0000_0013;
            mem_alu_res     <= 32'd0;
            mem_addr        <= 32'd0;
            mem_wdata       <= 32'd0;
            mem_wstrb       <= 4'd0;
            mem_mcause      <= 32'd0;
            mem_mtval       <= 32'd0;
            mem_next_pc     <= 32'd0;
            mem_csr_wval    <= 32'd0;
            mem_rd          <= 5'd0;
            mem_funct3      <= 3'd0;
            mem_offset      <= 2'd0;
            mem1_valid      <= 1'b0;
            mem1_swapped    <= 1'b0;
            mem1_rf_we      <= 1'b0;
            mem1_is_mem     <= 1'b0;
            mem1_is_store   <= 1'b0;
            mem1_trap       <= 1'b0;
            mem1_rd         <= 5'd0;
            mem1_funct3     <= 3'd0;
            mem1_offset     <= 2'd0;
            mem1_wstrb      <= 4'd0;
            mem1_pc         <= 32'd0;
            mem1_addr       <= 32'd0;
            mem1_wdata      <= 32'd0;
            mem1_mcause     <= 32'd0;
            mem1_mtval      <= 32'd0;
            mem1_alu_res    <= 32'd0;
            mem1_next_pc    <= 32'd0;
            mem_replay_req_q <= 1'b0;
            wb_valid        <= 1'b0;
            wb_rf_we        <= 1'b0;
            wb_rd           <= 5'd0;
            wb_wdata        <= 32'd0;
            wb1_valid       <= 1'b0;
            wb1_rf_we       <= 1'b0;
            wb1_rd          <= 5'd0;
            wb1_wdata       <= 32'd0;
            for (n = 0; n < 32; n = n + 1) regs[n] <= 32'd0;
        end else if (debug_mode_q) begin
            // In Debug Mode: core pipeline frozen; handle abstract GPR/CSR access & resume
            regs[0] <= 32'd0;
            wb_valid <= 1'b0; wb_rf_we <= 1'b0;
            wb1_valid <= 1'b0; wb1_rf_we <= 1'b0;
            if (if_outstanding && i_resp_valid) begin
                if_outstanding <= 1'b0;
                if_req_poison_q <= 1'b0;
            end
            if (dbg_reg_req && dbg_reg_write) begin
                if (dbg_is_gpr) begin
                    if (dbg_gpr_idx != 5'd0) regs[dbg_gpr_idx] <= dbg_reg_wdata;
                end else if (dbg_is_csr) begin
                    case (dbg_csr_addr)
                        12'h300: mstatus     <= dbg_reg_wdata & MSTATUS_MASK;
                        12'h304: mie         <= dbg_reg_wdata & MIE_MASK;
                        12'h305: mtvec       <= {dbg_reg_wdata[31:2], 2'b00};
                        12'h340: mscratch    <= dbg_reg_wdata;
                        12'h341: mepc        <= {dbg_reg_wdata[31:2], 2'b00};
                        12'h342: mcause      <= dbg_reg_wdata;
                        12'h343: mtval       <= dbg_reg_wdata;
                        12'h7A1: if (ENABLE_TRIG != 0) tdata1_q <= {4'd2, dbg_reg_wdata[27], 11'd0, dbg_reg_wdata[15:12], 1'b0, 4'd0, dbg_reg_wdata[6], 1'b0, dbg_reg_wdata[4:0]};
                        12'h7A2: if (ENABLE_TRIG != 0) tdata2_q <= dbg_reg_wdata;
                        12'h7B0: dcsr_q      <= {4'd4, 12'd0, dbg_reg_wdata[15], 1'b0, dbg_reg_wdata[13:12], 3'd0, dcsr_q[8:6], 3'd0, dbg_reg_wdata[2], dbg_reg_wdata[1:0]};
                        12'h7B1: dpc_q       <= {dbg_reg_wdata[31:2], 2'b00};
                        12'h7B2: dscratch0_q <= dbg_reg_wdata;
                        12'h7B3: dscratch1_q <= dbg_reg_wdata;
                        default: ;
                    endcase
                end
            end
            if (dbg_resume_req) begin
                debug_mode_q       <= 1'b0;
                dbg_step_pending_q <= dcsr_q[2];
                priv_mode_q        <= (ENABLE_SUPERVISOR != 0) ? dcsr_q[1:0] : 2'b11;
                if_pc              <= dpc_q;
                ibuf_cnt           <= 3'd0;
                ib_rd_ptr          <= 2'd0;
                ib_wr_ptr          <= 2'd0;
                ex_valid           <= 1'b0;
                ex1_valid          <= 1'b0;
                mem_valid          <= 1'b0;
                mem1_valid         <= 1'b0;
                ctrl_state         <= CTRL_RUN;
            end
        end else if (!halted_q) begin
            regs[0] <= 32'd0;
            if (!ex_wr_mcycle)
                mcycle_cnt <= mcycle_cnt + 64'd1;

            wb_valid  <= 1'b0; wb_rf_we  <= 1'b0;
            wb1_valid <= 1'b0; wb1_rf_we <= 1'b0;

            if (md_start) md_busy_q <= 1'b1;
            if (md_done)  begin md_busy_q <= 1'b0; md_done_q <= 1'b1; md_y_q <= md_y; end
            if (!stall_ex && !mem_hold_ex) begin md_busy_q <= 1'b0; md_done_q <= 1'b0; end

            if (replay_d_issue_en && d_req_ready)
                mem_replay_req_q <= 1'b0;

            if (ctrl_state == CTRL_RUN) begin
                case (amo_state)
                    AMO_IDLE:    if (ex_valid && ex_is_amo_rmw && !ex_trap && d_issue_en && d_req_ready) amo_state <= AMO_RD_WAIT;
                    AMO_RD_WAIT: if (d_resp_valid) begin if (d_resp_err) amo_state <= AMO_ERR; else begin amo_old_q <= d_resp_rdata; amo_state <= AMO_WR_SEND; end end
                    AMO_WR_SEND: if (!mem_hold_ex && !d_issue_stall) amo_state <= AMO_IDLE;
                    AMO_ERR:     if (!mem_hold_ex) amo_state <= AMO_IDLE;
                    default:     amo_state <= AMO_IDLE;
                endcase
                case (ma_state)
                    MA_IDLE:       if (ex_valid && ex_is_ma_cross && !ex_trap && d_issue_en && d_req_ready) ma_state <= MA_BEAT1_WAIT;
                    MA_BEAT1_WAIT: if (d_resp_valid) begin if (ex_is_ma_ld) ma_lo_q <= d_resp_rdata; ma_state <= MA_BEAT2_SEND; end
                    MA_BEAT2_SEND: if (!mem_hold_ex && !d_issue_stall) ma_state <= MA_IDLE;
                    default:       ma_state <= MA_IDLE;
                endcase
            end

            // Outstanding fetch & PC update
            if (if_outstanding && i_resp_valid) begin
                if_outstanding <= 1'b0;
                if (if_req_poison_q)
                    if_req_poison_q <= 1'b0;
                else if (if_resp_dual_good && !if_issue)
                    if_pc <= if_pred1_taken ? if_pred1_tgt : (if_req_pc_q + 32'd8);
            end
            if (if_issue) begin
                if_outstanding      <= 1'b1;
                if_req_pc_q         <= i_req_addr;
                if_req_pred_taken_q <= if_pred_taken;
                if_req_pred_tgt_q   <= if_pred_tgt;
                if_pc               <= if_pred_taken ? if_pred_tgt : (i_req_addr + 32'd4);
            end

            case (ctrl_state)
                CTRL_TRAP_ENTRY: ctrl_state <= CTRL_RUN;

                CTRL_IRQ_DRAIN: begin
                    if (mem_valid) begin
                        if (mem_trap_any) begin
                            if (mem1_valid && mem1_swapped) begin
                                if (mem1_rf_we && (mem1_rd != 5'd0)) regs[mem1_rd] <= mem1_alu_res;
                                wb1_valid <= 1'b1; wb1_rf_we <= mem1_rf_we && (mem1_rd != 5'd0); wb1_rd <= mem1_rd; wb1_wdata <= mem1_alu_res;
                                minstret_cnt <= minstret_cnt + 64'd1;
                            end
                            if (trap_to_s) begin
                                sepc <= mem_pc; scause <= mem_final_mcause; stval <= mem_final_mtval;
                                mstatus[8] <= priv_mode_q[0]; mstatus[5] <= mstatus[1]; mstatus[1] <= 1'b0;
                                priv_mode_q <= 2'b01;
                                if_pc <= {stvec[31:2], 2'b00};
                            end else begin
                                mepc <= mem_pc; mcause <= mem_final_mcause; mtval <= mem_final_mtval;
                                if (ENABLE_SUPERVISOR != 0) mstatus[12:11] <= priv_mode_q;
                                mstatus[7] <= mstatus[3]; mstatus[3] <= 1'b0;
                                priv_mode_q <= 2'b11;
                                if_pc <= {mtvec[31:2], 2'b00};
                            end
                            mem_valid <= 1'b0; mem1_valid <= 1'b0; mem_replay_req_q <= 1'b0;
                            ex_valid <= 1'b0; ex1_valid <= 1'b0;
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            ctrl_state <= CTRL_TRAP_ENTRY;
                        end else if (!stall_mem) begin
                            if (mem_commit_ok) begin
                                if (mem_rf_we && (mem_rd != 5'd0)) regs[mem_rd] <= mem_wb_data;
                                wb_valid <= 1'b1; wb_rf_we <= mem_rf_we && (mem_rd != 5'd0); wb_rd <= mem_rd; wb_wdata <= mem_wb_data;
                                if (mem1_replay_now) begin
                                    minstret_cnt <= minstret_cnt + 64'd1;
                                    next_pc_q <= mem_next_pc;
                                    mem_valid <= 1'b1; mem_is_mem <= !mem1_trap; mem_is_store <= mem1_is_store;
                                    mem_is_sc <= 1'b0; mem_is_lock <= 1'b0; mem_rf_we <= mem1_rf_we && !mem1_trap;
                                    mem_trap <= mem1_trap; mem_wr_minstret_lo <= 1'b0; mem_wr_minstret_hi <= 1'b0;
                                    mem_pc <= mem1_pc; mem_instr <= 32'h0000_0013; mem_alu_res <= 32'd0;
                                    mem_addr <= mem1_addr; mem_wdata <= mem1_wdata; mem_wstrb <= mem1_wstrb;
                                    mem_mcause <= mem1_mcause; mem_mtval <= mem1_mtval; mem_next_pc <= mem1_next_pc; mem_csr_wval <= 32'd0;
                                    mem_rd <= mem1_rd; mem_funct3 <= mem1_funct3; mem_offset <= mem1_offset;
                                    mem_replay_req_q <= !mem1_trap && !(mem1_fast_issue_en && d_req_ready);
                                    mem1_valid <= 1'b0;
                                end else begin
                                    if (mem1_valid) begin
                                        if (mem1_rf_we && (mem1_rd != 5'd0)) regs[mem1_rd] <= mem1_wb_data;
                                        wb1_valid <= 1'b1; wb1_rf_we <= mem1_rf_we && (mem1_rd != 5'd0); wb1_rd <= mem1_rd; wb1_wdata <= mem1_wb_data;
                                    end
                                    if (mem_wr_minstret_lo)      minstret_cnt[31:0]  <= mem_csr_wval;
                                    else if (mem_wr_minstret_hi) minstret_cnt[63:32] <= mem_csr_wval;
                                    else                         minstret_cnt <= minstret_cnt + (mem1_valid ? 64'd2 : 64'd1);
                                    next_pc_q <= (mem1_valid && !mem1_swapped) ? mem1_next_pc : mem_next_pc;
                                    mem_valid <= 1'b0; mem1_valid <= 1'b0;
                                end
                            end else begin
                                trap <= 1'b1; halted_q <= 1'b1;
                                mem_valid <= 1'b0; mem1_valid <= 1'b0;
                            end
                        end
                    end
                    if (!mem_hold_ex && !mem_trap_any) begin
                        if (ex_valid) begin
                            if (!ex_md_busy && !ex_amo_busy && !d_issue_stall) begin
                                if (!ex_fetch_err && (ex_opcode == 7'b1110011) && ex_csr_is_op && !ex_csr_illegal && ex_csr_do_write) begin
                                    case (ex_csr_addr)
                                        12'h100: if (ENABLE_SUPERVISOR != 0) mstatus <= (mstatus & ~SSTATUS_MASK) | (ex_csr_wval & SSTATUS_MASK);
                                        12'h104: if (ENABLE_SUPERVISOR != 0) mie     <= (mie & ~SIE_MASK) | (ex_csr_wval & mideleg & SIE_MASK);
                                        12'h105: if (ENABLE_SUPERVISOR != 0) stvec   <= {ex_csr_wval[31:2], 2'b00};
                                        12'h140: if (ENABLE_SUPERVISOR != 0) sscratch <= ex_csr_wval;
                                        12'h141: if (ENABLE_SUPERVISOR != 0) sepc    <= {ex_csr_wval[31:2], 2'b00};
                                        12'h142: if (ENABLE_SUPERVISOR != 0) scause  <= ex_csr_wval;
                                        12'h143: if (ENABLE_SUPERVISOR != 0) stval   <= ex_csr_wval;
                                        12'h180: if (ENABLE_SUPERVISOR != 0) satp    <= ex_csr_wval;
                                        12'h300: mstatus  <= ex_csr_wval & MSTATUS_MASK;
                                        12'h302: if (ENABLE_SUPERVISOR != 0) medeleg <= ex_csr_wval;
                                        12'h303: if (ENABLE_SUPERVISOR != 0) mideleg <= ex_csr_wval;
                                        12'h304: mie      <= ex_csr_wval & MIE_MASK;
                                        12'h305: mtvec    <= {ex_csr_wval[31:2], 2'b00};
                                        12'h340: mscratch <= ex_csr_wval;
                                        12'h341: mepc     <= {ex_csr_wval[31:2], 2'b00};
                                        12'h342: mcause   <= ex_csr_wval;
                                        12'h343: mtval    <= ex_csr_wval;
                                        12'hB00: mcycle_cnt[31:0]  <= ex_csr_wval;
                                        12'hB80: mcycle_cnt[63:32] <= ex_csr_wval;
                                        default: ;
                                    endcase
                                end else if (!ex_fetch_err && ex_is_mret) begin
                                    mstatus[3] <= mstatus[7]; mstatus[7] <= 1'b1;
                                    if (ENABLE_SUPERVISOR != 0) begin priv_mode_q <= mstatus[12:11]; mstatus[12:11] <= 2'b00; end
                                end else if (!ex_fetch_err && ex_is_sret) begin
                                    mstatus[1] <= mstatus[5]; mstatus[5] <= 1'b1; mstatus[8] <= 1'b0;
                                    priv_mode_q <= {1'b0, mstatus[8]};
                                end
                                mem_valid <= 1'b1; mem_is_mem <= ex_is_mem && !ex_trap; mem_is_store <= ex_is_store;
                                mem_is_sc <= ex_is_sc; mem_is_lock <= ex_mem_lock; mem_rf_we <= ex_rf_we && !ex_trap;
                                mem_trap <= ex_trap; mem_wr_minstret_lo <= ex_wr_minstret_lo; mem_wr_minstret_hi <= ex_wr_minstret_hi;
                                mem_pc <= ex_pc; mem_instr <= ex_instr; mem_alu_res <= ex_res; mem_addr <= ex_eff_addr;
                                mem_wdata <= ex_mem_wdata; mem_wstrb <= ex_mem_wstrb;
                                mem_mcause <= ex_mcause; mem_mtval <= ex_mtval; mem_next_pc <= ex_next_pc; mem_csr_wval <= ex_csr_wval;
                                mem_rd <= ex_rd; mem_funct3 <= ex_funct3; mem_offset <= ex_eff_addr[1:0];
                                if (ex1_valid && (ex1_swapped || (!ex_trap && !ex_redirect))) begin
                                    mem1_valid <= 1'b1; mem1_swapped <= ex1_swapped;
                                    mem1_is_mem <= ex1_is_mem; mem1_is_store <= ex1_is_store; mem1_trap <= ex1_trap;
                                    mem1_rf_we <= !ex1_is_store && !ex1_trap && (ex1_rd != 5'd0); mem1_rd <= ex1_rd;
                                    mem1_funct3 <= ex1_funct3; mem1_offset <= ex1_eff_off; mem1_wstrb <= ex1_mem_wstrb;
                                    mem1_pc <= ex1_pc; mem1_addr <= ex1_eff_addr; mem1_wdata <= ex1_mem_wdata;
                                    mem1_mcause <= ex1_mcause; mem1_mtval <= ex1_mtval;
                                    mem1_alu_res <= ex1_alu_y; mem1_next_pc <= ex1_pc + 32'd4;
                                end else begin
                                    mem1_valid <= 1'b0; mem1_swapped <= 1'b0; mem1_is_mem <= 1'b0;
                                end
                                ex_valid <= 1'b0; ex1_valid <= 1'b0;
                            end
                        end else if (!mem_valid) begin
                            if (irq_take) ctrl_state <= CTRL_IRQ_WAIT;
                            else begin if_pc <= next_pc_q; ctrl_state <= CTRL_RUN; end
                        end
                    end
                end

                CTRL_IRQ_WAIT: begin
                    if (irq_take) begin
                        mepc <= next_pc_q; mcause <= {1'b1, 27'b0, irq_code}; mtval <= 32'd0;
                        mstatus[7] <= mstatus[3]; mstatus[3] <= 1'b0;
                        if_pc <= {mtvec[31:2], 2'b00}; ctrl_state <= CTRL_TRAP_ENTRY;
                    end else begin
                        if_pc <= next_pc_q; ctrl_state <= CTRL_RUN;
                    end
                end

                CTRL_RUN: begin
                    // MEM / WB commit (Pipe 0 + Pipe 1)
                    if (mem_valid) begin
                        if (mem_trap_any) begin
                            if (mem1_valid && mem1_swapped) begin
                                if (mem1_rf_we && (mem1_rd != 5'd0)) regs[mem1_rd] <= mem1_alu_res;
                                wb1_valid <= 1'b1; wb1_rf_we <= mem1_rf_we && (mem1_rd != 5'd0); wb1_rd <= mem1_rd; wb1_wdata <= mem1_alu_res;
                                minstret_cnt <= minstret_cnt + 64'd1;
                            end
                            if (trap_to_s) begin
                                sepc <= mem_pc; scause <= mem_final_mcause; stval <= mem_final_mtval;
                                mstatus[8] <= priv_mode_q[0]; mstatus[5] <= mstatus[1]; mstatus[1] <= 1'b0;
                                priv_mode_q <= 2'b01;
                                if_pc <= {stvec[31:2], 2'b00};
                            end else begin
                                mepc <= mem_pc; mcause <= mem_final_mcause; mtval <= mem_final_mtval;
                                if (ENABLE_SUPERVISOR != 0) mstatus[12:11] <= priv_mode_q;
                                mstatus[7] <= mstatus[3]; mstatus[3] <= 1'b0;
                                priv_mode_q <= 2'b11;
                                if_pc <= {mtvec[31:2], 2'b00};
                            end
                            mem_valid <= 1'b0; mem1_valid <= 1'b0; mem_replay_req_q <= 1'b0;
                            ex_valid <= 1'b0; ex1_valid <= 1'b0;
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                            ctrl_state <= CTRL_TRAP_ENTRY;
                        end else if (!stall_mem) begin
                            if (mem_commit_ok) begin
                                if (mem_rf_we && (mem_rd != 5'd0)) regs[mem_rd] <= mem_wb_data;
                                wb_valid <= 1'b1; wb_rf_we <= mem_rf_we && (mem_rd != 5'd0); wb_rd <= mem_rd; wb_wdata <= mem_wb_data;
                                if (mem1_replay_now) begin
                                    minstret_cnt <= minstret_cnt + 64'd1;
                                    next_pc_q <= mem_next_pc;
                                    mem_valid <= 1'b1; mem_is_mem <= !mem1_trap; mem_is_store <= mem1_is_store;
                                    mem_is_sc <= 1'b0; mem_is_lock <= 1'b0; mem_rf_we <= mem1_rf_we && !mem1_trap;
                                    mem_trap <= mem1_trap; mem_wr_minstret_lo <= 1'b0; mem_wr_minstret_hi <= 1'b0;
                                    mem_pc <= mem1_pc; mem_instr <= 32'h0000_0013; mem_alu_res <= 32'd0;
                                    mem_addr <= mem1_addr; mem_wdata <= mem1_wdata; mem_wstrb <= mem1_wstrb;
                                    mem_mcause <= mem1_mcause; mem_mtval <= mem1_mtval; mem_next_pc <= mem1_next_pc; mem_csr_wval <= 32'd0;
                                    mem_rd <= mem1_rd; mem_funct3 <= mem1_funct3; mem_offset <= mem1_offset;
                                    mem_replay_req_q <= !mem1_trap && !(mem1_fast_issue_en && d_req_ready);
                                    mem1_valid <= 1'b0;
                                end else begin
                                    if (mem1_valid) begin
                                        if (mem1_rf_we && (mem1_rd != 5'd0)) regs[mem1_rd] <= mem1_wb_data;
                                        wb1_valid <= 1'b1; wb1_rf_we <= mem1_rf_we && (mem1_rd != 5'd0); wb1_rd <= mem1_rd; wb1_wdata <= mem1_wb_data;
                                    end
                                    if (mem_wr_minstret_lo)      minstret_cnt[31:0]  <= mem_csr_wval;
                                    else if (mem_wr_minstret_hi) minstret_cnt[63:32] <= mem_csr_wval;
                                    else                         minstret_cnt <= minstret_cnt + (mem1_valid ? 64'd2 : 64'd1);
                                    next_pc_q <= (mem1_valid && !mem1_swapped) ? mem1_next_pc : mem_next_pc;
                                    mem_valid <= 1'b0; mem1_valid <= 1'b0;
                                end
                            end else begin
                                trap <= 1'b1; halted_q <= 1'b1;
                                mem_valid <= 1'b0; mem1_valid <= 1'b0;
                            end
                        end
                    end

                    if (!trap_commit) begin
                        // Debug halt / trigger / ebreak / single-step entry
                        if (dbg_halt_now) begin
                            debug_mode_q       <= 1'b1;
                            dbg_step_pending_q <= 1'b0;
                            dpc_q              <= mem_valid ? mem_next_pc : (ex_valid ? ex_pc : next_pc_q);
                            dcsr_q[8:6]        <= 3'd3; // haltreq
                            dcsr_q[1:0]        <= priv_mode_q;
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                        end else if (dbg_ex_enter) begin
                            debug_mode_q       <= 1'b1;
                            dbg_step_pending_q <= 1'b0;
                            dpc_q              <= ex_pc;
                            dcsr_q[8:6]        <= ex_trig_to_dbg ? 3'd2 : 3'd1; // trigger=2, ebreak=1
                            dcsr_q[1:0]        <= priv_mode_q;
                            ex_valid <= 1'b0; ex1_valid <= 1'b0;
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                        end else if (dbg_step_pending_q && mem_valid && !stall_mem && mem_commit_ok && !mem1_replay_now) begin
                            debug_mode_q       <= 1'b1;
                            dbg_step_pending_q <= 1'b0;
                            dpc_q              <= (mem1_valid && !mem1_swapped) ? mem1_next_pc : mem_next_pc;
                            dcsr_q[8:6]        <= 3'd4; // step
                            dcsr_q[1:0]        <= priv_mode_q;
                            ex_valid <= 1'b0; ex1_valid <= 1'b0;
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                        end
                        // Fast-path for mid-MULDIV interrupt (guarded by !mem_valid && !ex1_valid)
                        if (ex_valid && ex_is_m_op && (md_done || md_done_q) && !mem_valid && !ex1_valid && !mem_hold_ex && irq_take) begin
                            if (ex_rd != 5'd0) regs[ex_rd] <= md_done ? md_y : md_y_q;
                            wb_valid <= 1'b1; wb_rf_we <= (ex_rd != 5'd0); wb_rd <= ex_rd; wb_wdata <= md_done ? md_y : md_y_q;
                            minstret_cnt <= minstret_cnt + 64'd1; next_pc_q <= ex_pc_plus4;
                            ex_valid <= 1'b0; ex1_valid <= 1'b0;
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                            ctrl_state <= CTRL_IRQ_WAIT;
                        end else if (irq_take && !ex_md_busy && !ex_amo_busy && !d_issue_stall && !mem_hold_ex) begin
                            ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                            if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                            if (!ex_valid && (!mem_valid || !mem_hold_ex)) begin
                                ctrl_state <= CTRL_IRQ_WAIT;
                            end else begin
                                if (!mem_hold_ex && ex_valid) begin
                                    if (!ex_fetch_err && (ex_opcode == 7'b1110011) && ex_csr_is_op && !ex_csr_illegal && ex_csr_do_write) begin
                                        case (ex_csr_addr)
                                            12'h100: if (ENABLE_SUPERVISOR != 0) mstatus <= (mstatus & ~SSTATUS_MASK) | (ex_csr_wval & SSTATUS_MASK);
                                            12'h104: if (ENABLE_SUPERVISOR != 0) mie     <= (mie & ~SIE_MASK) | (ex_csr_wval & mideleg & SIE_MASK);
                                            12'h105: if (ENABLE_SUPERVISOR != 0) stvec   <= {ex_csr_wval[31:2], 2'b00};
                                            12'h140: if (ENABLE_SUPERVISOR != 0) sscratch <= ex_csr_wval;
                                            12'h141: if (ENABLE_SUPERVISOR != 0) sepc    <= {ex_csr_wval[31:2], 2'b00};
                                            12'h142: if (ENABLE_SUPERVISOR != 0) scause  <= ex_csr_wval;
                                            12'h143: if (ENABLE_SUPERVISOR != 0) stval   <= ex_csr_wval;
                                            12'h180: if (ENABLE_SUPERVISOR != 0) satp    <= ex_csr_wval;
                                            12'h300: mstatus  <= ex_csr_wval & MSTATUS_MASK;
                                            12'h302: if (ENABLE_SUPERVISOR != 0) medeleg <= ex_csr_wval;
                                            12'h303: if (ENABLE_SUPERVISOR != 0) mideleg <= ex_csr_wval;
                                            12'h304: mie      <= ex_csr_wval & MIE_MASK;
                                            12'h305: mtvec    <= {ex_csr_wval[31:2], 2'b00};
                                            12'h340: mscratch <= ex_csr_wval;
                                            12'h341: mepc     <= {ex_csr_wval[31:2], 2'b00};
                                            12'h342: mcause   <= ex_csr_wval;
                                            12'h343: mtval    <= ex_csr_wval;
                                            12'h3A0: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[0][7]) pmpcfg_q[0] <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[1][7]) pmpcfg_q[1] <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[2][7]) pmpcfg_q[2] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[3][7]) pmpcfg_q[3] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3A1: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[4][7]) pmpcfg_q[4] <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[5][7]) pmpcfg_q[5] <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[6][7]) pmpcfg_q[6] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[7][7]) pmpcfg_q[7] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3A2: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[8][7])  pmpcfg_q[8]  <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[9][7])  pmpcfg_q[9]  <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[10][7]) pmpcfg_q[10] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[11][7]) pmpcfg_q[11] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3A3: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[12][7]) pmpcfg_q[12] <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[13][7]) pmpcfg_q[13] <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[14][7]) pmpcfg_q[14] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[15][7]) pmpcfg_q[15] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3B0, 12'h3B1, 12'h3B2, 12'h3B3,
                                            12'h3B4, 12'h3B5, 12'h3B6, 12'h3B7,
                                            12'h3B8, 12'h3B9, 12'h3BA, 12'h3BB,
                                            12'h3BC, 12'h3BD, 12'h3BE, 12'h3BF: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[ex_csr_addr[3:0]][7] &&
                                                    !((ex_csr_addr[3:0] < 4'd15) &&
                                                      pmpcfg_q[ex_csr_addr[3:0] + 4'd1][7] &&
                                                      (pmpcfg_q[ex_csr_addr[3:0] + 4'd1][4:3] == 2'b01)))
                                                    pmpaddr_q[ex_csr_addr[3:0]] <= ex_csr_wval;
                                            end
                                            12'h7A1: if (ENABLE_TRIG != 0) begin
                                                if (!tdata1_q[27] || debug_mode_q)
                                                    tdata1_q <= {4'd2, (debug_mode_q ? ex_csr_wval[27] : 1'b0), 11'd0,
                                                                 ((ENABLE_DEBUG != 0 && debug_mode_q) ? ex_csr_wval[15:12] : 4'd0),
                                                                 1'b0, 4'd0, ex_csr_wval[6], 1'b0, ex_csr_wval[4:0]};
                                            end
                                            12'h7A2: if (ENABLE_TRIG != 0) begin
                                                if (!tdata1_q[27] || debug_mode_q)
                                                    tdata2_q <= ex_csr_wval;
                                            end
                                            12'hB00: mcycle_cnt[31:0]  <= ex_csr_wval;
                                            12'hB80: mcycle_cnt[63:32] <= ex_csr_wval;
                                            default: ;
                                        endcase
                                    end else if (!ex_fetch_err && ex_is_mret) begin
                                        mstatus[3] <= mstatus[7]; mstatus[7] <= 1'b1;
                                        if (ENABLE_SUPERVISOR != 0) begin priv_mode_q <= mstatus[12:11]; mstatus[12:11] <= 2'b00; end
                                    end else if (!ex_fetch_err && ex_is_sret) begin
                                        mstatus[1] <= mstatus[5]; mstatus[5] <= 1'b1; mstatus[8] <= 1'b0;
                                        priv_mode_q <= {1'b0, mstatus[8]};
                                    end else if (!ex_fetch_err && ex_is_fencei) begin
                                        bp_valid_q <= 512'd0; bp_is_ret_q <= 512'd0; bp_is_cond_q <= 512'd0; ghr_q <= 9'd0; ras_sp_q <= 4'd0; ras_cnt_q <= 5'd0;
                                    end
                                    mem_valid <= 1'b1; mem_is_mem <= ex_is_mem && !ex_trap; mem_is_store <= ex_is_store;
                                    mem_is_sc <= ex_is_sc; mem_is_lock <= ex_mem_lock; mem_rf_we <= ex_rf_we && !ex_trap;
                                    mem_trap <= ex_trap; mem_wr_minstret_lo <= ex_wr_minstret_lo; mem_wr_minstret_hi <= ex_wr_minstret_hi;
                                    mem_pc <= ex_pc; mem_instr <= ex_instr; mem_alu_res <= ex_res; mem_addr <= ex_eff_addr;
                                    mem_wdata <= ex_mem_wdata; mem_wstrb <= ex_mem_wstrb;
                                    mem_mcause <= ex_mcause; mem_mtval <= ex_mtval; mem_next_pc <= ex_next_pc; mem_csr_wval <= ex_csr_wval;
                                    mem_rd <= ex_rd; mem_funct3 <= ex_funct3; mem_offset <= ex_eff_addr[1:0];
                                    mem_is_ma_cross_q <= ex_is_ma_cross && ex_is_ma_ld;
                                    mem_ma_lo_q       <= ma_lo_q;
                                    if (ex1_valid && (ex1_swapped || (!ex_trap && !ex_redirect))) begin
                                        mem1_valid <= 1'b1; mem1_swapped <= ex1_swapped;
                                        mem1_is_mem <= ex1_is_mem; mem1_is_store <= ex1_is_store;
                                        mem1_trap <= ex1_trap || ((ENABLE_PMP != 0) && ex1_is_mem && ex1_pmp_d_deny);
                                        mem1_rf_we <= !ex1_is_store && !ex1_trap && !((ENABLE_PMP != 0) && ex1_is_mem && ex1_pmp_d_deny) && (ex1_rd != 5'd0); mem1_rd <= ex1_rd;
                                        mem1_funct3 <= ex1_funct3; mem1_offset <= ex1_eff_off; mem1_wstrb <= ex1_mem_wstrb;
                                        mem1_pc <= ex1_pc; mem1_addr <= ex1_eff_addr; mem1_wdata <= ex1_mem_wdata;
                                        mem1_mcause <= ex1_trap ? ex1_mcause : (ex1_is_store ? 32'd7 : 32'd5);
                                        mem1_mtval <= ex1_trap ? ex1_mtval : ex1_eff_addr;
                                        mem1_alu_res <= ex1_alu_y; mem1_next_pc <= ex1_pc + 32'd4;
                                    end else begin
                                        mem1_valid <= 1'b0; mem1_swapped <= 1'b0; mem1_is_mem <= 1'b0;
                                    end
                                    ex_valid <= 1'b0; ex1_valid <= 1'b0;
                                end
                                ctrl_state <= CTRL_IRQ_DRAIN;
                            end
                        end else begin
                            // Normal EX -> MEM advance (Pipe 0 + Pipe 1)
                            if (!mem_hold_ex && !stall_ex) begin
                                if (ex_valid) begin
                                    if (!ex_fetch_err && (ex_opcode == 7'b1110011) && ex_csr_is_op && !ex_csr_illegal && ex_csr_do_write) begin
                                        case (ex_csr_addr)
                                            12'h100: if (ENABLE_SUPERVISOR != 0) mstatus <= (mstatus & ~SSTATUS_MASK) | (ex_csr_wval & SSTATUS_MASK);
                                            12'h104: if (ENABLE_SUPERVISOR != 0) mie     <= (mie & ~SIE_MASK) | (ex_csr_wval & mideleg & SIE_MASK);
                                            12'h105: if (ENABLE_SUPERVISOR != 0) stvec   <= {ex_csr_wval[31:2], 2'b00};
                                            12'h140: if (ENABLE_SUPERVISOR != 0) sscratch <= ex_csr_wval;
                                            12'h141: if (ENABLE_SUPERVISOR != 0) sepc    <= {ex_csr_wval[31:2], 2'b00};
                                            12'h142: if (ENABLE_SUPERVISOR != 0) scause  <= ex_csr_wval;
                                            12'h143: if (ENABLE_SUPERVISOR != 0) stval   <= ex_csr_wval;
                                            12'h180: if (ENABLE_SUPERVISOR != 0) satp    <= ex_csr_wval;
                                            12'h300: mstatus  <= ex_csr_wval & MSTATUS_MASK;
                                            12'h302: if (ENABLE_SUPERVISOR != 0) medeleg <= ex_csr_wval;
                                            12'h303: if (ENABLE_SUPERVISOR != 0) mideleg <= ex_csr_wval;
                                            12'h304: mie      <= ex_csr_wval & MIE_MASK;
                                            12'h305: mtvec    <= {ex_csr_wval[31:2], 2'b00};
                                            12'h340: mscratch <= ex_csr_wval;
                                            12'h341: mepc     <= {ex_csr_wval[31:2], 2'b00};
                                            12'h342: mcause   <= ex_csr_wval;
                                            12'h343: mtval    <= ex_csr_wval;
                                            12'h3A0: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[0][7]) pmpcfg_q[0] <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[1][7]) pmpcfg_q[1] <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[2][7]) pmpcfg_q[2] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[3][7]) pmpcfg_q[3] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3A1: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[4][7]) pmpcfg_q[4] <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[5][7]) pmpcfg_q[5] <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[6][7]) pmpcfg_q[6] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[7][7]) pmpcfg_q[7] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3A2: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[8][7])  pmpcfg_q[8]  <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[9][7])  pmpcfg_q[9]  <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[10][7]) pmpcfg_q[10] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[11][7]) pmpcfg_q[11] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3A3: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[12][7]) pmpcfg_q[12] <= {ex_csr_wval[7],  2'b00, ex_csr_wval[4:0]};
                                                if (!pmpcfg_q[13][7]) pmpcfg_q[13] <= {ex_csr_wval[15], 2'b00, ex_csr_wval[12:8]};
                                                if (!pmpcfg_q[14][7]) pmpcfg_q[14] <= {ex_csr_wval[23], 2'b00, ex_csr_wval[20:16]};
                                                if (!pmpcfg_q[15][7]) pmpcfg_q[15] <= {ex_csr_wval[31], 2'b00, ex_csr_wval[28:24]};
                                            end
                                            12'h3B0, 12'h3B1, 12'h3B2, 12'h3B3,
                                            12'h3B4, 12'h3B5, 12'h3B6, 12'h3B7,
                                            12'h3B8, 12'h3B9, 12'h3BA, 12'h3BB,
                                            12'h3BC, 12'h3BD, 12'h3BE, 12'h3BF: if (ENABLE_PMP != 0) begin
                                                if (!pmpcfg_q[ex_csr_addr[3:0]][7] &&
                                                    !((ex_csr_addr[3:0] < 4'd15) &&
                                                      pmpcfg_q[ex_csr_addr[3:0] + 4'd1][7] &&
                                                      (pmpcfg_q[ex_csr_addr[3:0] + 4'd1][4:3] == 2'b01)))
                                                    pmpaddr_q[ex_csr_addr[3:0]] <= ex_csr_wval;
                                            end
                                            12'h7A1: if (ENABLE_TRIG != 0) begin
                                                if (!tdata1_q[27] || debug_mode_q)
                                                    tdata1_q <= {4'd2, (debug_mode_q ? ex_csr_wval[27] : 1'b0), 11'd0,
                                                                 ((ENABLE_DEBUG != 0 && debug_mode_q) ? ex_csr_wval[15:12] : 4'd0),
                                                                 1'b0, 4'd0, ex_csr_wval[6], 1'b0, ex_csr_wval[4:0]};
                                            end
                                            12'h7A2: if (ENABLE_TRIG != 0) begin
                                                if (!tdata1_q[27] || debug_mode_q)
                                                    tdata2_q <= ex_csr_wval;
                                            end
                                            12'hB00: mcycle_cnt[31:0]  <= ex_csr_wval;
                                            12'hB80: mcycle_cnt[63:32] <= ex_csr_wval;
                                            default: ;
                                        endcase
                                    end else if (!ex_fetch_err && ex_is_mret) begin
                                        mstatus[3] <= mstatus[7]; mstatus[7] <= 1'b1;
                                        if (ENABLE_SUPERVISOR != 0) begin priv_mode_q <= mstatus[12:11]; mstatus[12:11] <= 2'b00; end
                                    end else if (!ex_fetch_err && ex_is_sret) begin
                                        mstatus[1] <= mstatus[5]; mstatus[5] <= 1'b1; mstatus[8] <= 1'b0;
                                        priv_mode_q <= {1'b0, mstatus[8]};
                                    end else if (!ex_fetch_err && ex_is_fencei) begin
                                        bp_valid_q <= 512'd0; bp_is_ret_q <= 512'd0; bp_is_cond_q <= 512'd0; ghr_q <= 9'd0; ras_sp_q <= 4'd0; ras_cnt_q <= 5'd0;
                                    end
                                    // Train 512-entry BTB + 512-entry gshare PHT + 16-entry RAS
                                    if (!ex_fetch_err && !ex_trap && ex_is_ctrl_cf) begin
                                        if (ex_opcode == 7'b1101111 || ex_opcode == 7'b1100111) begin
                                            bp_valid_q[ex_bp_idx]   <= 1'b1;
                                            bp_is_ret_q[ex_bp_idx]  <= ex_is_ret && !ex_is_call;
                                            bp_is_cond_q[ex_bp_idx] <= 1'b0;
                                            bp_tag_q[ex_bp_idx]     <= ex_pc[31:11];
                                            bp_target_q[ex_bp_idx]  <= ex_actual_target[31:2];
                                            if (ex_is_call && ex_is_ret) begin
                                                if (ras_cnt_q != 5'd0) ras_stack_q[ras_top_idx] <= ex_pc_plus4[31:2];
                                                else begin ras_stack_q[ras_sp_q] <= ex_pc_plus4[31:2]; ras_sp_q <= ras_sp_q + 4'd1; ras_cnt_q <= 5'd1; end
                                            end else if (ex_is_call) begin
                                                ras_stack_q[ras_sp_q] <= ex_pc_plus4[31:2];
                                                ras_sp_q <= ras_sp_q + 4'd1;
                                                if (ras_cnt_q != 5'd16) ras_cnt_q <= ras_cnt_q + 5'd1;
                                            end else if (ex_is_ret) begin
                                                if (ras_cnt_q != 5'd0) begin ras_sp_q <= ras_sp_q - 4'd1; ras_cnt_q <= ras_cnt_q - 5'd1; end
                                            end
                                        end else begin
                                            // Conditional branch: train gshare PHT & shift global history register
                                            ghr_q <= {ghr_q[7:0], ex_actual_taken};
                                            if (ex_actual_taken) begin
                                                if (pht_ctr_q[ex_pht_idx] != 2'b11) pht_ctr_q[ex_pht_idx] <= pht_ctr_q[ex_pht_idx] + 2'd1;
                                                bp_valid_q[ex_bp_idx]   <= 1'b1;
                                                bp_is_ret_q[ex_bp_idx]  <= 1'b0;
                                                bp_is_cond_q[ex_bp_idx] <= 1'b1;
                                                bp_tag_q[ex_bp_idx]     <= ex_pc[31:11];
                                                bp_target_q[ex_bp_idx]  <= ex_actual_target[31:2];
                                            end else begin
                                                if (pht_ctr_q[ex_pht_idx] != 2'b00) pht_ctr_q[ex_pht_idx] <= pht_ctr_q[ex_pht_idx] - 2'd1;
                                            end
                                        end
                                    end
                                    mem_valid <= 1'b1; mem_is_mem <= ex_is_mem && !ex_trap; mem_is_store <= ex_is_store;
                                    mem_is_sc <= ex_is_sc; mem_is_lock <= ex_mem_lock; mem_rf_we <= ex_rf_we && !ex_trap;
                                    mem_trap <= ex_trap; mem_wr_minstret_lo <= ex_wr_minstret_lo; mem_wr_minstret_hi <= ex_wr_minstret_hi;
                                    mem_pc <= ex_pc; mem_instr <= ex_instr; mem_alu_res <= ex_res; mem_addr <= ex_eff_addr;
                                    mem_wdata <= ex_mem_wdata; mem_wstrb <= ex_mem_wstrb;
                                    mem_mcause <= ex_mcause; mem_mtval <= ex_mtval; mem_next_pc <= ex_next_pc; mem_csr_wval <= ex_csr_wval;
                                    mem_rd <= ex_rd; mem_funct3 <= ex_funct3; mem_offset <= ex_eff_addr[1:0];
                                    mem_is_ma_cross_q <= ex_is_ma_cross && ex_is_ma_ld;
                                    mem_ma_lo_q       <= ma_lo_q;
                                    if (ex1_valid && (ex1_swapped || (!ex_trap && !ex_redirect))) begin
                                        mem1_valid <= 1'b1; mem1_swapped <= ex1_swapped;
                                        mem1_is_mem <= ex1_is_mem; mem1_is_store <= ex1_is_store;
                                        mem1_trap <= ex1_trap || ((ENABLE_PMP != 0) && ex1_is_mem && ex1_pmp_d_deny);
                                        mem1_rf_we <= !ex1_is_store && !ex1_trap && !((ENABLE_PMP != 0) && ex1_is_mem && ex1_pmp_d_deny) && (ex1_rd != 5'd0); mem1_rd <= ex1_rd;
                                        mem1_funct3 <= ex1_funct3; mem1_offset <= ex1_eff_off; mem1_wstrb <= ex1_mem_wstrb;
                                        mem1_pc <= ex1_pc; mem1_addr <= ex1_eff_addr; mem1_wdata <= ex1_mem_wdata;
                                        mem1_mcause <= ex1_trap ? ex1_mcause : (ex1_is_store ? 32'd7 : 32'd5);
                                        mem1_mtval <= ex1_trap ? ex1_mtval : ex1_eff_addr;
                                        mem1_alu_res <= ex1_alu_y; mem1_next_pc <= ex1_pc + 32'd4;
                                    end else begin
                                        mem1_valid <= 1'b0; mem1_swapped <= 1'b0; mem1_is_mem <= 1'b0;
                                    end
                                end else begin
                                    mem1_valid <= 1'b0; mem1_is_mem <= 1'b0;
                                end

                                if (ex_redirect_now) begin
                                    if_pc <= ex_next_pc;
                                    ex_valid <= 1'b0; ex1_valid <= 1'b0;
                                    ibuf_cnt <= 3'd0; ib_rd_ptr <= 2'd0; ib_wr_ptr <= 2'd0;
                                    if (if_issue || (if_outstanding && !i_resp_valid)) if_req_poison_q <= 1'b1;
                                end else if (load_use_stall || serial_drain_stall || dbg_halt_req) begin
                                    ex_valid <= 1'b0; ex1_valid <= 1'b0;
                                end else begin
                                    ex_ghr_q <= ghr_q;
                                    if (id_valid && can_pair_swap) begin
                                        // Swapped pair: younger MEM/BR/JAL/JALR -> EX0, older ALU -> EX1
                                        ex_valid      <= 1'b1;
                                        ex_fetch_err  <= id1_fetch_err;
                                        ex_fetch_pf   <= 1'b0;
                                        ex_pc         <= id1_pc;
                                        ex_instr      <= id1_instr;
                                        ex_imm        <= id1_imm;
                                        ex_rs1_val    <= id1_rs1_raw;
                                        ex_rs2_val    <= id1_rs2_raw;
                                        ex_opcode     <= id1_opcode;
                                        ex_funct7     <= id1_funct7;
                                        ex_rd         <= id1_rd;
                                        ex_rs1_idx    <= id1_rs1_idx;
                                        ex_rs2_idx    <= id1_rs2_idx;
                                        ex_funct3     <= id1_funct3;
                                        ex_is_serial  <= 1'b0;
                                        ex_pred_taken <= id1_pred_taken;
                                        ex_pred_tgt   <= ib_byp1_r1 ? if_pred1_tgt : (ib_byp1_r0 ? if_req_pred_tgt_q : ib_ptgt[ib_rd_next]);

                                        ex1_valid       <= 1'b1;
                                        ex1_swapped     <= 1'b1;
                                        ex1_fwd_rs1_ex0 <= 1'b0;
                                        ex1_fwd_rs2_ex0 <= 1'b0;
                                        ex0_fwd_rs1_ex1 <= id_writes_rd && (id_rd != 5'd0) && id1_uses_rs1 && (id1_rs1_idx == id_rd);
                                        ex0_fwd_rs2_ex1 <= id_writes_rd && (id_rd != 5'd0) && id1_uses_rs2 && (id1_rs2_idx == id_rd);
                                        ex1_pc          <= id_pc;
                                        ex1_imm       <= id_imm;
                                        ex1_rs1_val   <= id_rs1_raw;
                                        ex1_rs2_val   <= id_rs2_raw;
                                        ex1_opcode    <= id_opcode;
                                        ex1_funct7    <= id_funct7;
                                        ex1_rd        <= id_rd;
                                        ex1_rs1_idx   <= id_rs1_idx;
                                        ex1_rs2_idx   <= id_rs2_idx;
                                        ex1_funct3    <= id_funct3;
                                    end else begin
                                        ex_valid      <= id_valid;
                                        ex_fetch_err  <= id_fetch_err;
                                        ex_fetch_pf   <= id_fetch_pf;
                                        ex_pc         <= id_pc;
                                        ex_instr      <= id_instr;
                                        ex_imm        <= id_imm;
                                        ex_rs1_val    <= id_rs1_raw;
                                        ex_rs2_val    <= id_rs2_raw;
                                        ex_opcode     <= id_opcode;
                                        ex_funct7     <= id_funct7;
                                        ex_rd         <= id_rd;
                                        ex_rs1_idx    <= id_rs1_idx;
                                        ex_rs2_idx    <= id_rs2_idx;
                                        ex_funct3     <= id_funct3;
                                        ex_is_serial  <= id_is_serial;
                                        ex_pred_taken   <= id_pred_taken;
                                        ex_pred_tgt     <= id_pred_tgt;
                                        ex0_fwd_rs1_ex1 <= 1'b0;
                                        ex0_fwd_rs2_ex1 <= 1'b0;

                                        if (id_valid && (can_pair_norm || can_pair_mem)) begin
                                            ex1_valid       <= 1'b1;
                                            ex1_swapped     <= 1'b0;
                                            ex1_fwd_rs1_ex0 <= can_pair_norm && id_is_alu_simple && id_writes_rd && (id_rd != 5'd0) && id1_uses_rs1 && (id1_rs1_idx == id_rd);
                                            ex1_fwd_rs2_ex0 <= can_pair_norm && id_is_alu_simple && id_writes_rd && (id_rd != 5'd0) && id1_uses_rs2 && (id1_rs2_idx == id_rd);
                                            ex1_pc          <= id1_pc;
                                            ex1_imm         <= id1_imm;
                                            ex1_rs1_val     <= id1_rs1_raw;
                                            ex1_rs2_val     <= id1_rs2_raw;
                                            ex1_opcode      <= id1_opcode;
                                            ex1_funct7      <= id1_funct7;
                                            ex1_rd          <= id1_rd;
                                            ex1_rs1_idx     <= id1_rs1_idx;
                                            ex1_rs2_idx     <= id1_rs2_idx;
                                            ex1_funct3      <= id1_funct3;
                                        end else begin
                                            ex1_valid       <= 1'b0;
                                            ex1_swapped     <= 1'b0;
                                            ex1_fwd_rs1_ex0 <= 1'b0;
                                            ex1_fwd_rs2_ex0 <= 1'b0;
                                        end
                                    end
                                end
                            end else begin
                                if (ex_valid)  begin ex_rs1_val  <= fwd_rs1;  ex_rs2_val  <= fwd_rs2;  ex0_fwd_rs1_ex1 <= 1'b0; ex0_fwd_rs2_ex1 <= 1'b0; end
                                if (ex1_valid) begin ex1_rs1_val <= fwd1_rs1; ex1_rs2_val <= fwd1_rs2; ex1_fwd_rs1_ex0 <= 1'b0; ex1_fwd_rs2_ex0 <= 1'b0; end
                            end

                            // 4-entry ibuf push/pop
                            if (!ex_redirect_now) begin
                                if (push_cnt >= 3'd1) begin
                                    ib_pc[ib_wr_ptr]   <= if_req_pc_q;
                                    ib_data[ib_wr_ptr] <= i_resp_rdata;
                                    ib_err[ib_wr_ptr]  <= i_resp_err;
                                    ib_pf[ib_wr_ptr]   <= i_page_fault;
                                    ib_pt[ib_wr_ptr]   <= if_req_pred_taken_q;
                                    ib_ptgt[ib_wr_ptr] <= if_req_pred_tgt_q;
                                end
                                if (push_cnt == 3'd2) begin
                                    ib_pc[ib_wr_next]   <= if_req_pc1;
                                    ib_data[ib_wr_next] <= i_resp_rdata2;
                                    ib_err[ib_wr_next]  <= 1'b0;
                                    ib_pf[ib_wr_next]   <= 1'b0;
                                    ib_pt[ib_wr_next]   <= if_pred1_taken;
                                    ib_ptgt[ib_wr_next] <= if_pred1_tgt;
                                end
                                ib_wr_ptr <= ib_wr_ptr + push_cnt[1:0];
                                ib_rd_ptr <= ib_rd_ptr + pop_cnt[1:0];
                                ibuf_cnt  <= ibuf_cnt + push_cnt - pop_cnt;
                            end
                        end
                    end
                end
            endcase
        end
    end
endmodule
