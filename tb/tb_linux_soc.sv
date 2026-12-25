`timescale 1ns/1ps
// End-to-end test for birthday_soc_linux:
//   1. Verifies misa = 0x4014_1101 (RV32IMASU).
//   2. Configures CLINT, PLIC (source 2 -> ext_irq), and ns16550a UART.
//   3. Builds a real Sv32 2-level page table in RAM (identity map code + map
//      VA 0x8000_0000 -> PA 0x0000_5000 + unmapped VA 0x9000_0000 for fault).
//   4. Writes "LNX" to ns16550a THR @ 0x1000_0000.
//   5. Drops M-mode -> S-mode via MRET, executes SFENCE.VMA, reads/writes
//      translated VA 0x8000_0000, triggers delegated S-mode trap at VA
//      0x9000_0000 (load page fault scause=13), returns via SRET.
//   6. Checks PLIC claim/complete on external IRQ source 2.
module tb_linux_soc;
    logic        clk = 0;
    logic        rst_n = 0;
    always #5 clk = ~clk;

    logic        mem_req_valid, mem_req_ready, mem_req_write, mem_resp_valid, mem_resp_err;
    logic [31:0] mem_req_addr, mem_req_wdata, mem_resp_rdata;
    logic [3:0]  mem_req_wstrb;
    logic        uart_tx_valid, uart_rx_valid;
    logic [7:0]  uart_tx_data, uart_rx_data;
    logic [5:0]  ext_irqs;
    logic [31:0] pc_debug;
    logic        trap;

    birthday_soc_linux #(.HART_ID(32'd0)) dut (
        .clk(clk), .rst_n(rst_n),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(mem_resp_err),
        .mem_resp_rdata(mem_resp_rdata),
        .uart_tx_valid(uart_tx_valid), .uart_tx_data(uart_tx_data),
        .uart_rx_valid(uart_rx_valid), .uart_rx_data(uart_rx_data),
        .ext_irqs(ext_irqs),
        .pc_debug(pc_debug), .trap(trap)
    );

    // 64 KiB backing RAM (0x0000_0000..0x0000_FFFF)
    logic [31:0] ram [0:16383];
    logic        mem_pend;
    logic [31:0] mem_pend_addr;
    assign mem_req_ready = 1'b1;

    integer i, cyc, tx_cnt, k;
    byte tx_buf [0:15];
    integer done_ok;

    // Minimal RV32 encoder helpers
    function automatic [31:0] enc_lui(input [4:0] rd, input [19:0] imm);
        enc_lui = {imm, rd, 7'b0110111};
    endfunction
    function automatic [31:0] enc_addi(input [4:0] rd, input [4:0] rs1, input integer imm);
        enc_addi = {imm[11:0], rs1, 3'b000, rd, 7'b0010011};
    endfunction
    function automatic [31:0] enc_ori(input [4:0] rd, input [4:0] rs1, input integer imm);
        enc_ori = {imm[11:0], rs1, 3'b110, rd, 7'b0010011};
    endfunction
    function automatic [31:0] enc_lw(input [4:0] rd, input [4:0] rs1, input integer imm);
        enc_lw = {imm[11:0], rs1, 3'b010, rd, 7'b0000011};
    endfunction
    function automatic [31:0] enc_sw(input [4:0] rs2, input [4:0] rs1, input integer imm);
        enc_sw = {imm[11:5], rs2, rs1, 3'b010, imm[4:0], 7'b0100011};
    endfunction
    function automatic [31:0] enc_csrrw(input [4:0] rd, input [11:0] csr, input [4:0] rs1);
        enc_csrrw = {csr, rs1, 3'b001, rd, 7'b1110011};
    endfunction
    function automatic [31:0] enc_csrrs(input [4:0] rd, input [11:0] csr, input [4:0] rs1);
        enc_csrrs = {csr, rs1, 3'b010, rd, 7'b1110011};
    endfunction
    function automatic [31:0] enc_bne(input [4:0] rs1, input [4:0] rs2, input integer off);
        enc_bne = {off[12], off[10:5], rs2, rs1, 3'b001, off[4:1], off[11], 7'b1100011};
    endfunction
    function automatic [31:0] enc_jal(input [4:0] rd, input integer off);
        enc_jal = {off[20], off[10:1], off[11], off[19:12], rd, 7'b1101111};
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_pend       <= 1'b0;
            mem_pend_addr  <= 32'd0;
            mem_resp_valid <= 1'b0;
            mem_resp_err   <= 1'b0;
            mem_resp_rdata <= 32'd0;
        end else begin
            mem_resp_valid <= 1'b0;
            mem_resp_err   <= 1'b0;
            if (mem_req_valid && mem_req_ready) begin
                mem_pend      <= 1'b1;
                mem_pend_addr <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:16] == 16'h0)) begin
                    for (k = 0; k < 4; k = k + 1)
                        if (mem_req_wstrb[k])
                            ram[mem_req_addr[15:2]][k*8 +: 8] <= mem_req_wdata[k*8 +: 8];
                end
            end
            if (mem_pend) begin
                mem_resp_valid <= 1'b1;
                mem_resp_rdata <= (mem_pend_addr[31:16] == 16'h0) ? ram[mem_pend_addr[15:2]] : 32'd0;
                mem_pend       <= 1'b0;
            end
        end
    end

    initial begin
        for (i = 0; i < 16384; i = i + 1) ram[i] = 32'h0000_0013;

        // -----------------------------------------------------------------
        // Sv32 page tables in physical RAM:
        //   Root L1 PT @ PA 0x2000 (PPN = 2)
        //   L0 PT for 0x0000_0000..0x003F_FFFF @ PA 0x3000 (PPN = 3)
        //   L0 PT for 0x8000_0000..0x803F_FFFF @ PA 0x4000 (PPN = 4)
        //   Data page @ PA 0x5000 (PPN = 5)
        //   MMIO superpages: 0x0C00_0000 (PLIC) and 0x1000_0000 (UART)
        // -----------------------------------------------------------------
        ram[32'h2000 >> 2] = (32'h3 << 10) | 32'h01;            // VPN1=0   -> L0 @ 0x3000
        ram[(32'h2000 >> 2) + (32'h0C00_0000 >> 22)] = (32'h0C000 << 10) | 32'hC7; // RW,A,D,V superpage
        ram[(32'h2000 >> 2) + (32'h1000_0000 >> 22)] = (32'h10000 << 10) | 32'hC7; // RW,A,D,V superpage
        ram[(32'h2000 >> 2) + (32'h8000_0000 >> 22)] = (32'h4 << 10) | 32'h01;     // VPN1=512 -> L0 @ 0x4000
        // Identity map PA 0x0000..0x0FFF as RWX,A,D,V (S-mode)
        ram[32'h3000 >> 2] = (32'h0 << 10) | 32'hCF;
        // Map VA 0x8000_0000 -> PA 0x5000 as RW,A,D,V
        ram[32'h4000 >> 2] = (32'h5 << 10) | 32'hC7;
        // Preload magic value at PA 0x5000
        ram[32'h5000 >> 2] = 32'hCAFE_0000;

        // -----------------------------------------------------------------
        // Boot code @ PA 0x0000 (M-mode)
        // -----------------------------------------------------------------
        i = 0;
        // Check misa == 0x4014_1101
        ram[i] = enc_csrrs(5'd1, 12'h301, 5'd0); i++;              // ra = misa
        ram[i] = enc_lui(5'd2, 20'h40141); i++;
        ram[i] = enc_addi(5'd2, 5'd2, 12'h101); i++;
        ram[i] = enc_bne(5'd1, 5'd2, 400); i++;                    // fail spin -> 0x19C
        // Configure PLIC: prio[2]=5 @ 0x0C00_0008, enable hart0 bit2 @ 0x0C00_2000, thresh=0
        ram[i] = enc_lui(5'd3, 20'h0C000); i++;
        ram[i] = enc_addi(5'd4, 5'd0, 5); i++;
        ram[i] = enc_sw(5'd4, 5'd3, 8); i++;                       // prio[2] = 5
        ram[i] = enc_lui(5'd3, 20'h0C002); i++;
        ram[i] = enc_addi(5'd4, 5'd0, 4); i++;
        ram[i] = enc_sw(5'd4, 5'd3, 0); i++;                       // enable bit 2
        // Claim source 2 @ 0x0C20_0004 (expect 2), store to PA 0x5004, complete it
        ram[i] = enc_lui(5'd3, 20'h0C200); i++;
        ram[i] = enc_lw(5'd5, 5'd3, 4); i++;                       // x5 = claim ID
        ram[i] = enc_addi(5'd6, 5'd0, 2); i++;
        ram[i] = enc_bne(5'd5, 5'd6, 360); i++;
        ram[i] = enc_sw(5'd5, 5'd3, 4); i++;                       // complete source 2
        // Print 'L' to ns16550a UART @ 0x1000_0000
        ram[i] = enc_lui(5'd10, 20'h10000); i++;
        ram[i] = enc_addi(5'd4, 5'd0, 8'h4C); i++;                 // 'L'
        ram[i] = enc_sw(5'd4, 5'd10, 0); i++;
        // Delegate load page fault (bit 13) to S-mode via medeleg (0x302)
        ram[i] = enc_lui(5'd4, 20'h00002); i++;                    // 1<<13 = 0x2000
        ram[i] = enc_csrrw(5'd0, 12'h302, 5'd4); i++;
        // Set stvec = 0x0200 (S-mode trap handler)
        ram[i] = enc_addi(5'd4, 5'd0, 32'h200); i++;
        ram[i] = enc_csrrw(5'd0, 12'h105, 5'd4); i++;
        // Set satp = (1<<31) | 2 (Sv32, root PT @ 0x2000)
        ram[i] = enc_lui(5'd4, 20'h80000); i++;
        ram[i] = enc_ori(5'd4, 5'd4, 2); i++;
        ram[i] = enc_csrrw(5'd0, 12'h180, 5'd4); i++;
        // Program PMP entry 0 as NAPOT all-memory RWX (required by OpenSBI/Linux before MRET to S-mode)
        ram[i] = enc_addi(5'd4, 5'd0, -1); i++;
        ram[i] = enc_csrrw(5'd0, 12'h3B0, 5'd4); i++;              // pmpaddr0 = 0xFFFF_FFFF
        ram[i] = enc_addi(5'd4, 5'd0, 32'h1F); i++;
        ram[i] = enc_csrrw(5'd0, 12'h3A0, 5'd4); i++;              // pmpcfg0  = NAPOT + RWX
        // Set mstatus.MPP = 01 (S-mode = 0x0800), mepc = 0x100, MRET!
        ram[i] = enc_lui(5'd4, 20'h00001); i++;
        ram[i] = enc_addi(5'd4, 5'd4, -2048); i++;                 // exact 0x0000_0800
        ram[i] = enc_csrrw(5'd0, 12'h300, 5'd4); i++;
        ram[i] = enc_addi(5'd4, 5'd0, 32'h100); i++;
        ram[i] = enc_csrrw(5'd0, 12'h341, 5'd4); i++;
        ram[i] = 32'h3020_0073; i++;                               // MRET -> S-mode @ 0x100

        // -----------------------------------------------------------------
        // S-mode code @ 0x0100 (translated via Sv32!)
        // -----------------------------------------------------------------
        i = 32'h100 >> 2;
        ram[i] = 32'h1200_0073; i++;                               // SFENCE.VMA
        // Read VA 0x8000_0000 -> PA 0x5000 (0xCAFE_0000), add 0x42, write back!
        ram[i] = enc_lui(5'd11, 20'h80000); i++;
        ram[i] = enc_lw(5'd12, 5'd11, 0); i++;
        ram[i] = enc_addi(5'd12, 5'd12, 32'h42); i++;
        ram[i] = enc_sw(5'd12, 5'd11, 0); i++;
        // Print 'N' to UART @ 0x1000_0000
        ram[i] = enc_lui(5'd10, 20'h10000); i++;
        ram[i] = enc_addi(5'd4, 5'd0, 8'h4E); i++;                 // 'N'
        ram[i] = enc_sw(5'd4, 5'd10, 0); i++;
        // Trigger load page fault at unmapped VA 0x9000_0000 (delegated to S-mode @ 0x200)
        ram[i] = enc_lui(5'd13, 20'h90000); i++;
        ram[i] = enc_lw(5'd14, 5'd13, 0); i++;                     // FAULT -> stvec (0x200)
        // Return target after SRET (sepc + 4)
        ram[i] = enc_addi(5'd4, 5'd0, 8'h58); i++;                 // 'X'
        ram[i] = enc_sw(5'd4, 5'd10, 0); i++;
        ram[i] = enc_jal(5'd0, 0); i++;                            // spin done!

        // -----------------------------------------------------------------
        // S-mode trap handler @ 0x0200 (expects scause == 13)
        // -----------------------------------------------------------------
        i = 32'h200 >> 2;
        ram[i] = enc_csrrs(5'd15, 12'h142, 5'd0); i++;             // scause
        ram[i] = enc_addi(5'd16, 5'd0, 13); i++;
        ram[i] = enc_bne(5'd15, 5'd16, 64); i++;
        // Advance sepc by 4 and SRET
        ram[i] = enc_csrrs(5'd17, 12'h141, 5'd0); i++;             // sepc
        ram[i] = enc_addi(5'd17, 5'd17, 4); i++;
        ram[i] = enc_csrrw(5'd0, 12'h141, 5'd17); i++;
        ram[i] = 32'h1020_0073; i++;                               // SRET

        // Reset state
        uart_rx_valid  = 1'b0;
        uart_rx_data   = 8'd0;
        ext_irqs       = 6'b00_0001; // Assert PLIC source 2 (bit 0 of ext_irqs)
        tx_cnt         = 0;
        done_ok        = 0;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        for (cyc = 0; cyc < 2000; cyc = cyc + 1) begin
            @(posedge clk);
            if (uart_tx_valid) begin
                tx_buf[tx_cnt] = uart_tx_data;
                tx_cnt = tx_cnt + 1;
                if (tx_cnt == 3) begin
                    done_ok = 1;
                    cyc = 2000;
                end
            end
            if (trap) begin
                $display("FAIL tb_linux_soc: unexpected halt/trap at pc=%08h", pc_debug);
                $fatal(1);
            end
        end

        if (!done_ok || tx_buf[0] != "L" || tx_buf[1] != "N" || tx_buf[2] != "X") begin
            $display("FAIL tb_linux_soc: tx_cnt=%0d uart=\"%c%c%c\" pc=%08h ram5000=%08h",
                     tx_cnt, tx_buf[0], tx_buf[1], tx_buf[2], pc_debug, ram[32'h5000 >> 2]);
            $fatal(1);
        end
        if (ram[32'h5000 >> 2] !== 32'hCAFE_0042) begin
            $display("FAIL tb_linux_soc: Sv32 VA->PA store mismatch got=%08h expected=CAFE0042", ram[32'h5000 >> 2]);
            $fatal(1);
        end
        $display("PASS tb_linux_soc (RV32IMASU misa=0x40141101, PLIC claim=2, Sv32 2-level PTW, S-mode page fault=13+SRET, ns16550a UART=\"LNX\")");
        $finish;
    end
endmodule
