`timescale 1ns/1ps
// RV32M multiplier/divider unit:
//   - MUL / MULH / MULHSU / MULHU: 1-cycle signed 33x33 multiplier (fast path)
//   - DIV / DIVU / REM / REMU: restoring divider with leading-zero skip and
//     early exit for div-by-zero, signed overflow, and |dividend| < |divisor|.
module birthday_muldiv (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic [2:0]  op,
    input  logic [31:0] a,
    input  logic [31:0] b,
    output logic        done,
    output logic [31:0] y
);
    typedef enum logic [1:0] {IDLE, RUN, FINISH} state_t;
    state_t state;

    logic [31:0] a_q;
    logic        is_rem_q;
    logic        q_neg_q, r_neg_q;
    logic        div_zero_q, div_ovf_q;
    logic [31:0] b_mag_q;
    logic [32:0] rem;
    logic [31:0] quot;
    logic [4:0]  cnt;

    logic        is_div_d, mul_a_signed_d, mul_b_signed_d, div_signed_d;
    logic        a_neg_d, b_neg_d;
    logic [31:0] a_mag_d, b_mag_d;
    logic [4:0]  a_clz;
    logic        clz_found;
    logic        div_early_d;
    logic        div_zero_d, div_ovf_d;

    logic signed [32:0] mul_a_ext, mul_b_ext;
    logic signed [65:0] mul_prod;

    logic [32:0] trial_rem, diff;
    integer      ci;
    integer      clz_tmp;

    assign is_div_d       = op[2];
    assign mul_a_signed_d = (op == 3'b001) || (op == 3'b010);
    assign mul_b_signed_d = (op == 3'b001);
    assign div_signed_d   = !op[0];

    assign mul_a_ext = {mul_a_signed_d && a[31], a};
    assign mul_b_ext = {mul_b_signed_d && b[31], b};
    assign mul_prod  = mul_a_ext * mul_b_ext;

    assign a_neg_d    = div_signed_d && a[31];
    assign b_neg_d    = div_signed_d && b[31];
    assign a_mag_d    = a_neg_d ? (~a + 32'd1) : a;
    assign b_mag_d    = b_neg_d ? (~b + 32'd1) : b;
    assign div_zero_d = (b == 32'd0);
    assign div_ovf_d  = div_signed_d && (a == 32'h8000_0000) && (b == 32'hFFFF_FFFF);
    assign div_early_d = div_zero_d || div_ovf_d || (a_mag_d < b_mag_d);

    // Leading-zero count of dividend magnitude (0..31 when a_mag_d != 0)
    always_comb begin
        a_clz     = 5'd0;
        clz_found = 1'b0;
        clz_tmp   = 0;
        for (ci = 31; ci >= 0; ci = ci - 1) begin
            if (!clz_found && a_mag_d[ci]) begin
                clz_tmp   = 31 - ci;
                a_clz     = clz_tmp[4:0];
                clz_found = 1'b1;
            end
        end
    end

    assign trial_rem = {rem[31:0], quot[31]};
    assign diff      = trial_rem - {1'b0, b_mag_q};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            done       <= 1'b0;
            y          <= 32'd0;
            a_q        <= 32'd0;
            is_rem_q   <= 1'b0;
            q_neg_q    <= 1'b0;
            r_neg_q    <= 1'b0;
            div_zero_q <= 1'b0;
            div_ovf_q  <= 1'b0;
            b_mag_q    <= 32'd0;
            rem        <= 33'd0;
            quot       <= 32'd0;
            cnt        <= 5'd0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    if (start) begin
                        if (!is_div_d) begin
                            // 1-cycle fast multiply path
                            y     <= (op == 3'b000) ? mul_prod[31:0] : mul_prod[63:32];
                            done  <= 1'b1;
                            state <= IDLE;
                        end else begin
                            a_q        <= a;
                            is_rem_q   <= op[1];
                            q_neg_q    <= a_neg_d ^ b_neg_d;
                            r_neg_q    <= a_neg_d;
                            div_zero_q <= div_zero_d;
                            div_ovf_q  <= div_ovf_d;
                            b_mag_q    <= b_mag_d;
                            if (div_early_d) begin
                                // Zero/overflow or |a| < |b|: quotient=0, remainder=a_mag
                                rem   <= {1'b0, a_mag_d};
                                quot  <= 32'd0;
                                cnt   <= 5'd31;
                                state <= FINISH;
                            end else begin
                                // Skip leading zero iterations of dividend
                                rem   <= 33'd0;
                                quot  <= a_mag_d << a_clz;
                                cnt   <= a_clz;
                                state <= RUN;
                            end
                        end
                    end
                end
                RUN: begin
                    if (!diff[32]) begin
                        rem  <= diff;
                        quot <= {quot[30:0], 1'b1};
                    end else begin
                        rem  <= trial_rem;
                        quot <= {quot[30:0], 1'b0};
                    end
                    if (cnt == 5'd31)
                        state <= FINISH;
                    else
                        cnt <= cnt + 5'd1;
                end
                FINISH: begin
                    if (div_zero_q) begin
                        y <= is_rem_q ? a_q : 32'hFFFF_FFFF;
                    end else if (div_ovf_q) begin
                        y <= is_rem_q ? 32'd0 : 32'h8000_0000;
                    end else if (is_rem_q) begin
                        y <= r_neg_q ? (~rem[31:0] + 32'd1) : rem[31:0];
                    end else begin
                        y <= q_neg_q ? (~quot + 32'd1) : quot;
                    end
                    done  <= 1'b1;
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
