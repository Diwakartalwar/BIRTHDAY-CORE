`timescale 1ns/1ps
// Synthesizable RV32C instruction fetch front-end wrapping rvc_fetch_shim.
// Sits between birthday_core's I-side port and a 32-bit word-aligned memory/I-cache.
// Handles:
//   - 16-bit compressed instructions at PC[1]==0 or PC[1]==1 (1 memory fetch)
//   - 32-bit aligned instructions at PC[1]==0 (1 memory fetch)
//   - 32-bit straddling instructions at PC[1]==1 (2 memory fetches, auto-stitched)
module birthday_rvc_fetch (
    input  logic        clk,
    input  logic        rst_n,

    // Core-facing I-side interface (halfword-aligned PC[0]==0)
    input  logic        core_req_valid,
    output logic        core_req_ready,
    input  logic [31:0] core_req_addr,
    output logic        core_resp_valid,
    output logic        core_resp_err,
    output logic [31:0] core_resp_rdata,
    output logic        core_resp_is_c,

    // Memory/I-cache-facing word-aligned interface
    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic [31:0] mem_req_addr,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata
);
    typedef enum logic [1:0] {RF_IDLE, RF_WAIT_LO, RF_REQ_HI, RF_WAIT_HI} rvc_state_t;
    rvc_state_t  state_q;
    logic [31:0] pc_q, word_lo_q;
    logic        err_lo_q;

    logic [31:0] shim_word_lo, shim_word_hi, shim_insn32;
    logic        shim_half_sel, shim_is_c, shim_illegal;

    assign shim_word_lo  = (state_q == RF_WAIT_HI) ? word_lo_q      : mem_resp_rdata;
    assign shim_word_hi  = mem_resp_rdata;
    assign shim_half_sel = pc_q[1];

    rvc_fetch_shim u_shim (
        .word_lo(shim_word_lo),
        .word_hi(shim_word_hi),
        .half_sel(shim_half_sel),
        .insn32(shim_insn32),
        .is_compressed(shim_is_c),
        .illegal(shim_illegal)
    );

    wire need_hi = (state_q == RF_WAIT_LO) && mem_resp_valid && !mem_resp_err &&
                   pc_q[1] && (mem_resp_rdata[17:16] == 2'b11);

    assign core_req_ready  = (state_q == RF_IDLE) && mem_req_ready;
    assign mem_req_valid   = (state_q == RF_IDLE) ? core_req_valid : (state_q == RF_REQ_HI);
    assign mem_req_addr    = (state_q == RF_IDLE) ? {core_req_addr[31:2], 2'b00}
                                                  : ({pc_q[31:2], 2'b00} + 32'd4);

    assign core_resp_valid = ((state_q == RF_WAIT_LO) && mem_resp_valid && !need_hi) ||
                             ((state_q == RF_WAIT_HI) && mem_resp_valid);
    assign core_resp_err   = (state_q == RF_WAIT_HI) ? (err_lo_q || mem_resp_err) : mem_resp_err;
    assign core_resp_rdata = shim_insn32;
    assign core_resp_is_c  = shim_is_c;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q   <= RF_IDLE;
            pc_q      <= 32'd0;
            word_lo_q <= 32'd0;
            err_lo_q  <= 1'b0;
        end else begin
            case (state_q)
                RF_IDLE: begin
                    if (core_req_valid && mem_req_ready) begin
                        pc_q    <= core_req_addr;
                        state_q <= RF_WAIT_LO;
                    end
                end
                RF_WAIT_LO: begin
                    if (mem_resp_valid) begin
                        if (need_hi) begin
                            word_lo_q <= mem_resp_rdata;
                            err_lo_q  <= mem_resp_err;
                            state_q   <= RF_REQ_HI;
                        end else begin
                            state_q   <= RF_IDLE;
                        end
                    end
                end
                RF_REQ_HI: begin
                    if (mem_req_ready) state_q <= RF_WAIT_HI;
                end
                RF_WAIT_HI: begin
                    if (mem_resp_valid) state_q <= RF_IDLE;
                end
                default: state_q <= RF_IDLE;
            endcase
        end
    end
endmodule
