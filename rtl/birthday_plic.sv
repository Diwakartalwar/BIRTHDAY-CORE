`timescale 1ns/1ps
// Synthesizable RISC-V Platform-Level Interrupt Controller (PLIC).
// Supports Linux-style MMIO register layout (offset within PLIC base, e.g. 0x0C00_0000):
//   0x00_0000 + 4*s       : Source priority (s = 1..NUM_SOURCES-1, 3-bit, 0=disabled)
//   0x00_1000             : Pending bitmap (RO, bit s = source s pending)
//   0x00_2000 + 0x80*h    : Enable bitmap for hart h (RW)
//   0x20_0000 + 0x1000*h  : Priority threshold for hart h (RW, 3-bit)
//   0x20_0004 + 0x1000*h  : Claim (R returns highest-priority ID & marks claimed) /
//                           Complete (W releases source ID)
module birthday_plic #(
    parameter integer NUM_SOURCES = 8,
    parameter integer NUM_HARTS   = 4
) (
    input  logic                    clk,
    input  logic                    rst_n,

    input  logic [NUM_SOURCES-1:0]  src_irq,       // Level-triggered inputs (bit 0 unused)
    output logic [NUM_HARTS-1:0]    irq_out,       // External interrupt per hart

    input  logic                    req_valid,
    input  logic                    req_write,
    input  logic [23:0]             req_offset,
    input  logic [31:0]             req_wdata,
    output logic                    resp_valid,
    output logic [31:0]             resp_rdata
);
    localparam integer SRC_W = (NUM_SOURCES > 1) ? $clog2(NUM_SOURCES) : 1;

    logic [2:0]             prio_q    [0:NUM_SOURCES-1];
    logic [NUM_SOURCES-1:0] pending_q;
    logic [NUM_SOURCES-1:0] claimed_q;
    logic [NUM_SOURCES-1:0] enable_q  [0:NUM_HARTS-1];
    logic [2:0]             thresh_q  [0:NUM_HARTS-1];

    logic [SRC_W-1:0]       best_id   [0:NUM_HARTS-1];
    logic [2:0]             best_prio [0:NUM_HARTS-1];

    integer h, s, hc, sc;

    // Arbitrate highest-priority pending, enabled, unclaimed source per hart
    always_comb begin
        for (hc = 0; hc < NUM_HARTS; hc = hc + 1) begin
            best_id[hc]   = '0;
            best_prio[hc] = 3'd0;
            for (sc = 1; sc < NUM_SOURCES; sc = sc + 1) begin
                if (pending_q[sc] && !claimed_q[sc] && enable_q[hc][sc] &&
                    (prio_q[sc] > thresh_q[hc]) && (prio_q[sc] > best_prio[hc])) begin
                    best_id[hc]   = sc[SRC_W-1:0];
                    best_prio[hc] = prio_q[sc];
                end
            end
            irq_out[hc] = (best_id[hc] != '0);
        end
    end

    // Decode MMIO offsets
    logic [23:0] off_w;
    logic        is_prio, is_pend, is_en, is_ctx;
    logic [7:0]  en_hart, ctx_hart;
    logic [11:0] ctx_sub;
    logic [SRC_W-1:0] prio_idx;

    assign off_w    = {req_offset[23:2], 2'b00};
    assign is_prio  = (off_w < 24'h00_1000);
    assign prio_idx = off_w[SRC_W+1:2];
    assign is_pend  = (off_w == 24'h00_1000);
    assign is_en    = (off_w >= 24'h00_2000) && (off_w < 24'h00_3000);
    assign en_hart  = {3'b000, off_w[11:7]};
    assign is_ctx   = (off_w >= 24'h20_0000);
    assign ctx_hart = off_w[19:12];
    assign ctx_sub  = off_w[11:0];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending_q  <= {NUM_SOURCES{1'b0}};
            claimed_q  <= {NUM_SOURCES{1'b0}};
            resp_valid <= 1'b0;
            resp_rdata <= 32'd0;
            for (s = 0; s < NUM_SOURCES; s = s + 1)
                prio_q[s] <= 3'd0;
            for (h = 0; h < NUM_HARTS; h = h + 1) begin
                enable_q[h] <= {NUM_SOURCES{1'b0}};
                thresh_q[h] <= 3'd0;
            end
        end else begin
            resp_valid <= 1'b0;

            // Gateway: latch active level-triggered sources that aren't currently claimed
            for (s = 1; s < NUM_SOURCES; s = s + 1) begin
                if (src_irq[s] && !claimed_q[s])
                    pending_q[s] <= 1'b1;
            end

            if (req_valid) begin
                resp_valid <= 1'b1;
                resp_rdata <= 32'd0;

                if (req_write) begin
                    if (is_prio && (prio_idx != '0) && ({1'b0, prio_idx} < NUM_SOURCES[SRC_W:0])) begin
                        prio_q[prio_idx] <= req_wdata[2:0];
                    end else if (is_en && (en_hart < NUM_HARTS[7:0])) begin
                        enable_q[en_hart] <= req_wdata[NUM_SOURCES-1:0] & ~{{(NUM_SOURCES-1){1'b0}}, 1'b1};
                    end else if (is_ctx && (ctx_hart < NUM_HARTS[7:0])) begin
                        if (ctx_sub == 12'h000)
                            thresh_q[ctx_hart] <= req_wdata[2:0];
                        else if (ctx_sub == 12'h004) begin
                            // Complete: clear claimed bit (and re-latch next cycle if line still high)
                            if ((req_wdata[SRC_W-1:0] != '0) && (req_wdata < NUM_SOURCES))
                                claimed_q[req_wdata[SRC_W-1:0]] <= 1'b0;
                        end
                    end
                end else begin
                    if (is_prio && ({1'b0, prio_idx} < NUM_SOURCES[SRC_W:0])) begin
                        resp_rdata <= {29'd0, prio_q[prio_idx]};
                    end else if (is_pend) begin
                        resp_rdata <= {{(32-NUM_SOURCES){1'b0}}, pending_q};
                    end else if (is_en && (en_hart < NUM_HARTS[7:0])) begin
                        resp_rdata <= {{(32-NUM_SOURCES){1'b0}}, enable_q[en_hart]};
                    end else if (is_ctx && (ctx_hart < NUM_HARTS[7:0])) begin
                        if (ctx_sub == 12'h000)
                            resp_rdata <= {29'd0, thresh_q[ctx_hart]};
                        else if (ctx_sub == 12'h004) begin
                            // Claim: return winning ID, clear pending, set claimed
                            resp_rdata <= {{(32-SRC_W){1'b0}}, best_id[ctx_hart]};
                            if (best_id[ctx_hart] != '0) begin
                                pending_q[best_id[ctx_hart]] <= 1'b0;
                                claimed_q[best_id[ctx_hart]] <= 1'b1;
                            end
                        end
                    end
                end
            end
        end
    end
endmodule
