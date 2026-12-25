`timescale 1ns/1ps
module birthday_soc #(
    parameter logic [31:0] HART_ID = 32'd0,
    parameter integer      ENABLE_SNOOP = 0
) (
    input logic clk,
    input logic rst_n,

    output logic        imem_req_valid,
    input  logic        imem_req_ready,
    output logic [31:0] imem_req_addr,
    input  logic        imem_resp_valid,
    input  logic        imem_resp_err,
    input  logic [31:0] imem_resp_rdata,

    output logic        dmem_req_valid,
    input  logic        dmem_req_ready,
    output logic        dmem_req_write,
    output logic [31:0] dmem_req_addr,
    output logic [31:0] dmem_req_wdata,
    output logic [3:0]  dmem_req_wstrb,
    output logic        dmem_req_is_lr,
    output logic        dmem_req_is_sc,
    output logic        dmem_req_lock,
    input  logic        dmem_resp_valid,
    input  logic        dmem_resp_err,
    input  logic [31:0] dmem_resp_rdata,

    input  logic        snoop_inv_valid,
    input  logic [31:0] snoop_inv_addr,

    output logic        uart_tx_valid,
    output logic [7:0]  uart_tx_data,
    output logic        boost_en,
    input  logic        boost_active,

    input  logic        irq_timer,
    input  logic        irq_soft,
    input  logic        irq_ext,

    output logic [31:0] pc_debug,
    output logic        trap
);
    logic ic_req_valid, ic_req_ready, ic_resp_valid, ic_resp_valid2, ic_resp_err, icache_inv;
    logic [31:0] ic_req_addr, ic_resp_rdata, ic_resp_rdata2;
    logic dc_req_valid, dc_req_ready, dc_req_write, dc_resp_valid, dc_resp_err;
    logic dc_req_valid2, dc_req_write2, dc_resp_valid2;
    logic [31:0] dc_req_addr2, dc_req_wdata2, dc_resp_rdata2;
    logic [3:0]  dc_req_wstrb2;
    logic dc_req_bypass, dc_req_is_lr, dc_req_is_sc, dc_req_lock;
    logic [31:0] dc_req_addr, dc_req_wdata, dc_resp_rdata;
    logic [3:0] dc_req_wstrb;
    logic dcache_snoop_valid;
    logic boost_active_s;

    logic dcache_req_valid, dcache_req_ready, dcache_resp_valid, dcache_resp_err;
    logic [31:0] dcache_resp_rdata;

    logic is_dev_addr;
    logic is_tcm_addr;
    logic is_gpu_mmio;
    logic is_npu_mmio;
    logic tcm_resp_valid;
    logic [31:0] tcm_resp_rdata;
    logic dev_resp_valid;
    logic [31:0] dev_resp_rdata;
    logic [63:0] mtime, mtimecmp;
    logic timer_irq;
    integer k;

    logic ic_mem_req_valid, ic_mem_req_ready, ic_mem_resp_valid, ic_mem_resp_err;
    logic ic_mem_req_write_unused, ic_mem_req_is_lr_unused, ic_mem_req_is_sc_unused, ic_mem_req_lock_unused;
    logic [31:0] ic_mem_req_wdata_unused;
    logic [3:0]  ic_mem_req_wstrb_unused;
    logic [31:0] ic_mem_req_addr, ic_mem_resp_rdata;
    logic dc_mem_req_valid, dc_mem_req_ready, dc_mem_req_write, dc_mem_resp_valid, dc_mem_resp_err;
    logic dc_mem_req_is_lr, dc_mem_req_is_sc, dc_mem_req_lock;
    logic [31:0] dc_mem_req_addr, dc_mem_req_wdata, dc_mem_resp_rdata;
    logic [3:0] dc_mem_req_wstrb;

    assign is_dev_addr        = (dc_req_addr[31:16] == 16'h0200);
    assign is_gpu_mmio        = (dc_req_addr[31:16] == 16'h0300);
    assign is_tcm_addr        = (dc_req_addr[31:10] == 22'h000400); // 0x0010_0000 .. 0x0010_03FF (1 KiB per-core TCM)
    assign is_npu_mmio        = (dc_req_addr[31:16] == 16'h0400);
    assign timer_irq          = (mtime >= mtimecmp);
    assign dcache_snoop_valid = (ENABLE_SNOOP != 0) ? snoop_inv_valid : 1'b0;
    assign boost_active_s     = (ENABLE_SNOOP != 0) ? boost_active : 1'b0;

    assign dcache_req_valid = dc_req_valid && !is_dev_addr && !is_tcm_addr;
    assign dc_req_ready = (is_dev_addr || is_tcm_addr) ? 1'b1 : dcache_req_ready;
    assign dc_resp_valid = dcache_resp_valid || dev_resp_valid || tcm_resp_valid;
    assign dc_resp_err = (dev_resp_valid || tcm_resp_valid) ? 1'b0 : dcache_resp_err;
    assign dc_resp_rdata = tcm_resp_valid ? tcm_resp_rdata : (dev_resp_valid ? dev_resp_rdata : dcache_resp_rdata);

    // Private 1 KiB per-core Tightly Coupled Memory (0x0010_0000 .. 0x0010_03FF)
    birthday_tcm #(.WORDS(256)) u_core_tcm (
        .clk(clk), .rst_n(rst_n),
        .a_valid(dc_req_valid && is_tcm_addr),
        .a_write(dc_req_write),
        .a_addr(dc_req_addr[9:0]),
        .a_wdata(dc_req_wdata),
        .a_wstrb(dc_req_wstrb),
        .a_resp_valid(tcm_resp_valid),
        .a_rdata(tcm_resp_rdata),
        .b_valid(1'b0), .b_write(1'b0), .b_addr(10'd0),
        .b_wdata(32'd0), .b_wstrb(4'd0), .b_rdata_comb()
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mtime          <= 64'd0;
            mtimecmp       <= 64'hFFFF_FFFF_FFFF_FFFF;
            dev_resp_valid <= 1'b0;
            dev_resp_rdata <= 32'd0;
            uart_tx_valid  <= 1'b0;
            uart_tx_data   <= 8'd0;
            boost_en       <= 1'b0;
        end else begin
            mtime          <= mtime + 64'd1;
            dev_resp_valid <= 1'b0;
            uart_tx_valid  <= 1'b0;

            if (dc_req_valid && is_dev_addr && dc_req_ready) begin
                dev_resp_valid <= 1'b1;
                if (dc_req_write) begin
                    case ({dc_req_addr[31:2], 2'b00})
                        32'h0200_4000: begin
                            for (k = 0; k < 4; k = k + 1)
                                if (dc_req_wstrb[k])
                                    mtimecmp[k*8 +: 8] <= dc_req_wdata[k*8 +: 8];
                        end
                        32'h0200_4004: begin
                            for (k = 0; k < 4; k = k + 1)
                                if (dc_req_wstrb[k])
                                    mtimecmp[32 + k*8 +: 8] <= dc_req_wdata[k*8 +: 8];
                        end
                        32'h0200_BFF8: begin
                            for (k = 0; k < 4; k = k + 1)
                                if (dc_req_wstrb[k])
                                    mtime[k*8 +: 8] <= dc_req_wdata[k*8 +: 8];
                        end
                        32'h0200_BFFC: begin
                            for (k = 0; k < 4; k = k + 1)
                                if (dc_req_wstrb[k])
                                    mtime[32 + k*8 +: 8] <= dc_req_wdata[k*8 +: 8];
                        end
                        32'h0200_C000: begin
                            if (dc_req_wstrb[0]) begin
                                uart_tx_valid <= 1'b1;
                                uart_tx_data  <= dc_req_wdata[7:0];
                            end
                        end
                        32'h0200_C004: begin
                            if (dc_req_wstrb[0])
                                boost_en <= dc_req_wdata[0];
                        end
                        default: ;
                    endcase
                end else begin
                    case ({dc_req_addr[31:2], 2'b00})
                        32'h0200_4000: dev_resp_rdata <= mtimecmp[31:0];
                        32'h0200_4004: dev_resp_rdata <= mtimecmp[63:32];
                        32'h0200_BFF8: dev_resp_rdata <= mtime[31:0];
                        32'h0200_BFFC: dev_resp_rdata <= mtime[63:32];
                        32'h0200_C000: dev_resp_rdata <= 32'd0; // UART TX always ready
                        32'h0200_C004: dev_resp_rdata <= {30'd0, boost_active_s, boost_en};
                        default:       dev_resp_rdata <= 32'd0;
                    endcase
                end
            end
        end
    end

    birthday_core #(.HART_ID(HART_ID), .ENABLE_SUPERVISOR(0), .ENABLE_RVC_MISA(0)) u_core (
        .clk(clk), .rst_n(rst_n),
        .i_req_valid(ic_req_valid), .i_req_ready(ic_req_ready), .i_req_addr(ic_req_addr),
        .i_resp_valid(ic_resp_valid), .i_resp_valid2(ic_resp_valid2),
        .i_resp_err(ic_resp_err), .i_resp_rdata(ic_resp_rdata), .i_resp_rdata2(ic_resp_rdata2),
        .d_req_valid(dc_req_valid), .d_req_ready(dc_req_ready), .d_req_write(dc_req_write),
        .d_req_addr(dc_req_addr), .d_req_wdata(dc_req_wdata), .d_req_wstrb(dc_req_wstrb),
        .d_req_bypass(dc_req_bypass), .d_req_is_lr(dc_req_is_lr),
        .d_req_is_sc(dc_req_is_sc), .d_req_lock(dc_req_lock),
        .d_req_valid2(dc_req_valid2), .d_req_write2(dc_req_write2),
        .d_req_addr2(dc_req_addr2), .d_req_wdata2(dc_req_wdata2), .d_req_wstrb2(dc_req_wstrb2),
        .d_resp_valid(dc_resp_valid), .d_resp_valid2(dc_resp_valid2),
        .d_resp_err(dc_resp_err), .d_resp_rdata(dc_resp_rdata), .d_resp_rdata2(dc_resp_rdata2),
        .icache_inv(icache_inv),
        .sfence_vma(), .csr_satp(), .csr_priv_mode(), .csr_mstatus_sum(), .csr_mstatus_mxr(),
        .i_page_fault(1'b0), .d_page_fault(1'b0),
        .irq_timer(irq_timer | timer_irq), .irq_soft(irq_soft), .irq_ext(irq_ext),
        .dbg_halt_req(1'b0), .dbg_resume_req(1'b0), .dbg_halted(),
        .dbg_reg_req(1'b0), .dbg_reg_write(1'b0), .dbg_reg_addr(16'd0),
        .dbg_reg_wdata(32'd0), .dbg_reg_rdata(), .dbg_reg_ready(),
        .pc_debug(pc_debug), .trap(trap)
    );

    direct_mapped_cache #(.LINES(1024), .READ_ONLY(1), .POSTED_STORE(0), .WB_DEPTH(2), .PREFETCH(1), .DUAL_RD(1), .DUAL_RW(0)) u_icache (
        .clk(clk), .rst_n(rst_n),
        .req_valid(ic_req_valid), .req_ready(ic_req_ready), .req_write(1'b0),
        .req_addr(ic_req_addr), .req_wdata(32'b0), .req_wstrb(4'b0),
        .req_bypass(1'b0), .req_is_lr(1'b0), .req_is_sc(1'b0), .req_lock(1'b0),
        .req_valid2(1'b0), .req_write2(1'b0), .req_addr2(32'b0), .req_wdata2(32'b0), .req_wstrb2(4'b0),
        .invalidate(icache_inv), .snoop_inv_valid(1'b0), .snoop_inv_addr(32'b0),
        .resp_valid(ic_resp_valid), .resp_err(ic_resp_err), .resp_rdata(ic_resp_rdata),
        .resp_valid2(ic_resp_valid2), .resp_rdata2(ic_resp_rdata2),
        .mem_req_valid(ic_mem_req_valid), .mem_req_ready(ic_mem_req_ready),
        .mem_req_write(ic_mem_req_write_unused), .mem_req_addr(ic_mem_req_addr),
        .mem_req_wdata(ic_mem_req_wdata_unused), .mem_req_wstrb(ic_mem_req_wstrb_unused),
        .mem_req_is_lr(ic_mem_req_is_lr_unused), .mem_req_is_sc(ic_mem_req_is_sc_unused),
        .mem_req_lock(ic_mem_req_lock_unused),
        .mem_resp_valid(ic_mem_resp_valid), .mem_resp_err(ic_mem_resp_err),
        .mem_resp_rdata(ic_mem_resp_rdata)
    );

    direct_mapped_cache #(.LINES(1024), .READ_ONLY(0), .POSTED_STORE(1), .WB_DEPTH(16), .PREFETCH(0), .DUAL_RD(0), .DUAL_RW(1)) u_dcache (
        .clk(clk), .rst_n(rst_n),
        .req_valid(dcache_req_valid), .req_ready(dcache_req_ready), .req_write(dc_req_write),
        .req_addr(dc_req_addr), .req_wdata(dc_req_wdata), .req_wstrb(dc_req_wstrb),
        .req_bypass(dc_req_bypass || is_gpu_mmio || is_npu_mmio), .req_is_lr(dc_req_is_lr),
        .req_is_sc(dc_req_is_sc), .req_lock(dc_req_lock),
        .req_valid2(dc_req_valid2 && !is_dev_addr && (dc_req_addr2[31:16] != 16'h0200) && (dc_req_addr2[31:16] != 16'h0300) && (dc_req_addr2[31:16] != 16'h0400)),
        .req_write2(dc_req_write2), .req_addr2(dc_req_addr2), .req_wdata2(dc_req_wdata2), .req_wstrb2(dc_req_wstrb2),
        .invalidate(1'b0), .snoop_inv_valid(dcache_snoop_valid), .snoop_inv_addr(snoop_inv_addr),
        .resp_valid(dcache_resp_valid), .resp_err(dcache_resp_err), .resp_rdata(dcache_resp_rdata),
        .resp_valid2(dc_resp_valid2), .resp_rdata2(dc_resp_rdata2),
        .mem_req_valid(dc_mem_req_valid), .mem_req_ready(dc_mem_req_ready),
        .mem_req_write(dc_mem_req_write), .mem_req_addr(dc_mem_req_addr),
        .mem_req_wdata(dc_mem_req_wdata), .mem_req_wstrb(dc_mem_req_wstrb),
        .mem_req_is_lr(dc_mem_req_is_lr), .mem_req_is_sc(dc_mem_req_is_sc),
        .mem_req_lock(dc_mem_req_lock),
        .mem_resp_valid(dc_mem_resp_valid), .mem_resp_err(dc_mem_resp_err),
        .mem_resp_rdata(dc_mem_resp_rdata)
    );

    assign imem_req_valid = ic_mem_req_valid;
    assign imem_req_addr = ic_mem_req_addr;
    assign ic_mem_req_ready = imem_req_ready;
    assign ic_mem_resp_valid = imem_resp_valid;
    assign ic_mem_resp_err = imem_resp_err;
    assign ic_mem_resp_rdata = imem_resp_rdata;

    assign dmem_req_valid = dc_mem_req_valid;
    assign dmem_req_write = dc_mem_req_write;
    assign dmem_req_addr = dc_mem_req_addr;
    assign dmem_req_wdata = dc_mem_req_wdata;
    assign dmem_req_wstrb = dc_mem_req_wstrb;
    assign dmem_req_is_lr = dc_mem_req_is_lr;
    assign dmem_req_is_sc = dc_mem_req_is_sc;
    assign dmem_req_lock  = dc_mem_req_lock;
    assign dc_mem_req_ready = dmem_req_ready;
    assign dc_mem_resp_valid = dmem_resp_valid;
    assign dc_mem_resp_err = dmem_resp_err;
    assign dc_mem_resp_rdata = dmem_resp_rdata;
endmodule
