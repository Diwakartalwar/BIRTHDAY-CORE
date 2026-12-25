`timescale 1ns/1ps
// Compact 8-entry (32-byte) Loop Stream Detector / Loop Buffer.
// Captures short backward conditional loops in registers so repeated
// iterations stream instructions directly from the loop buffer without
// issuing I-cache lookups (saving dynamic power and front-end latency).
module birthday_loop_buf #(
    parameter integer ENTRIES = 8
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        invalidate,     // Flush on FENCE.I / trap / external redirect

    // Commit/execute observation for loop capture
    input  logic        fill_valid,
    input  logic [31:0] fill_pc,
    input  logic [31:0] fill_instr,
    input  logic        br_valid,
    input  logic        br_taken,
    input  logic [31:0] br_pc,
    input  logic [31:0] br_target,

    // Fetch-stage lookup
    input  logic [31:0] lookup_pc,
    output logic        lookup_hit,
    output logic [31:0] lookup_instr,

    // Telemetry
    output logic        active,
    output logic [31:0] hit_cnt,
    output logic [31:0] capture_cnt
);
    localparam integer IDX_W = (ENTRIES > 1) ? $clog2(ENTRIES) : 1;

    logic [ENTRIES-1:0] valid_q;
    logic [31:0]        pc_arr   [0:ENTRIES-1];
    logic [31:0]        insn_arr [0:ENTRIES-1];
    logic               locked_q;
    logic [31:0]        start_pc_q, end_pc_q;
    logic [IDX_W-1:0]   wr_ptr_q;
    logic [31:0]        hit_cnt_q, cap_cnt_q;
    integer i;

    logic [31:0] loop_span;
    logic        is_short_back_br;
    assign loop_span        = br_pc - br_target;
    assign is_short_back_br = br_valid && br_taken && (br_target < br_pc) &&
                              (loop_span <= ((ENTRIES - 1) * 4));

    assign active      = locked_q;
    assign hit_cnt     = hit_cnt_q;
    assign capture_cnt = cap_cnt_q;

    // Associative 8-entry lookup (instant 0-cycle hit when locked)
    always_comb begin
        lookup_hit   = 1'b0;
        lookup_instr = 32'h0000_0013;
        if (locked_q) begin
            for (i = 0; i < ENTRIES; i = i + 1) begin
                if (valid_q[i] && (pc_arr[i] == lookup_pc)) begin
                    lookup_hit   = 1'b1;
                    lookup_instr = insn_arr[i];
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_q    <= {ENTRIES{1'b0}};
            locked_q   <= 1'b0;
            start_pc_q <= 32'd0;
            end_pc_q   <= 32'd0;
            wr_ptr_q   <= '0;
            hit_cnt_q  <= 32'd0;
            cap_cnt_q  <= 32'd0;
        end else if (invalidate) begin
            valid_q    <= {ENTRIES{1'b0}};
            locked_q   <= 1'b0;
            wr_ptr_q   <= '0;
        end else begin
            if (lookup_hit)
                hit_cnt_q <= hit_cnt_q + 32'd1;

            // Record instruction into ring buffer while unlocked
            if (fill_valid && !locked_q) begin
                pc_arr[wr_ptr_q]   <= fill_pc;
                insn_arr[wr_ptr_q] <= fill_instr;
                valid_q[wr_ptr_q]  <= 1'b1;
                wr_ptr_q           <= wr_ptr_q + {{(IDX_W-1){1'b0}}, 1'b1};
            end

            // Lock when a short backward branch is taken; unlock when loop exits
            if (br_valid) begin
                if (is_short_back_br) begin
                    if (!locked_q || (br_target != start_pc_q) || (br_pc != end_pc_q)) begin
                        locked_q   <= 1'b1;
                        start_pc_q <= br_target;
                        end_pc_q   <= br_pc;
                        cap_cnt_q  <= cap_cnt_q + 32'd1;
                    end
                end else if (locked_q && (br_pc == end_pc_q) && !br_taken) begin
                    locked_q <= 1'b0;
                    valid_q  <= {ENTRIES{1'b0}};
                    wr_ptr_q <= '0;
                end
            end
        end
    end
endmodule
