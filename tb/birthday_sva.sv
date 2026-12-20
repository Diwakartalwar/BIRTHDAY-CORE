`timescale 1ns/1ps
// Protocol invariant checker (SVA-style assertions) for BIRTHDAY-CORE.
// Uses immediate assertions so it runs cleanly on Icarus Verilog, Verilator,
// and commercial simulators alike.
module birthday_sva_monitor #(
    parameter integer NUM_CORES = 4
) (
    input logic                        clk,
    input logic                        rst_n,
    input logic [NUM_CORES*2-1:0]      m_req_ready,
    input logic [NUM_CORES*2-1:0]      m_resp_valid,
    input logic [NUM_CORES*2-1:0]      m_req_is_sc,
    input logic                        s_req_valid,
    input logic                        s_req_ready,
    input logic                        s_req_write,
    input logic                        snoop_valid,
    input logic [NUM_CORES-1:0]        trap
);
    integer c;
    integer ready_cnt;
    integer resp_cnt;

    always @(posedge clk) begin
        if (rst_n) begin
            // At most one master granted per cycle
            ready_cnt = 0;
            resp_cnt  = 0;
            for (c = 0; c < NUM_CORES * 2; c = c + 1) begin
                if (m_req_ready[c])  ready_cnt = ready_cnt + 1;
                if (m_resp_valid[c]) resp_cnt  = resp_cnt + 1;
            end
            if (ready_cnt > 1)
                $fatal(1, "SVA FAIL: multiple xbar grants in one cycle (%b)", m_req_ready);
            if (resp_cnt > 1)
                $fatal(1, "SVA FAIL: multiple xbar responses in one cycle (%b)", m_resp_valid);

            // Snoop must only fire on an accepted slave write
            if (snoop_valid && !(s_req_valid && s_req_ready && s_req_write))
                $fatal(1, "SVA FAIL: snoop_valid without accepted slave write");

            // No X on core trap outputs
            for (c = 0; c < NUM_CORES; c = c + 1) begin
                if (^trap[c] === 1'bx)
                    $fatal(1, "SVA FAIL: X on trap[%0d]", c);
            end
        end
    end
endmodule
