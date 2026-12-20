`timescale 1ns/1ps
// Parameterized multi-core BIRTHDAY-CORE cluster sharing a single unified
// backing-memory port via birthday_xbar (2 masters per core: imem and dmem).
//
// Features:
//   - Unique mhartid (0 .. NUM_CORES-1) per core.
//   - Write-invalidate snoop coherency for private write-through D-caches.
//   - Full RV32A atomics: LR.W / SC.W reservation tracking and locked AMO*.W
//     serialized in birthday_xbar.
module birthday_multicore #(
    parameter integer NUM_CORES = 4
) (
    input  logic                        clk,
    input  logic                        rst_n,

    // Shared unified backing-memory port
    output logic                        mem_req_valid,
    input  logic                        mem_req_ready,
    output logic                        mem_req_write,
    output logic [31:0]                 mem_req_addr,
    output logic [31:0]                 mem_req_wdata,
    output logic [3:0]                  mem_req_wstrb,
    input  logic                        mem_resp_valid,
    input  logic                        mem_resp_err,
    input  logic [31:0]                 mem_resp_rdata,

    // Per-core interrupts
    input  logic [NUM_CORES-1:0]        irq_timer,
    input  logic [NUM_CORES-1:0]        irq_soft,
    input  logic [NUM_CORES-1:0]        irq_ext,

    // Per-core debug / status + UART + boost control
    output logic [NUM_CORES*32-1:0]     pc_debug,
    output logic [NUM_CORES-1:0]        trap,
    output logic [NUM_CORES-1:0]        uart_tx_valid,
    output logic [NUM_CORES*8-1:0]      uart_tx_data,
    output logic                        boost_en,
    input  logic                        boost_active
);
    localparam integer NUM_MASTERS = NUM_CORES * 2;
    localparam integer IDX_W       = (NUM_MASTERS > 1) ? $clog2(NUM_MASTERS) : 1;

    logic [NUM_MASTERS-1:0]      m_req_valid;
    logic [NUM_MASTERS-1:0]      m_req_ready;
    logic [NUM_MASTERS-1:0]      m_req_write;
    logic [NUM_MASTERS*32-1:0]   m_req_addr;
    logic [NUM_MASTERS*32-1:0]   m_req_wdata;
    logic [NUM_MASTERS*4-1:0]    m_req_wstrb;
    logic [NUM_MASTERS-1:0]      m_req_is_lr;
    logic [NUM_MASTERS-1:0]      m_req_is_sc;
    logic [NUM_MASTERS-1:0]      m_req_lock;
    logic [NUM_MASTERS-1:0]      m_resp_valid;
    logic [NUM_MASTERS-1:0]      m_resp_err;
    logic [NUM_MASTERS*32-1:0]   m_resp_rdata;

    logic                        snoop_valid;
    logic [31:0]                 snoop_addr;
    logic [IDX_W-1:0]            snoop_master;
    logic [NUM_CORES-1:0]        core_boost_en;

    assign boost_en = |core_boost_en;

    genvar g;
    generate
        for (g = 0; g < NUM_CORES; g = g + 1) begin : gen_core
            localparam integer IM_IDX = g * 2;
            localparam integer DM_IDX = g * 2 + 1;
            localparam logic [31:0] CORE_HART_ID = g;
            localparam logic [IDX_W-1:0] DM_MASTER_ID = DM_IDX[IDX_W-1:0];

            // Instruction port is strictly read-only and non-atomic
            assign m_req_write[IM_IDX]            = 1'b0;
            assign m_req_wdata[IM_IDX*32 +: 32]   = 32'b0;
            assign m_req_wstrb[IM_IDX*4 +: 4]     = 4'b0000;
            assign m_req_is_lr[IM_IDX]            = 1'b0;
            assign m_req_is_sc[IM_IDX]            = 1'b0;
            assign m_req_lock[IM_IDX]             = 1'b0;

            birthday_soc #(
                .HART_ID(CORE_HART_ID),
                .ENABLE_SNOOP(1)
            ) u_soc (
                .clk(clk),
                .rst_n(rst_n),

                .imem_req_valid(m_req_valid[IM_IDX]),
                .imem_req_ready(m_req_ready[IM_IDX]),
                .imem_req_addr(m_req_addr[IM_IDX*32 +: 32]),
                .imem_resp_valid(m_resp_valid[IM_IDX]),
                .imem_resp_err(m_resp_err[IM_IDX]),
                .imem_resp_rdata(m_resp_rdata[IM_IDX*32 +: 32]),

                .dmem_req_valid(m_req_valid[DM_IDX]),
                .dmem_req_ready(m_req_ready[DM_IDX]),
                .dmem_req_write(m_req_write[DM_IDX]),
                .dmem_req_addr(m_req_addr[DM_IDX*32 +: 32]),
                .dmem_req_wdata(m_req_wdata[DM_IDX*32 +: 32]),
                .dmem_req_wstrb(m_req_wstrb[DM_IDX*4 +: 4]),
                .dmem_req_is_lr(m_req_is_lr[DM_IDX]),
                .dmem_req_is_sc(m_req_is_sc[DM_IDX]),
                .dmem_req_lock(m_req_lock[DM_IDX]),
                .dmem_resp_valid(m_resp_valid[DM_IDX]),
                .dmem_resp_err(m_resp_err[DM_IDX]),
                .dmem_resp_rdata(m_resp_rdata[DM_IDX*32 +: 32]),

                // Invalidate this core's D-cache on writes from any other core
                .snoop_inv_valid(snoop_valid && (snoop_master != DM_MASTER_ID)),
                .snoop_inv_addr(snoop_addr),

                .irq_timer(irq_timer[g]),
                .irq_soft(irq_soft[g]),
                .irq_ext(irq_ext[g]),

                .pc_debug(pc_debug[g*32 +: 32]),
                .trap(trap[g]),
                .uart_tx_valid(uart_tx_valid[g]),
                .uart_tx_data(uart_tx_data[g*8 +: 8]),
                .boost_en(core_boost_en[g]),
                .boost_active(boost_active)
            );
        end
    endgenerate

    birthday_xbar #(
        .NUM_MASTERS(NUM_MASTERS)
    ) u_xbar (
        .clk(clk),
        .rst_n(rst_n),

        .m_req_valid(m_req_valid),
        .m_req_ready(m_req_ready),
        .m_req_write(m_req_write),
        .m_req_addr(m_req_addr),
        .m_req_wdata(m_req_wdata),
        .m_req_wstrb(m_req_wstrb),
        .m_req_is_lr(m_req_is_lr),
        .m_req_is_sc(m_req_is_sc),
        .m_req_lock(m_req_lock),
        .m_resp_valid(m_resp_valid),
        .m_resp_err(m_resp_err),
        .m_resp_rdata(m_resp_rdata),

        .s_req_valid(mem_req_valid),
        .s_req_ready(mem_req_ready),
        .s_req_write(mem_req_write),
        .s_req_addr(mem_req_addr),
        .s_req_wdata(mem_req_wdata),
        .s_req_wstrb(mem_req_wstrb),
        .s_resp_valid(mem_resp_valid),
        .s_resp_err(mem_resp_err),
        .s_resp_rdata(mem_resp_rdata),

        .snoop_valid(snoop_valid),
        .snoop_addr(snoop_addr),
        .snoop_master(snoop_master)
    );
endmodule
