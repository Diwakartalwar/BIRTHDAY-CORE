`timescale 1ns/1ps
// Compact 4-lane SIMT/SIMD compute GPU core for BIRTHDAY-APU.
// Inspired by tiny-gpu: executes 32-bit shader kernels directly from unified
// shared memory, with per-lane 32-bit integer ALU + FMA and coalesced memory
// load/store transactions across active threads.
//
// MMIO registers (word-aligned offset within GPU region, e.g. 0x0300_00xx):
//   0x00: GPU_CTRL    (W bit 0 = launch; R bit 0 = busy, bit 1 = done)
//   0x04: GPU_PC      (shader program base address)
//   0x08: GPU_THREADS (total thread count to dispatch)
//   0x0C: GPU_ARG0    (preloaded into lane register r5)
//   0x10: GPU_ARG1    (preloaded into lane register r6)
//   0x14: GPU_ARG2    (preloaded into lane register r7)
//
// Shader ISA (instr[31:28] = opcode, rd=[26:24], rs1=[22:20], rs2=[18:16]):
//   0x0: NOP
//   0x1: MOVI rd, imm16    (imm16 = instr[15:0])
//   0x2: ADD  rd, rs1, rs2
//   0x3: SUB  rd, rs1, rs2
//   0x4: MUL  rd, rs1, rs2
//   0x5: FMA  rd, rs1, rs2 (rd = rs1 * rs2 + rd)
//   0x6: AND  rd, rs1, rs2
//   0x7: OR   rd, rs1, rs2
//   0x8: XOR  rd, rs1, rs2
//   0x9: SHL  rd, rs1, rs2
//   0xA: SHR  rd, rs1, rs2
//   0xB: LD   rd, [rs1 + tid*4]
//   0xC: ST   [rs1 + tid*4], rs2
//   0xD: TID  rd           (rd = block_base + lane_id)
//   0xE: EXT  (funct4 = instr[15:12], imm12 = sext(instr[11:0])):
//          0: BRA  imm12            (pc += imm12)
//          1: BEQ  rs1, rs2, imm12  (uniform lane-0 branch)
//          2: BNE  rs1, rs2, imm12
//          3: BLT  rs1, rs2, imm12  (signed)
//          4: SLT  rd, rs1, rs2     (per-lane signed <)
//          5: SLD  rd, [rs1]        (shared scratchpad load, 256 words)
//          6: SST  [rs1], rs2       (shared scratchpad store)
//          7: BAR                   (lockstep warp barrier)
//          8: ADDI rd, rs1, imm12   (per-lane add signed imm12)
//          9: SEL  rd, rs1, rs2     (per-lane rd = rd ? rs1 : rs2)
//          A: STX  [rs1 + rd], rs2  (per-lane global scatter store)
//   0xF: RET               (finish warp / kernel)
module birthday_gpu #(
    parameter integer NUM_LANES = 4,
    parameter integer TCM_WORDS = 256 // 1 KiB per-CU TCM / shared scratchpad
) (
    input  logic        clk,
    input  logic        rst_n,

    // Control / dispatch MMIO port
    input  logic        cmd_valid,
    input  logic        cmd_write,
    input  logic [7:0]  cmd_offset,
    input  logic [31:0] cmd_wdata,
    output logic [31:0] cmd_rdata,

    // Shared memory master port (connects to APU crossbar)
    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic        mem_req_write,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [3:0]  mem_req_wstrb,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata,

    output logic        busy,
    output logic        done,
    output logic        irq_done
);
    localparam integer LANE_W = (NUM_LANES > 1) ? $clog2(NUM_LANES) : 1;

    typedef enum logic [2:0] {
        G_IDLE,
        G_FETCH_REQ,
        G_FETCH_WAIT,
        G_EXEC,
        G_MEM_REQ,
        G_MEM_WAIT
    } state_t;
    state_t state;

    // Dispatch registers
    logic [31:0] gpu_pc_q, gpu_threads_q, gpu_arg0_q, gpu_arg1_q, gpu_arg2_q;
    logic        busy_q, done_q;

    // Execution state
    logic [31:0] pc_q, block_base_q, instr_q;
    logic [31:0] vreg [0:NUM_LANES-1][0:7];
    // Per-CU 1 KiB Tightly Coupled Memory / shared scratchpad (SLD/SST)
    (* ram_style = "block" *) logic [31:0] smem [0:TCM_WORDS-1];
    logic [LANE_W-1:0] lane_idx_q;
    logic        mem_is_store_q, mem_is_scatter_q;

    logic [3:0]  op, funct4;
    logic [2:0]  rd, rs1, rs2;
    logic [15:0] imm16;
    logic [31:0] imm12_sext;
    logic [31:0] lane_tid;
    logic        lane_active;

    integer l, r, si;

    assign op         = instr_q[31:28];
    assign rd         = instr_q[26:24];
    assign rs1        = instr_q[22:20];
    assign rs2        = instr_q[18:16];
    assign imm16      = instr_q[15:0];
    assign funct4     = instr_q[15:12];
    assign imm12_sext = {{20{instr_q[11]}}, instr_q[11:0]};

    assign lane_tid    = block_base_q + {{(32-LANE_W){1'b0}}, lane_idx_q};
    assign lane_active = (lane_tid < gpu_threads_q);

    assign busy = busy_q;
    assign done = done_q;

    // MMIO read mux
    always_comb begin
        case ({cmd_offset[7:2], 2'b00})
            8'h00:   cmd_rdata = {30'd0, done_q, busy_q};
            8'h04:   cmd_rdata = gpu_pc_q;
            8'h08:   cmd_rdata = gpu_threads_q;
            8'h0C:   cmd_rdata = gpu_arg0_q;
            8'h10:   cmd_rdata = gpu_arg1_q;
            8'h14:   cmd_rdata = gpu_arg2_q;
            default: cmd_rdata = 32'd0;
        endcase
    end

    // Shared memory request outputs
    always_comb begin
        mem_req_valid = 1'b0;
        mem_req_write = 1'b0;
        mem_req_addr  = 32'd0;
        mem_req_wdata = 32'd0;
        mem_req_wstrb = 4'b0000;

        if (state == G_FETCH_REQ) begin
            mem_req_valid = 1'b1;
            mem_req_write = 1'b0;
            mem_req_addr  = {pc_q[31:2], 2'b00};
        end else if ((state == G_MEM_REQ) && lane_active) begin
            mem_req_valid = 1'b1;
            mem_req_write = mem_is_store_q;
            mem_req_addr  = mem_is_scatter_q
                            ? (vreg[lane_idx_q][rs1] + vreg[lane_idx_q][rd])
                            : (vreg[lane_idx_q][rs1] + {lane_tid[29:0], 2'b00});
            mem_req_wdata = vreg[lane_idx_q][rs2];
            mem_req_wstrb = mem_is_store_q ? 4'b1111 : 4'b0000;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= G_IDLE;
            gpu_pc_q       <= 32'd0;
            gpu_threads_q  <= 32'd0;
            gpu_arg0_q     <= 32'd0;
            gpu_arg1_q     <= 32'd0;
            gpu_arg2_q     <= 32'd0;
            busy_q         <= 1'b0;
            done_q         <= 1'b0;
            irq_done       <= 1'b0;
            pc_q           <= 32'd0;
            block_base_q   <= 32'd0;
            instr_q        <= 32'd0;
            lane_idx_q     <= '0;
            mem_is_store_q   <= 1'b0;
            mem_is_scatter_q <= 1'b0;
            for (l = 0; l < NUM_LANES; l = l + 1)
                for (r = 0; r < 8; r = r + 1)
                    vreg[l][r] <= 32'd0;
            for (si = 0; si < 256; si = si + 1)
                smem[si] <= 32'd0;
        end else begin
            irq_done <= 1'b0;

            // MMIO register writes
            if (cmd_valid && cmd_write) begin
                case ({cmd_offset[7:2], 2'b00})
                    8'h00: begin
                        if (cmd_wdata[0] && !busy_q && (gpu_threads_q != 32'd0)) begin
                            busy_q       <= 1'b1;
                            done_q       <= 1'b0;
                            pc_q         <= gpu_pc_q;
                            block_base_q <= 32'd0;
                            for (l = 0; l < NUM_LANES; l = l + 1) begin
                                for (r = 0; r < 5; r = r + 1)
                                    vreg[l][r] <= 32'd0;
                                vreg[l][5] <= gpu_arg0_q;
                                vreg[l][6] <= gpu_arg1_q;
                                vreg[l][7] <= gpu_arg2_q;
                            end
                            state <= G_FETCH_REQ;
                        end
                    end
                    8'h04: gpu_pc_q      <= cmd_wdata;
                    8'h08: gpu_threads_q <= cmd_wdata;
                    8'h0C: gpu_arg0_q    <= cmd_wdata;
                    8'h10: gpu_arg1_q    <= cmd_wdata;
                    8'h14: gpu_arg2_q    <= cmd_wdata;
                    default: ;
                endcase
            end

            case (state)
                G_IDLE: ;
                G_FETCH_REQ: begin
                    if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            instr_q <= mem_resp_err ? 32'hF000_0000 : mem_resp_rdata;
                            state   <= G_EXEC;
                        end else begin
                            state <= G_FETCH_WAIT;
                        end
                    end
                end
                G_FETCH_WAIT: begin
                    if (mem_resp_valid) begin
                        instr_q <= mem_resp_err ? 32'hF000_0000 : mem_resp_rdata;
                        state   <= G_EXEC;
                    end
                end
                G_EXEC: begin
                    case (op)
                        4'h0: begin // NOP
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h1: begin // MOVI
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= {16'd0, imm16};
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h2: begin // ADD
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] + vreg[l][rs2];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h3: begin // SUB
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] - vreg[l][rs2];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h4: begin // MUL
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] * vreg[l][rs2];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h5: begin // FMA: rd = rs1 * rs2 + rd
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= (vreg[l][rs1] * vreg[l][rs2]) + vreg[l][rd];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h6: begin // AND
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] & vreg[l][rs2];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h7: begin // OR
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] | vreg[l][rs2];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h8: begin // XOR
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] ^ vreg[l][rs2];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'h9: begin // SHL
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] << vreg[l][rs2][4:0];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'hA: begin // SHR
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= vreg[l][rs1] >> vreg[l][rs2][4:0];
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'hB: begin // LD
                            mem_is_store_q   <= 1'b0;
                            mem_is_scatter_q <= 1'b0;
                            lane_idx_q       <= '0;
                            state            <= G_MEM_REQ;
                        end
                        4'hC: begin // ST
                            mem_is_store_q   <= 1'b1;
                            mem_is_scatter_q <= 1'b0;
                            lane_idx_q       <= '0;
                            state            <= G_MEM_REQ;
                        end
                        4'hD: begin // TID
                            for (l = 0; l < NUM_LANES; l = l + 1)
                                vreg[l][rd] <= block_base_q + l;
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end
                        4'hE: begin // Extended shader ISA (branches, scratchpad, barrier, scatter)
                            case (funct4)
                                4'h0: begin // BRA
                                    pc_q  <= pc_q + imm12_sext;
                                    state <= G_FETCH_REQ;
                                end
                                4'h1: begin // BEQ (uniform lane 0)
                                    pc_q  <= (vreg[0][rs1] == vreg[0][rs2]) ? (pc_q + imm12_sext) : (pc_q + 32'd4);
                                    state <= G_FETCH_REQ;
                                end
                                4'h2: begin // BNE (uniform lane 0)
                                    pc_q  <= (vreg[0][rs1] != vreg[0][rs2]) ? (pc_q + imm12_sext) : (pc_q + 32'd4);
                                    state <= G_FETCH_REQ;
                                end
                                4'h3: begin // BLT (uniform lane 0, signed)
                                    pc_q  <= ($signed(vreg[0][rs1]) < $signed(vreg[0][rs2])) ? (pc_q + imm12_sext) : (pc_q + 32'd4);
                                    state <= G_FETCH_REQ;
                                end
                                4'h4: begin // SLT
                                    for (l = 0; l < NUM_LANES; l = l + 1)
                                        vreg[l][rd] <= ($signed(vreg[l][rs1]) < $signed(vreg[l][rs2])) ? 32'd1 : 32'd0;
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                                4'h5: begin // SLD (shared scratchpad load)
                                    for (l = 0; l < NUM_LANES; l = l + 1)
                                        vreg[l][rd] <= smem[vreg[l][rs1][7:0]];
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                                4'h6: begin // SST (shared scratchpad store)
                                    for (l = 0; l < NUM_LANES; l = l + 1)
                                        if ((block_base_q + l) < gpu_threads_q)
                                            smem[vreg[l][rs1][7:0]] <= vreg[l][rs2];
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                                4'h7: begin // BAR (lockstep barrier)
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                                4'h8: begin // ADDI
                                    for (l = 0; l < NUM_LANES; l = l + 1)
                                        vreg[l][rd] <= vreg[l][rs1] + imm12_sext;
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                                4'h9: begin // SEL (rd = rd ? rs1 : rs2)
                                    for (l = 0; l < NUM_LANES; l = l + 1)
                                        vreg[l][rd] <= (vreg[l][rd] != 32'd0) ? vreg[l][rs1] : vreg[l][rs2];
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                                4'hA: begin // STX (scatter store to [rs1 + rd])
                                    mem_is_store_q   <= 1'b1;
                                    mem_is_scatter_q <= 1'b1;
                                    lane_idx_q       <= '0;
                                    state            <= G_MEM_REQ;
                                end
                                default: begin
                                    pc_q  <= pc_q + 32'd4;
                                    state <= G_FETCH_REQ;
                                end
                            endcase
                        end
                        default: begin // RET
                            if ((block_base_q + NUM_LANES) < gpu_threads_q) begin
                                block_base_q <= block_base_q + NUM_LANES;
                                pc_q         <= gpu_pc_q;
                                for (l = 0; l < NUM_LANES; l = l + 1) begin
                                    for (r = 0; r < 5; r = r + 1)
                                        vreg[l][r] <= 32'd0;
                                    vreg[l][5] <= gpu_arg0_q;
                                    vreg[l][6] <= gpu_arg1_q;
                                    vreg[l][7] <= gpu_arg2_q;
                                end
                                state <= G_FETCH_REQ;
                            end else begin
                                busy_q   <= 1'b0;
                                done_q   <= 1'b1;
                                irq_done <= 1'b1;
                                state    <= G_IDLE;
                            end
                        end
                    endcase
                end
                G_MEM_REQ: begin
                    if (!lane_active) begin
                        if (lane_idx_q == (NUM_LANES - 1)) begin
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end else begin
                            lane_idx_q <= lane_idx_q + {{(LANE_W-1){1'b0}}, 1'b1};
                        end
                    end else if (mem_req_ready) begin
                        if (mem_resp_valid) begin
                            if (!mem_is_store_q)
                                vreg[lane_idx_q][rd] <= mem_resp_rdata;
                            if (lane_idx_q == (NUM_LANES - 1)) begin
                                pc_q  <= pc_q + 32'd4;
                                state <= G_FETCH_REQ;
                            end else begin
                                lane_idx_q <= lane_idx_q + {{(LANE_W-1){1'b0}}, 1'b1};
                            end
                        end else begin
                            state <= G_MEM_WAIT;
                        end
                    end
                end
                G_MEM_WAIT: begin
                    if (mem_resp_valid) begin
                        if (!mem_is_store_q)
                            vreg[lane_idx_q][rd] <= mem_resp_rdata;
                        if (lane_idx_q == (NUM_LANES - 1)) begin
                            pc_q  <= pc_q + 32'd4;
                            state <= G_FETCH_REQ;
                        end else begin
                            lane_idx_q <= lane_idx_q + {{(LANE_W-1){1'b0}}, 1'b1};
                            state      <= G_MEM_REQ;
                        end
                    end
                end
                default: state <= G_IDLE;
            endcase
        end
    end
endmodule
