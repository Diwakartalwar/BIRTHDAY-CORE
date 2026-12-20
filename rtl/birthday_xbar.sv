`timescale 1ns/1ps
// Parameterized N-to-1 round-robin crossbar/arbiter for BIRTHDAY-CORE.
// Matches the decoupled req_valid/req_ready + resp_valid word handshake
// used by direct_mapped_cache and birthday_soc.
//
// Features:
//   - Round-robin arbitration with zero starvation.
//   - Write-invalidate snoop broadcast (snoop_valid / snoop_addr / snoop_master)
//     for multi-core write-through D-cache coherency.
//   - Atomic bus lock (m_lock) for indivisible AMO*.W read-modify-write.
//   - Hardware LR.W / SC.W reservation tracking at the serialization point
//     (m_is_lr / m_is_sc), returning 0 on SC success and 1 on SC failure.
module birthday_xbar #(
    parameter integer NUM_MASTERS = 4
) (
    input  logic                        clk,
    input  logic                        rst_n,

    // Master ports (packed flat vectors for broad simulator/synthesis support)
    input  logic [NUM_MASTERS-1:0]      m_req_valid,
    output logic [NUM_MASTERS-1:0]      m_req_ready,
    input  logic [NUM_MASTERS-1:0]      m_req_write,
    input  logic [NUM_MASTERS*32-1:0]   m_req_addr,
    input  logic [NUM_MASTERS*32-1:0]   m_req_wdata,
    input  logic [NUM_MASTERS*4-1:0]    m_req_wstrb,
    input  logic [NUM_MASTERS-1:0]      m_req_is_lr,
    input  logic [NUM_MASTERS-1:0]      m_req_is_sc,
    input  logic [NUM_MASTERS-1:0]      m_req_lock,
    output logic [NUM_MASTERS-1:0]      m_resp_valid,
    output logic [NUM_MASTERS-1:0]      m_resp_err,
    output logic [NUM_MASTERS*32-1:0]   m_resp_rdata,

    // Shared slave port
    output logic                        s_req_valid,
    input  logic                        s_req_ready,
    output logic                        s_req_write,
    output logic [31:0]                 s_req_addr,
    output logic [31:0]                 s_req_wdata,
    output logic [3:0]                  s_req_wstrb,
    input  logic                        s_resp_valid,
    input  logic                        s_resp_err,
    input  logic [31:0]                 s_resp_rdata,

    // Coherency snoop-invalidate broadcast (fires when a write is accepted)
    output logic                        snoop_valid,
    output logic [31:0]                 snoop_addr,
    output logic [((NUM_MASTERS > 1) ? $clog2(NUM_MASTERS) : 1)-1:0] snoop_master
);
    localparam integer IDX_W = (NUM_MASTERS > 1) ? $clog2(NUM_MASTERS) : 1;

    typedef enum logic [1:0] {IDLE, WAIT_RESP, LOCKED} state_t;
    state_t state;

    logic [IDX_W-1:0]       rr_ptr_q;
    logic [IDX_W-1:0]       grant_q;
    logic                   grant_lock_q;
    logic                   grant_is_sc_q;

    // Per-master LR/SC reservations at the single serialization point
    logic [NUM_MASTERS-1:0] resv_valid_q;
    logic [31:0]            resv_addr_q [0:NUM_MASTERS-1];

    logic                   arb_valid;
    logic [IDX_W-1:0]       arb_idx;
    logic [31:0]            arb_addr;
    logic                   arb_sc_hit;
    logic [31:0]            grant_addr;

    integer i;
    integer cand;
    integer r;

    // Round-robin combinational arbitration starting from rr_ptr_q
    always_comb begin
        arb_valid = 1'b0;
        arb_idx   = rr_ptr_q;
        for (i = 0; i < NUM_MASTERS; i = i + 1) begin
            cand = rr_ptr_q + i;
            if (cand >= NUM_MASTERS)
                cand = cand - NUM_MASTERS;
            if (!arb_valid && m_req_valid[cand]) begin
                arb_valid = 1'b1;
                arb_idx   = cand[IDX_W-1:0];
            end
        end
        arb_addr   = m_req_addr[arb_idx*32 +: 32];
        arb_sc_hit = resv_valid_q[arb_idx] && (resv_addr_q[arb_idx] == {arb_addr[31:2], 2'b00});
        grant_addr = m_req_addr[grant_q*32 +: 32];
    end

    // Slave request mux (suppress slave write on failed SC.W)
    always_comb begin
        s_req_valid = 1'b0;
        s_req_write = 1'b0;
        s_req_addr  = 32'b0;
        s_req_wdata = 32'b0;
        s_req_wstrb = 4'b0;

        if ((state == IDLE) && arb_valid) begin
            if (!(m_req_is_sc[arb_idx] && !arb_sc_hit)) begin
                s_req_valid = 1'b1;
                s_req_write = m_req_write[arb_idx];
                s_req_addr  = arb_addr;
                s_req_wdata = m_req_wdata[arb_idx*32 +: 32];
                s_req_wstrb = m_req_wstrb[arb_idx*4 +: 4];
            end
        end else if ((state == LOCKED) && m_req_valid[grant_q] && m_req_lock[grant_q]) begin
            s_req_valid = 1'b1;
            s_req_write = m_req_write[grant_q];
            s_req_addr  = grant_addr;
            s_req_wdata = m_req_wdata[grant_q*32 +: 32];
            s_req_wstrb = m_req_wstrb[grant_q*4 +: 4];
        end
    end

    // Snoop-invalidate broadcast whenever a real write is accepted on the slave port
    assign snoop_valid  = s_req_valid && s_req_ready && s_req_write;
    assign snoop_addr   = s_req_addr;
    assign snoop_master = (state == LOCKED) ? grant_q : arb_idx;

    // Master ready and response routing
    always_comb begin
        m_req_ready  = {NUM_MASTERS{1'b0}};
        m_resp_valid = {NUM_MASTERS{1'b0}};
        m_resp_err   = {NUM_MASTERS{1'b0}};
        m_resp_rdata = {(NUM_MASTERS*32){1'b0}};

        if (state == IDLE) begin
            if (arb_valid) begin
                if (m_req_is_sc[arb_idx] && !arb_sc_hit) begin
                    // Failed SC.W completes immediately with rd = 1, no slave write
                    m_req_ready[arb_idx]           = 1'b1;
                    m_resp_valid[arb_idx]          = 1'b1;
                    m_resp_err[arb_idx]            = 1'b0;
                    m_resp_rdata[arb_idx*32 +: 32] = 32'd1;
                end else if (s_req_ready) begin
                    m_req_ready[arb_idx] = 1'b1;
                    if (s_resp_valid) begin
                        m_resp_valid[arb_idx]          = 1'b1;
                        m_resp_err[arb_idx]            = s_resp_err;
                        m_resp_rdata[arb_idx*32 +: 32] = m_req_is_sc[arb_idx] ? 32'd0 : s_resp_rdata;
                    end
                end
            end
        end else if (state == WAIT_RESP) begin
            if (s_resp_valid) begin
                m_resp_valid[grant_q]          = 1'b1;
                m_resp_err[grant_q]            = s_resp_err;
                m_resp_rdata[grant_q*32 +: 32] = grant_is_sc_q ? 32'd0 : s_resp_rdata;
            end
        end else if (state == LOCKED) begin
            if (m_req_valid[grant_q] && m_req_lock[grant_q] && s_req_ready) begin
                m_req_ready[grant_q] = 1'b1;
                if (s_resp_valid) begin
                    m_resp_valid[grant_q]          = 1'b1;
                    m_resp_err[grant_q]            = s_resp_err;
                    m_resp_rdata[grant_q*32 +: 32] = s_resp_rdata;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= IDLE;
            rr_ptr_q      <= '0;
            grant_q       <= '0;
            grant_lock_q  <= 1'b0;
            grant_is_sc_q <= 1'b0;
            resv_valid_q  <= {NUM_MASTERS{1'b0}};
            for (r = 0; r < NUM_MASTERS; r = r + 1)
                resv_addr_q[r] <= 32'b0;
        end else begin
            // Update LR/SC reservations when a real transaction is accepted
            if (s_req_valid && s_req_ready) begin
                if (s_req_write) begin
                    for (r = 0; r < NUM_MASTERS; r = r + 1) begin
                        if (resv_addr_q[r] == {s_req_addr[31:2], 2'b00})
                            resv_valid_q[r] <= 1'b0;
                    end
                end
                if ((state == IDLE) && m_req_is_lr[arb_idx]) begin
                    resv_valid_q[arb_idx] <= 1'b1;
                    resv_addr_q[arb_idx]  <= {arb_addr[31:2], 2'b00};
                end
                if ((state == IDLE) && m_req_is_sc[arb_idx]) begin
                    resv_valid_q[arb_idx] <= 1'b0;
                end
            end

            case (state)
                IDLE: begin
                    if (arb_valid) begin
                        if (m_req_is_sc[arb_idx] && !arb_sc_hit) begin
                            resv_valid_q[arb_idx] <= 1'b0;
                            if (arb_idx == (NUM_MASTERS - 1))
                                rr_ptr_q <= '0;
                            else
                                rr_ptr_q <= arb_idx + {{(IDX_W-1){1'b0}}, 1'b1};
                        end else if (s_req_ready) begin
                            grant_q       <= arb_idx;
                            grant_lock_q  <= m_req_lock[arb_idx];
                            grant_is_sc_q <= m_req_is_sc[arb_idx];
                            if (arb_idx == (NUM_MASTERS - 1))
                                rr_ptr_q <= '0;
                            else
                                rr_ptr_q <= arb_idx + {{(IDX_W-1){1'b0}}, 1'b1};
                            if (!s_resp_valid)
                                state <= WAIT_RESP;
                            else if (m_req_lock[arb_idx])
                                state <= LOCKED;
                        end
                    end
                end
                WAIT_RESP: begin
                    if (s_resp_valid) begin
                        if (grant_lock_q && m_req_lock[grant_q])
                            state <= LOCKED;
                        else
                            state <= IDLE;
                    end
                end
                LOCKED: begin
                    if (!m_req_lock[grant_q]) begin
                        grant_lock_q <= 1'b0;
                        state        <= IDLE;
                    end else if (m_req_valid[grant_q] && s_req_ready) begin
                        // Final beat of the locked RMW releases the lock on response
                        grant_lock_q  <= 1'b0;
                        grant_is_sc_q <= 1'b0;
                        if (s_resp_valid)
                            state <= IDLE;
                        else
                            state <= WAIT_RESP;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
