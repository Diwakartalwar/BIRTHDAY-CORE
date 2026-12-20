`timescale 1ns/1ps
// Synthesizable RISC-V Sv32 MMU:
//   - 2-level hardware page-table walker (4 KiB pages + 4 MiB superpages)
//   - 16-entry fully-associative TLB (round-robin replacement)
//   - Full R/W/X/U/V/G/A/D permission checks for S-mode and U-mode
//   - SFENCE.VMA flush support
//   - Bare passthrough when satp[31] == 0 or priv_mode == M-mode (2'b11)
//
// Access type encoding (acc_type):
//   2'b00 = instruction fetch
//   2'b01 = load
//   2'b10 = store / AMO
module sv32_mmu #(
    parameter integer TLB_ENTRIES = 16
) (
    input  logic        clk,
    input  logic        rst_n,

    // CSR controls
    input  logic [31:0] satp,       // [31]=MODE (1=Sv32), [21:0]=root PPN
    input  logic [1:0]  priv_mode,  // 2'b00=U, 2'b01=S, 2'b11=M
    input  logic        mstatus_sum,// Permit S-mode access to U pages
    input  logic        mstatus_mxr,// Make executable pages readable
    input  logic        sfence_vma, // Flush entire TLB

    // CPU translation request
    input  logic        req_valid,
    input  logic [31:0] req_vaddr,
    input  logic [1:0]  req_type,
    output logic        resp_valid,
    output logic [33:0] resp_paddr,
    output logic        resp_fault,

    // Page-table walker memory port (read-only 32-bit word handshake)
    output logic        ptw_req_valid,
    input  logic        ptw_req_ready,
    output logic [33:0] ptw_req_paddr,
    input  logic        ptw_resp_valid,
    input  logic        ptw_resp_err,
    input  logic [31:0] ptw_resp_rdata
);
    localparam integer TLB_PW = (TLB_ENTRIES > 1) ? $clog2(TLB_ENTRIES) : 1;

    // 16-entry TLB
    logic [TLB_ENTRIES-1:0] tlb_valid_q;
    logic [19:0]            tlb_vpn_q  [0:TLB_ENTRIES-1];
    logic [21:0]            tlb_ppn_q  [0:TLB_ENTRIES-1];
    logic [7:0]             tlb_flag_q [0:TLB_ENTRIES-1]; // PTE[7:0]: D,A,G,U,X,W,R,V
    logic [TLB_ENTRIES-1:0] tlb_mega_q;                   // 1 = 4 MiB superpage
    logic [TLB_PW-1:0]      tlb_repl_q;

    typedef enum logic [2:0] {IDLE, PTW_L1_REQ, PTW_L1_WAIT, PTW_L0_REQ, PTW_L0_WAIT} state_t;
    state_t state;

    logic [31:0] req_vaddr_q;
    logic [1:0]  req_type_q;
    logic [21:0] l1_ppn_q;

    logic        mmu_active;
    logic [19:0] req_vpn;
    logic [9:0]  req_vpn1, req_vpn0;
    logic [11:0] req_off;

    logic        tlb_hit;
    logic [21:0] tlb_hit_ppn;
    logic [7:0]  tlb_hit_flags;
    logic        tlb_hit_mega;

    logic        resp_valid_q, resp_fault_q;
    logic [33:0] resp_paddr_q;

    integer      i, ic;

    function automatic logic check_perm(
        input logic [7:0] flags,
        input logic [1:0] atype,
        input logic [1:0] priv,
        input logic       sum,
        input logic       mxr
    );
        logic v, r, w, x, u, a, d;
        logic type_ok, priv_ok, ad_ok;
        begin
            v = flags[0]; r = flags[1]; w = flags[2]; x = flags[3];
            u = flags[4]; a = flags[6]; d = flags[7];
            case (atype)
                2'b00:   type_ok = x;
                2'b01:   type_ok = r || (mxr && x);
                2'b10:   type_ok = w && r;
                default: type_ok = 1'b0;
            endcase
            if (priv == 2'b00)
                priv_ok = u;
            else if (priv == 2'b01)
                priv_ok = (!u) || (sum && (atype != 2'b00));
            else
                priv_ok = 1'b1;
            ad_ok = a && ((atype != 2'b10) || d);
            check_perm = v && type_ok && priv_ok && ad_ok;
        end
    endfunction

    assign mmu_active = satp[31] && (priv_mode != 2'b11);
    assign req_vpn    = req_vaddr[31:12];
    assign req_vpn1   = req_vaddr[31:22];
    assign req_vpn0   = req_vaddr[21:12];
    assign req_off    = req_vaddr[11:0];

    // Associative TLB lookup
    always_comb begin
        tlb_hit       = 1'b0;
        tlb_hit_ppn   = 22'd0;
        tlb_hit_flags = 8'd0;
        tlb_hit_mega  = 1'b0;
        for (ic = 0; ic < TLB_ENTRIES; ic = ic + 1) begin
            if (tlb_valid_q[ic] &&
                (tlb_mega_q[ic] ? (tlb_vpn_q[ic][19:10] == req_vpn1)
                                : (tlb_vpn_q[ic] == req_vpn))) begin
                tlb_hit       = 1'b1;
                tlb_hit_ppn   = tlb_ppn_q[ic];
                tlb_hit_flags = tlb_flag_q[ic];
                tlb_hit_mega  = tlb_mega_q[ic];
            end
        end
    end

    // PTW memory request outputs
    always_comb begin
        ptw_req_valid = 1'b0;
        ptw_req_paddr = 34'd0;
        if (state == PTW_L1_REQ) begin
            ptw_req_valid = 1'b1;
            ptw_req_paddr = {satp[21:0], req_vaddr_q[31:22], 2'b00};
        end else if (state == PTW_L0_REQ) begin
            ptw_req_valid = 1'b1;
            ptw_req_paddr = {l1_ppn_q, req_vaddr_q[21:12], 2'b00};
        end
    end

    // Translation response: bare / TLB hit return immediately in IDLE; PTW pulses resp_valid_q
    always_comb begin
        resp_valid = resp_valid_q;
        resp_paddr = resp_paddr_q;
        resp_fault = resp_fault_q;

        if ((state == IDLE) && req_valid) begin
            if (!mmu_active) begin
                resp_valid = 1'b1;
                resp_paddr = {2'b00, req_vaddr};
                resp_fault = 1'b0;
            end else if (tlb_hit) begin
                resp_valid = 1'b1;
                resp_paddr = tlb_hit_mega
                             ? {tlb_hit_ppn[21:10], req_vaddr[21:0]}
                             : {tlb_hit_ppn, req_off};
                resp_fault = !check_perm(tlb_hit_flags, req_type, priv_mode, mstatus_sum, mstatus_mxr);
            end
        end
    end

    // Helper wires for incoming PTE
    logic        pte_v, pte_r, pte_w, pte_x, pte_leaf, pte_bad;
    logic [21:0] pte_ppn;
    assign pte_v    = ptw_resp_rdata[0];
    assign pte_r    = ptw_resp_rdata[1];
    assign pte_w    = ptw_resp_rdata[2];
    assign pte_x    = ptw_resp_rdata[3];
    assign pte_ppn  = ptw_resp_rdata[31:10];
    assign pte_leaf = pte_r || pte_x;
    assign pte_bad  = ptw_resp_err || !pte_v || (!pte_r && pte_w);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            tlb_valid_q  <= {TLB_ENTRIES{1'b0}};
            tlb_mega_q   <= {TLB_ENTRIES{1'b0}};
            tlb_repl_q   <= '0;
            for (i = 0; i < TLB_ENTRIES; i = i + 1) begin
                tlb_vpn_q[i]  <= 20'd0;
                tlb_ppn_q[i]  <= 22'd0;
                tlb_flag_q[i] <= 8'd0;
            end
            req_vaddr_q  <= 32'd0;
            req_type_q   <= 2'd0;
            l1_ppn_q     <= 22'd0;
            resp_valid_q <= 1'b0;
            resp_fault_q <= 1'b0;
            resp_paddr_q <= 34'd0;
        end else begin
            resp_valid_q <= 1'b0;
            resp_fault_q <= 1'b0;

            if (sfence_vma) begin
                tlb_valid_q <= {TLB_ENTRIES{1'b0}};
                tlb_repl_q  <= '0;
            end

            case (state)
                IDLE: begin
                    if (req_valid && mmu_active && !tlb_hit && !sfence_vma) begin
                        req_vaddr_q <= req_vaddr;
                        req_type_q  <= req_type;
                        state       <= PTW_L1_REQ;
                    end
                end
                PTW_L1_REQ: begin
                    if (ptw_req_ready)
                        state <= PTW_L1_WAIT;
                end
                PTW_L1_WAIT: begin
                    if (ptw_resp_valid) begin
                        if (pte_bad) begin
                            resp_valid_q <= 1'b1;
                            resp_fault_q <= 1'b1;
                            resp_paddr_q <= 34'd0;
                            state        <= IDLE;
                        end else if (pte_leaf) begin
                            // 4 MiB superpage: PPN[0] (bits [9:0]) must be zero
                            if (pte_ppn[9:0] != 10'd0) begin
                                resp_valid_q <= 1'b1;
                                resp_fault_q <= 1'b1;
                                state        <= IDLE;
                            end else begin
                                if (!sfence_vma) begin
                                    tlb_valid_q[tlb_repl_q] <= 1'b1;
                                    tlb_vpn_q[tlb_repl_q]   <= {req_vaddr_q[31:22], 10'd0};
                                    tlb_ppn_q[tlb_repl_q]   <= pte_ppn;
                                    tlb_flag_q[tlb_repl_q]  <= ptw_resp_rdata[7:0];
                                    tlb_mega_q[tlb_repl_q]  <= 1'b1;
                                    tlb_repl_q              <= tlb_repl_q + {{(TLB_PW-1){1'b0}}, 1'b1};
                                end
                                resp_valid_q <= 1'b1;
                                resp_paddr_q <= {pte_ppn[21:10], req_vaddr_q[21:0]};
                                resp_fault_q <= !check_perm(ptw_resp_rdata[7:0], req_type_q, priv_mode, mstatus_sum, mstatus_mxr);
                                state        <= IDLE;
                            end
                        end else begin
                            l1_ppn_q <= pte_ppn;
                            state    <= PTW_L0_REQ;
                        end
                    end
                end
                PTW_L0_REQ: begin
                    if (ptw_req_ready)
                        state <= PTW_L0_WAIT;
                end
                PTW_L0_WAIT: begin
                    if (ptw_resp_valid) begin
                        if (pte_bad || !pte_leaf) begin
                            resp_valid_q <= 1'b1;
                            resp_fault_q <= 1'b1;
                            resp_paddr_q <= 34'd0;
                        end else begin
                            if (!sfence_vma) begin
                                tlb_valid_q[tlb_repl_q] <= 1'b1;
                                tlb_vpn_q[tlb_repl_q]   <= req_vaddr_q[31:12];
                                tlb_ppn_q[tlb_repl_q]   <= pte_ppn;
                                tlb_flag_q[tlb_repl_q]  <= ptw_resp_rdata[7:0];
                                tlb_mega_q[tlb_repl_q]  <= 1'b0;
                                tlb_repl_q              <= tlb_repl_q + {{(TLB_PW-1){1'b0}}, 1'b1};
                            end
                            resp_valid_q <= 1'b1;
                            resp_paddr_q <= {pte_ppn, req_vaddr_q[11:0]};
                            resp_fault_q <= !check_perm(ptw_resp_rdata[7:0], req_type_q, priv_mode, mstatus_sum, mstatus_mxr);
                        end
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
