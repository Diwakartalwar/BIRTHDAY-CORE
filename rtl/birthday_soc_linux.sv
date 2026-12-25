`timescale 1ns/1ps
// BIRTHDAY-SOC-LINUX: OS / Linux-ready single-core RV32IMASU SoC wrapper.
// Integrates:
//   - birthday_core (ENABLE_SUPERVISOR=1: M/S/U modes, satp, medeleg, mideleg, SRET, SFENCE.VMA)
//   - Dual sv32_mmu instances (I-side + D-side) with hardware PTW arbiter
//   - CLINT (MSIP software IRQ @ 0x0200_0000, mtimecmp @ 0x0200_4000, mtime @ 0x0200_BFF8)
//   - birthday_plic (PLIC @ 0x0C00_0000, UART wired to source 1)
//   - birthday_uart16550 (ns16550a @ 0x1000_0000)
//   - Unified external memory port (32-bit word handshake)
module birthday_soc_linux #(
    parameter logic [31:0] HART_ID = 32'd0
) (
    input  logic        clk,
    input  logic        rst_n,

    output logic        mem_req_valid,
    input  logic        mem_req_ready,
    output logic        mem_req_write,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    output logic [3:0]  mem_req_wstrb,
    input  logic        mem_resp_valid,
    input  logic        mem_resp_err,
    input  logic [31:0] mem_resp_rdata,

    // 16550 UART console stream
    output logic        uart_tx_valid,
    output logic [7:0]  uart_tx_data,
    input  logic        uart_rx_valid,
    input  logic [7:0]  uart_rx_data,

    // Extra PLIC external interrupt lines (sources 2..7)
    input  logic [5:0]  ext_irqs,

    output logic [31:0] pc_debug,
    output logic        trap
);
    // Core interfaces
    logic        i_req_valid, i_req_ready, i_resp_valid, i_resp_err;
    logic [31:0] i_req_addr, i_resp_rdata;
    logic        d_req_valid, d_req_ready, d_req_write, d_resp_valid, d_resp_err;
    logic        d_req_bypass, d_req_is_lr, d_req_is_sc, d_req_lock;
    logic        d_req_valid2, d_req_write2;
    logic [31:0] d_req_addr, d_req_wdata, d_resp_rdata, d_req_addr2, d_req_wdata2;
    logic [3:0]  d_req_wstrb, d_req_wstrb2;
    logic        icache_inv, sfence_vma;
    logic [31:0] csr_satp;
    logic [1:0]  csr_priv_mode;
    logic        csr_sum, csr_mxr;
    logic        i_page_fault, d_page_fault;

    // Interrupts
    logic [63:0] mtime_q, mtimecmp_q;
    logic        msip_q, timer_irq, uart_irq;
    logic [0:0]  plic_irq;

    // MMU signals
    logic        immu_resp_valid, immu_resp_fault;
    logic [33:0] immu_resp_paddr;
    logic        immu_ptw_valid, immu_ptw_ready, immu_ptw_resp_valid;
    logic [33:0] immu_ptw_paddr;

    logic        dmmu_resp_valid, dmmu_resp_fault;
    logic [33:0] dmmu_resp_paddr;
    logic        dmmu_ptw_valid, dmmu_ptw_ready, dmmu_ptw_resp_valid;
    logic [33:0] dmmu_ptw_paddr;

    // Single-outstanding memory/MMIO arbiter
    typedef enum logic [2:0] {
        B_IDLE,
        B_IMMU_WAIT,
        B_DMMU_WAIT,
        B_IMMU_PTW,
        B_DMMU_PTW,
        B_IF_WAIT,
        B_DF_WAIT
    } bus_t;
    bus_t bstate;

    logic [31:0] req_addr_q, req_wdata_q, paddr_q;
    logic [3:0]  req_wstrb_q;
    logic        req_write_q;

    // MMIO decode on physical address
    logic        is_clint, is_plic, is_uart, is_mmio;
    logic        mmio_resp_valid_q;
    logic [31:0] mmio_resp_rdata_q;
    logic        plic_req_valid, plic_resp_valid;
    logic [31:0] plic_resp_rdata;
    logic        uart_req_valid, uart_resp_valid;
    logic [7:0]  uart_resp_rdata;
    logic        resp_busy, clint_req_pulse_q, pf_i_resp_q, pf_d_resp_q;

    assign is_clint  = (paddr_q[31:16] == 16'h0200);
    assign is_plic   = (paddr_q[31:24] == 8'h0C);
    assign is_uart   = (paddr_q[31:16] == 16'h1000);
    assign is_mmio   = is_clint || is_plic || is_uart;
    assign timer_irq = (mtime_q >= mtimecmp_q);

    birthday_core #(
        .HART_ID(HART_ID),
        .ENABLE_SUPERVISOR(1),
        .ENABLE_RVC_MISA(0)
    ) u_core (
        .clk(clk), .rst_n(rst_n),
        .i_req_valid(i_req_valid), .i_req_ready(i_req_ready), .i_req_addr(i_req_addr),
        .i_resp_valid(i_resp_valid), .i_resp_valid2(1'b0),
        .i_resp_err(i_resp_err), .i_resp_rdata(i_resp_rdata), .i_resp_rdata2(32'd0),
        .d_req_valid(d_req_valid), .d_req_ready(d_req_ready), .d_req_write(d_req_write),
        .d_req_addr(d_req_addr), .d_req_wdata(d_req_wdata), .d_req_wstrb(d_req_wstrb),
        .d_req_bypass(d_req_bypass), .d_req_is_lr(d_req_is_lr),
        .d_req_is_sc(d_req_is_sc), .d_req_lock(d_req_lock),
        .d_req_valid2(d_req_valid2), .d_req_write2(d_req_write2),
        .d_req_addr2(d_req_addr2), .d_req_wdata2(d_req_wdata2), .d_req_wstrb2(d_req_wstrb2),
        .d_resp_valid(d_resp_valid), .d_resp_valid2(1'b0),
        .d_resp_err(d_resp_err), .d_resp_rdata(d_resp_rdata), .d_resp_rdata2(32'd0),
        .icache_inv(icache_inv),
        .sfence_vma(sfence_vma),
        .csr_satp(csr_satp),
        .csr_priv_mode(csr_priv_mode),
        .csr_mstatus_sum(csr_sum),
        .csr_mstatus_mxr(csr_mxr),
        .i_page_fault(i_page_fault),
        .d_page_fault(d_page_fault),
        .irq_timer(timer_irq),
        .irq_soft(msip_q),
        .irq_ext(plic_irq[0]),
        .dbg_halt_req(1'b0), .dbg_resume_req(1'b0), .dbg_halted(),
        .dbg_reg_req(1'b0), .dbg_reg_write(1'b0), .dbg_reg_addr(16'd0),
        .dbg_reg_wdata(32'd0), .dbg_reg_rdata(), .dbg_reg_ready(),
        .pc_debug(pc_debug),
        .trap(trap)
    );

    sv32_mmu u_immu (
        .clk(clk), .rst_n(rst_n),
        .satp(csr_satp), .priv_mode(csr_priv_mode),
        .mstatus_sum(csr_sum), .mstatus_mxr(csr_mxr),
        .sfence_vma(sfence_vma),
        .req_valid((bstate == B_IDLE) && !resp_busy && i_req_valid && !d_req_valid),
        .req_vaddr(i_req_addr), .req_type(2'b00),
        .resp_valid(immu_resp_valid), .resp_paddr(immu_resp_paddr), .resp_fault(immu_resp_fault),
        .ptw_req_valid(immu_ptw_valid), .ptw_req_ready(immu_ptw_ready),
        .ptw_req_paddr(immu_ptw_paddr), .ptw_resp_valid(immu_ptw_resp_valid),
        .ptw_resp_err(mem_resp_err), .ptw_resp_rdata(mem_resp_rdata)
    );

    sv32_mmu u_dmmu (
        .clk(clk), .rst_n(rst_n),
        .satp(csr_satp), .priv_mode(csr_priv_mode),
        .mstatus_sum(csr_sum), .mstatus_mxr(csr_mxr),
        .sfence_vma(sfence_vma),
        .req_valid((bstate == B_IDLE) && !resp_busy && d_req_valid),
        .req_vaddr(d_req_addr), .req_type(d_req_write ? 2'b10 : 2'b01),
        .resp_valid(dmmu_resp_valid), .resp_paddr(dmmu_resp_paddr), .resp_fault(dmmu_resp_fault),
        .ptw_req_valid(dmmu_ptw_valid), .ptw_req_ready(dmmu_ptw_ready),
        .ptw_req_paddr(dmmu_ptw_paddr), .ptw_resp_valid(dmmu_ptw_resp_valid),
        .ptw_resp_err(mem_resp_err), .ptw_resp_rdata(mem_resp_rdata)
    );

    birthday_plic #(.NUM_SOURCES(8), .NUM_HARTS(1)) u_plic (
        .clk(clk), .rst_n(rst_n),
        .src_irq({ext_irqs, uart_irq, 1'b0}),
        .irq_out(plic_irq),
        .req_valid(plic_req_valid),
        .req_write(req_write_q),
        .req_offset(paddr_q[23:0]),
        .req_wdata(req_wdata_q),
        .resp_valid(plic_resp_valid),
        .resp_rdata(plic_resp_rdata)
    );

    birthday_uart16550 u_uart (
        .clk(clk), .rst_n(rst_n),
        .req_valid(uart_req_valid),
        .req_write(req_write_q),
        .reg_addr(paddr_q[4:2]),
        .req_wdata(req_wdata_q[7:0]),
        .resp_valid(uart_resp_valid),
        .resp_rdata(uart_resp_rdata),
        .tx_valid(uart_tx_valid),
        .tx_data(uart_tx_data),
        .rx_valid(uart_rx_valid),
        .rx_data(uart_rx_data),
        .irq_out(uart_irq)
    );

    // Core handshakes (serialized with MMIO/page-fault response completion)
    assign resp_busy   = clint_req_pulse_q || plic_req_valid || uart_req_valid ||
                         mmio_resp_valid_q || plic_resp_valid || uart_resp_valid ||
                         pf_i_resp_q || pf_d_resp_q;
    assign d_req_ready = (bstate == B_IDLE) && !resp_busy;
    assign i_req_ready = (bstate == B_IDLE) && !resp_busy && !d_req_valid;

    assign immu_ptw_ready      = (bstate == B_IMMU_WAIT) && mem_req_ready;
    assign dmmu_ptw_ready      = (bstate == B_DMMU_WAIT) && mem_req_ready;
    assign immu_ptw_resp_valid = (bstate == B_IMMU_PTW) && mem_resp_valid;
    assign dmmu_ptw_resp_valid = (bstate == B_DMMU_PTW) && mem_resp_valid;

    // External memory port mux
    logic        dmmu_is_mmio, mem_fire_d_now, mem_fire_i_now;
    assign dmmu_is_mmio   = (dmmu_resp_paddr[31:16] == 16'h0200) || (dmmu_resp_paddr[31:24] == 8'h0C) ||
                            (dmmu_resp_paddr[31:16] == 16'h1000);
    assign mem_fire_d_now = (bstate == B_IDLE) && !resp_busy && d_req_valid && dmmu_resp_valid && !dmmu_resp_fault && !dmmu_is_mmio;
    assign mem_fire_i_now = (bstate == B_IDLE) && !resp_busy && !d_req_valid && i_req_valid && immu_resp_valid && !immu_resp_fault;

    always_comb begin
        mem_req_valid = 1'b0;
        mem_req_write = 1'b0;
        mem_req_addr  = 32'd0;
        mem_req_wdata = 32'd0;
        mem_req_wstrb = 4'b0000;
        if (bstate == B_IMMU_WAIT && immu_ptw_valid) begin
            mem_req_valid = 1'b1;
            mem_req_addr  = immu_ptw_paddr[31:0];
        end else if (bstate == B_DMMU_WAIT && dmmu_ptw_valid) begin
            mem_req_valid = 1'b1;
            mem_req_addr  = dmmu_ptw_paddr[31:0];
        end else if (bstate == B_IMMU_WAIT && immu_resp_valid && !immu_resp_fault) begin
            mem_req_valid = 1'b1;
            mem_req_addr  = immu_resp_paddr[31:0];
        end else if (bstate == B_DMMU_WAIT && dmmu_resp_valid && !dmmu_resp_fault && !dmmu_is_mmio) begin
            mem_req_valid = 1'b1;
            mem_req_write = req_write_q;
            mem_req_addr  = dmmu_resp_paddr[31:0];
            mem_req_wdata = req_wdata_q;
            mem_req_wstrb = req_wstrb_q;
        end else if (mem_fire_d_now) begin
            mem_req_valid = 1'b1;
            mem_req_write = d_req_write;
            mem_req_addr  = dmmu_resp_paddr[31:0];
            mem_req_wdata = d_req_wdata;
            mem_req_wstrb = d_req_wstrb;
        end else if (mem_fire_i_now) begin
            mem_req_valid = 1'b1;
            mem_req_addr  = immu_resp_paddr[31:0];
        end
    end

    // Response signals
    assign i_resp_valid = pf_i_resp_q || ((bstate == B_IF_WAIT) && mem_resp_valid);
    assign i_resp_err   = pf_i_resp_q || ((bstate == B_IF_WAIT) && mem_resp_err);
    assign i_resp_rdata = ((bstate == B_IF_WAIT) && mem_resp_valid) ? mem_resp_rdata : 32'd0;
    assign i_page_fault = pf_i_resp_q;

    assign d_resp_valid = pf_d_resp_q || mmio_resp_valid_q || plic_resp_valid || uart_resp_valid ||
                          ((bstate == B_DF_WAIT) && mem_resp_valid);
    assign d_resp_err   = pf_d_resp_q || ((bstate == B_DF_WAIT) && mem_resp_err);
    assign d_resp_rdata = plic_resp_valid   ? plic_resp_rdata :
                          (uart_resp_valid  ? {24'd0, uart_resp_rdata} :
                          (mmio_resp_valid_q ? mmio_resp_rdata_q :
                          (((bstate == B_DF_WAIT) && mem_resp_valid) ? mem_resp_rdata : 32'd0)));
    assign d_page_fault = pf_d_resp_q;

    // Trigger peripheral accesses for one cycle after D-address resolves to MMIO
    integer k;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bstate            <= B_IDLE;
            mtime_q           <= 64'd0;
            mtimecmp_q        <= 64'hFFFF_FFFF_FFFF_FFFF;
            msip_q            <= 1'b0;
            req_addr_q        <= 32'd0;
            req_wdata_q       <= 32'd0;
            req_wstrb_q       <= 4'd0;
            req_write_q       <= 1'b0;
            paddr_q           <= 32'd0;
            pf_i_resp_q       <= 1'b0;
            pf_d_resp_q       <= 1'b0;
            mmio_resp_valid_q <= 1'b0;
            mmio_resp_rdata_q <= 32'd0;
            plic_req_valid    <= 1'b0;
            uart_req_valid    <= 1'b0;
            clint_req_pulse_q <= 1'b0;
        end else begin
            mtime_q           <= mtime_q + 64'd1;
            pf_i_resp_q       <= 1'b0;
            pf_d_resp_q       <= 1'b0;
            mmio_resp_valid_q <= 1'b0;
            plic_req_valid    <= 1'b0;
            uart_req_valid    <= 1'b0;
            clint_req_pulse_q <= 1'b0;

            if (clint_req_pulse_q) begin
                mmio_resp_valid_q <= 1'b1;
                mmio_resp_rdata_q <= 32'd0;
                if (req_write_q) begin
                    case ({paddr_q[31:2], 2'b00})
                        32'h0200_0000: if (req_wstrb_q[0]) msip_q <= req_wdata_q[0];
                        32'h0200_4000: for (k = 0; k < 4; k = k + 1) if (req_wstrb_q[k]) mtimecmp_q[k*8 +: 8]    <= req_wdata_q[k*8 +: 8];
                        32'h0200_4004: for (k = 0; k < 4; k = k + 1) if (req_wstrb_q[k]) mtimecmp_q[32+k*8 +: 8] <= req_wdata_q[k*8 +: 8];
                        32'h0200_BFF8: for (k = 0; k < 4; k = k + 1) if (req_wstrb_q[k]) mtime_q[k*8 +: 8]       <= req_wdata_q[k*8 +: 8];
                        32'h0200_BFFC: for (k = 0; k < 4; k = k + 1) if (req_wstrb_q[k]) mtime_q[32+k*8 +: 8]    <= req_wdata_q[k*8 +: 8];
                        default: ;
                    endcase
                end else begin
                    case ({paddr_q[31:2], 2'b00})
                        32'h0200_0000: mmio_resp_rdata_q <= {31'd0, msip_q};
                        32'h0200_4000: mmio_resp_rdata_q <= mtimecmp_q[31:0];
                        32'h0200_4004: mmio_resp_rdata_q <= mtimecmp_q[63:32];
                        32'h0200_BFF8: mmio_resp_rdata_q <= mtime_q[31:0];
                        32'h0200_BFFC: mmio_resp_rdata_q <= mtime_q[63:32];
                        default:       mmio_resp_rdata_q <= 32'd0;
                    endcase
                end
            end

            case (bstate)
                B_IDLE: begin
                    if (!resp_busy && d_req_valid) begin
                        req_addr_q  <= d_req_addr;
                        req_wdata_q <= d_req_wdata;
                        req_wstrb_q <= d_req_wstrb;
                        req_write_q <= d_req_write;
                        if (dmmu_resp_valid) begin
                            paddr_q <= dmmu_resp_paddr[31:0];
                            if (dmmu_resp_fault) begin
                                pf_d_resp_q <= 1'b1;
                            end else if (dmmu_resp_paddr[31:16] == 16'h0200) begin
                                clint_req_pulse_q <= 1'b1;
                            end else if (dmmu_resp_paddr[31:24] == 8'h0C) begin
                                plic_req_valid <= 1'b1;
                            end else if (dmmu_resp_paddr[31:16] == 16'h1000) begin
                                uart_req_valid <= 1'b1;
                            end else begin
                                bstate <= B_DF_WAIT;
                            end
                        end else begin
                            bstate <= B_DMMU_WAIT;
                        end
                    end else if (!resp_busy && i_req_valid) begin
                        req_addr_q  <= i_req_addr;
                        req_write_q <= 1'b0;
                        if (immu_resp_valid) begin
                            paddr_q <= immu_resp_paddr[31:0];
                            if (immu_resp_fault)
                                pf_i_resp_q <= 1'b1;
                            else
                                bstate <= B_IF_WAIT;
                        end else begin
                            bstate <= B_IMMU_WAIT;
                        end
                    end
                end
                B_DMMU_WAIT: begin
                    if (dmmu_ptw_valid && mem_req_ready) begin
                        bstate <= B_DMMU_PTW;
                    end else if (dmmu_resp_valid) begin
                        paddr_q <= dmmu_resp_paddr[31:0];
                        if (dmmu_resp_fault) begin
                            pf_d_resp_q <= 1'b1;
                            bstate      <= B_IDLE;
                        end else if (dmmu_resp_paddr[31:16] == 16'h0200) begin
                            clint_req_pulse_q <= 1'b1;
                            bstate            <= B_IDLE;
                        end else if (dmmu_resp_paddr[31:24] == 8'h0C) begin
                            plic_req_valid <= 1'b1;
                            bstate         <= B_IDLE;
                        end else if (dmmu_resp_paddr[31:16] == 16'h1000) begin
                            uart_req_valid <= 1'b1;
                            bstate         <= B_IDLE;
                        end else if (mem_req_ready) begin
                            bstate <= B_DF_WAIT;
                        end
                    end
                end
                B_DMMU_PTW: begin
                    if (mem_resp_valid)
                        bstate <= B_DMMU_WAIT;
                end
                B_IMMU_WAIT: begin
                    if (immu_ptw_valid && mem_req_ready) begin
                        bstate <= B_IMMU_PTW;
                    end else if (immu_resp_valid) begin
                        paddr_q <= immu_resp_paddr[31:0];
                        if (immu_resp_fault) begin
                            pf_i_resp_q <= 1'b1;
                            bstate      <= B_IDLE;
                        end else if (mem_req_ready) begin
                            bstate <= B_IF_WAIT;
                        end
                    end
                end
                B_IMMU_PTW: begin
                    if (mem_resp_valid)
                        bstate <= B_IMMU_WAIT;
                end
                B_IF_WAIT: begin
                    if (mem_resp_valid)
                        bstate <= B_IDLE;
                end
                B_DF_WAIT: begin
                    if (mem_resp_valid)
                        bstate <= B_IDLE;
                end
                default: bstate <= B_IDLE;
            endcase
        end
    end
endmodule
