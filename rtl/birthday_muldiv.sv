`timescale 1ns/1ps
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

    logic [2:0]  op_q;
    logic [31:0] a_q;
    logic        is_div_q, is_rem_q;
    logic        prod_neg_q, q_neg_q, r_neg_q;
    logic        div_zero_q, div_ovf_q;
    logic [31:0] a_mag_q, b_mag_q;
    logic [63:0] acc;
    logic [32:0] rem;
    logic [31:0] quot;
    logic [4:0]  cnt;

    logic        is_div_d, mul_a_signed_d, mul_b_signed_d, div_signed_d;
    logic        a_signed_d, b_signed_d, a_neg_d, b_neg_d;
    logic [31:0] a_mag_d, b_mag_d;

    logic [32:0] mul_sum;
    logic [32:0] trial_rem, diff;
    logic [63:0] prod_corr;

    assign is_div_d       = op[2];
    assign mul_a_signed_d = (op == 3'b001) || (op == 3'b010);
    assign mul_b_signed_d = (op == 3'b001);
    assign div_signed_d   = !op[0];
    assign a_signed_d     = is_div_d ? div_signed_d : mul_a_signed_d;
    assign b_signed_d     = is_div_d ? div_signed_d : mul_b_signed_d;
    assign a_neg_d        = a_signed_d && a[31];
    assign b_neg_d        = b_signed_d && b[31];
    assign a_mag_d        = a_neg_d ? (~a + 32'd1) : a;
    assign b_mag_d        = b_neg_d ? (~b + 32'd1) : b;

    assign mul_sum   = acc[0] ? ({1'b0, acc[63:32]} + {1'b0, a_mag_q}) : {1'b0, acc[63:32]};
    assign trial_rem = {rem[31:0], quot[31]};
    assign diff      = trial_rem - {1'b0, b_mag_q};
    assign prod_corr = prod_neg_q ? (~acc + 64'd1) : acc;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            done       <= 1'b0;
            y          <= 32'd0;
            op_q       <= 3'd0;
            a_q        <= 32'd0;
            is_div_q   <= 1'b0;
            is_rem_q   <= 1'b0;
            prod_neg_q <= 1'b0;
            q_neg_q    <= 1'b0;
            r_neg_q    <= 1'b0;
            div_zero_q <= 1'b0;
            div_ovf_q  <= 1'b0;
            a_mag_q    <= 32'd0;
            b_mag_q    <= 32'd0;
            acc        <= 64'd0;
            rem        <= 33'd0;
            quot       <= 32'd0;
            cnt        <= 5'd0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    if (start) begin
                        op_q       <= op;
                        a_q        <= a;
                        is_div_q   <= is_div_d;
                        is_rem_q   <= op[1];
                        prod_neg_q <= a_neg_d ^ b_neg_d;
                        q_neg_q    <= a_neg_d ^ b_neg_d;
                        r_neg_q    <= a_neg_d;
                        div_zero_q <= (b == 32'd0);
                        div_ovf_q  <= is_div_d && div_signed_d &&
                                      (a == 32'h8000_0000) && (b == 32'hFFFF_FFFF);
                        a_mag_q    <= a_mag_d;
                        b_mag_q    <= b_mag_d;
                        acc        <= {32'd0, b_mag_d};
                        rem        <= 33'd0;
                        quot       <= a_mag_d;
                        cnt        <= 5'd0;
                        state      <= RUN;
                    end
                end
                RUN: begin
                    if (is_div_q) begin
                        if (!diff[32]) begin
                            rem  <= diff;
                            quot <= {quot[30:0], 1'b1};
                        end else begin
                            rem  <= trial_rem;
                            quot <= {quot[30:0], 1'b0};
                        end
                    end else begin
                        acc <= {mul_sum, acc[31:1]};
                    end
                    if (cnt == 5'd31)
                        state <= FINISH;
                    else
                        cnt <= cnt + 5'd1;
                end
                FINISH: begin
                    if (is_div_q) begin
                        if (div_zero_q) begin
                            y <= is_rem_q ? a_q : 32'hFFFF_FFFF;
                        end else if (div_ovf_q) begin
                            y <= is_rem_q ? 32'd0 : 32'h8000_0000;
                        end else if (is_rem_q) begin
                            y <= r_neg_q ? (~rem[31:0] + 32'd1) : rem[31:0];
                        end else begin
                            y <= q_neg_q ? (~quot + 32'd1) : quot;
                        end
                    end else begin
                        y <= (op_q == 3'b000) ? prod_corr[31:0] : prod_corr[63:32];
                    end
                    done  <= 1'b1;
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
