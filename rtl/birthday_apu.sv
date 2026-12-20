`timescale 1ns/1ps
// BIRTHDAY-APU: Unified-memory APU with 3-level cache hierarchy:
//   - L1 (private per core): 4 KiB I-cache + 4 KiB D-cache (8-entry WB FIFO)
//   - L2 (shared CPU cluster): 2-way set-associative, write-through to L3
//     (default 16 KiB = 2 ways * 2048 sets * 4B; configurable via L2_SETS)
//   - L3 / Shared APU LLC (CPU cluster + GPU): 2-way set-associative,
//     write-back + write-allocate (default 32 KiB = 2 ways * 4096 sets * 4B)
//   - 4-core coherent RV32IMA CPU cluster (birthday_multicore)
//   - 4-lane SIMT/SIMD compute GPU (birthday_gpu) mapped at 0x0300_xxxx
//   - Glitch-free 500 MHz base / 875 MHz boost clock controller
module birthday_apu #(
    parameter integer NUM_CORES = 4,
    parameter integer NUM_LANES = 4,
    parameter integer L2_SETS   = 2048,
    parameter integer L3_SETS   = 4096
) (
    input  logic                        clk_base,
    input  logic                        clk_boost,
    input  logic                        rst_n,

    // External backing-memory port (below shared L3 / APU LLC)
    output logic                        mem_req_valid,
    input  logic                        mem_req_ready,
    output logic                        mem_req_write,
    output logic [31:0]                 mem_req_addr,
    output logic [31:0]                 mem_req_wdata,
    output logic [3:0]                  mem_req_wstrb,
    input  logic                        mem_resp_valid,
    input  logic                        mem_resp_err,
    input  logic [31:0]                 mem_resp_rdata,

    // Per-core UART / status / clock observability
    output logic [NUM_CORES-1:0]        uart_tx_valid,
    output logic [NUM_CORES*8-1:0]      uart_tx_data,
    output logic [NUM_CORES*32-1:0]     pc_debug,
    output logic [NUM_CORES-1:0]        trap,
    output logic                        gpu_busy,
    output logic                        gpu_done,
    output logic                        boost_active,
    output logic                        sys_clk,

    // L2 & L3 cache telemetry
    output logic [31:0]                 l2_hit_cnt,
    output logic [31:0]                 l2_miss_cnt,
    output logic [31:0]                 l3_hit_cnt,
    output logic [31:0]                 l3_miss_cnt,
    output logic [31:0]                 l3_wb_cnt
);
    logic boost_en;
    birthday_clk_ctrl u_clk_ctrl (
        .clk_base(clk_base),
        .clk_boost(clk_boost),
        .rst_n(rst_n),
        .boost_en(boost_en),
        .boost_active(boost_active),
        .clk_out(sys_clk)
    );

    // CPU cluster <-> L2 / GPU MMIO
    logic        cpu_req_valid, cpu_req_ready, cpu_req_write, cpu_resp_valid, cpu_resp_err;
    logic [31:0] cpu_req_addr, cpu_req_wdata, cpu_resp_rdata;
    logic [3:0]  cpu_req_wstrb;

    // GPU MMIO decode (0x0300_xxxx)
    logic        is_gpu_mmio;
    logic        cpu_l2_req_valid, cpu_l2_req_ready, cpu_l2_resp_valid, cpu_l2_resp_err;
    logic [31:0] cpu_l2_resp_rdata;
    logic        gpu_mmio_resp_valid;
    logic [31:0] gpu_mmio_rdata, gpu_mmio_rdata_q;
    logic        gpu_irq_done;

    // L2 <-> APU xbar
    logic        l2_mem_req_valid, l2_mem_req_ready, l2_mem_req_write, l2_mem_resp_valid, l2_mem_resp_err;
    logic [31:0] l2_mem_req_addr, l2_mem_req_wdata, l2_mem_resp_rdata;
    logic [3:0]  l2_mem_req_wstrb;
    logic [31:0] l2_wb_cnt_unused;

    // GPU <-> APU xbar
    logic        gpu_req_valid, gpu_req_ready, gpu_req_write, gpu_resp_valid, gpu_resp_err;
    logic [31:0] gpu_req_addr, gpu_req_wdata, gpu_resp_rdata;
    logic [3:0]  gpu_req_wstrb;

    // APU xbar <-> L3 / Shared APU LLC
    logic        l3_req_valid, l3_req_ready, l3_req_write, l3_resp_valid, l3_resp_err;
    logic [31:0] l3_req_addr, l3_req_wdata, l3_resp_rdata;
    logic [3:0]  l3_req_wstrb;
    logic        apu_snoop_valid;
    logic [31:0] apu_snoop_addr;
    logic [0:0]  apu_snoop_master;

    assign is_gpu_mmio      = (cpu_req_addr[31:16] == 16'h0300);
    assign cpu_l2_req_valid = cpu_req_valid && !is_gpu_mmio;
    assign cpu_req_ready    = is_gpu_mmio ? 1'b1 : cpu_l2_req_ready;
    assign cpu_resp_valid   = gpu_mmio_resp_valid || cpu_l2_resp_valid;
    assign cpu_resp_err     = gpu_mmio_resp_valid ? 1'b0 : cpu_l2_resp_err;
    assign cpu_resp_rdata   = gpu_mmio_resp_valid ? gpu_mmio_rdata_q : cpu_l2_resp_rdata;

    always_ff @(posedge sys_clk or negedge rst_n) begin
        if (!rst_n) begin
            gpu_mmio_resp_valid <= 1'b0;
            gpu_mmio_rdata_q    <= 32'd0;
        end else begin
            gpu_mmio_resp_valid <= 1'b0;
            if (cpu_req_valid && is_gpu_mmio && cpu_req_ready) begin
                gpu_mmio_resp_valid <= 1'b1;
                gpu_mmio_rdata_q    <= gpu_mmio_rdata;
            end
        end
    end

    birthday_multicore #(
        .NUM_CORES(NUM_CORES)
    ) u_cpu_cluster (
        .clk(sys_clk),
        .rst_n(rst_n),
        .mem_req_valid(cpu_req_valid),
        .mem_req_ready(cpu_req_ready),
        .mem_req_write(cpu_req_write),
        .mem_req_addr(cpu_req_addr),
        .mem_req_wdata(cpu_req_wdata),
        .mem_req_wstrb(cpu_req_wstrb),
        .mem_resp_valid(cpu_resp_valid),
        .mem_resp_err(cpu_resp_err),
        .mem_resp_rdata(cpu_resp_rdata),
        .irq_timer({NUM_CORES{1'b0}}),
        .irq_soft({NUM_CORES{1'b0}}),
        .irq_ext({{(NUM_CORES-1){1'b0}}, gpu_irq_done}),
        .pc_debug(pc_debug),
        .trap(trap),
        .uart_tx_valid(uart_tx_valid),
        .uart_tx_data(uart_tx_data),
        .boost_en(boost_en),
        .boost_active(boost_active)
    );

    // L2 cache (shared across the 4 CPU cores; write-through to L3 so GPU always sees fresh writes)
    shared_cache #(
        .SETS(L2_SETS),
        .WRITE_BACK(0)
    ) u_l2_cache (
        .clk(sys_clk),
        .rst_n(rst_n),
        .req_valid(cpu_l2_req_valid),
        .req_ready(cpu_l2_req_ready),
        .req_write(cpu_req_write),
        .req_addr(cpu_req_addr),
        .req_wdata(cpu_req_wdata),
        .req_wstrb(cpu_req_wstrb),
        .resp_valid(cpu_l2_resp_valid),
        .resp_err(cpu_l2_resp_err),
        .resp_rdata(cpu_l2_resp_rdata),
        // Invalidate L2 on GPU writes (master 1 on u_apu_xbar)
        .snoop_inv_valid(apu_snoop_valid && (apu_snoop_master == 1'b1)),
        .snoop_inv_addr(apu_snoop_addr),
        .mem_req_valid(l2_mem_req_valid),
        .mem_req_ready(l2_mem_req_ready),
        .mem_req_write(l2_mem_req_write),
        .mem_req_addr(l2_mem_req_addr),
        .mem_req_wdata(l2_mem_req_wdata),
        .mem_req_wstrb(l2_mem_req_wstrb),
        .mem_resp_valid(l2_mem_resp_valid),
        .mem_resp_err(l2_mem_resp_err),
        .mem_resp_rdata(l2_mem_resp_rdata),
        .hit_cnt(l2_hit_cnt),
        .miss_cnt(l2_miss_cnt),
        .wb_cnt(l2_wb_cnt_unused)
    );

    birthday_gpu #(
        .NUM_LANES(NUM_LANES)
    ) u_gpu (
        .clk(sys_clk),
        .rst_n(rst_n),
        .cmd_valid(cpu_req_valid && is_gpu_mmio && cpu_req_ready),
        .cmd_write(cpu_req_write),
        .cmd_offset(cpu_req_addr[7:0]),
        .cmd_wdata(cpu_req_wdata),
        .cmd_rdata(gpu_mmio_rdata),
        .mem_req_valid(gpu_req_valid),
        .mem_req_ready(gpu_req_ready),
        .mem_req_write(gpu_req_write),
        .mem_req_addr(gpu_req_addr),
        .mem_req_wdata(gpu_req_wdata),
        .mem_req_wstrb(gpu_req_wstrb),
        .mem_resp_valid(gpu_resp_valid),
        .mem_resp_err(gpu_resp_err),
        .mem_resp_rdata(gpu_resp_rdata),
        .busy(gpu_busy),
        .done(gpu_done),
        .irq_done(gpu_irq_done)
    );

    // Top-level APU crossbar: master 0 = CPU cluster (L2), master 1 = GPU
    birthday_xbar #(
        .NUM_MASTERS(2)
    ) u_apu_xbar (
        .clk(sys_clk),
        .rst_n(rst_n),
        .m_req_valid({gpu_req_valid, l2_mem_req_valid}),
        .m_req_ready({gpu_req_ready, l2_mem_req_ready}),
        .m_req_write({gpu_req_write, l2_mem_req_write}),
        .m_req_addr({gpu_req_addr, l2_mem_req_addr}),
        .m_req_wdata({gpu_req_wdata, l2_mem_req_wdata}),
        .m_req_wstrb({gpu_req_wstrb, l2_mem_req_wstrb}),
        .m_req_is_lr(2'b00),
        .m_req_is_sc(2'b00),
        .m_req_lock(2'b00),
        .m_resp_valid({gpu_resp_valid, l2_mem_resp_valid}),
        .m_resp_err({gpu_resp_err, l2_mem_resp_err}),
        .m_resp_rdata({gpu_resp_rdata, l2_mem_resp_rdata}),
        .s_req_valid(l3_req_valid),
        .s_req_ready(l3_req_ready),
        .s_req_write(l3_req_write),
        .s_req_addr(l3_req_addr),
        .s_req_wdata(l3_req_wdata),
        .s_req_wstrb(l3_req_wstrb),
        .s_resp_valid(l3_resp_valid),
        .s_resp_err(l3_resp_err),
        .s_resp_rdata(l3_resp_rdata),
        .snoop_valid(apu_snoop_valid),
        .snoop_addr(apu_snoop_addr),
        .snoop_master(apu_snoop_master)
    );

    // L3 / Shared APU Last-Level Cache (shared by CPU cluster + GPU, write-back)
    shared_cache #(
        .SETS(L3_SETS),
        .WRITE_BACK(1)
    ) u_l3_cache (
        .clk(sys_clk),
        .rst_n(rst_n),
        .req_valid(l3_req_valid),
        .req_ready(l3_req_ready),
        .req_write(l3_req_write),
        .req_addr(l3_req_addr),
        .req_wdata(l3_req_wdata),
        .req_wstrb(l3_req_wstrb),
        .resp_valid(l3_resp_valid),
        .resp_err(l3_resp_err),
        .resp_rdata(l3_resp_rdata),
        .snoop_inv_valid(1'b0),
        .snoop_inv_addr(32'd0),
        .mem_req_valid(mem_req_valid),
        .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write),
        .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata),
        .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid),
        .mem_resp_err(mem_resp_err),
        .mem_resp_rdata(mem_resp_rdata),
        .hit_cnt(l3_hit_cnt),
        .miss_cnt(l3_miss_cnt),
        .wb_cnt(l3_wb_cnt)
    );
endmodule
