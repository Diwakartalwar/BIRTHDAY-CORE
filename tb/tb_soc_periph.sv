`timescale 1ns/1ps
// End-to-end test: software toggles BOOST_CTRL (0x0200_C004) to switch
// birthday_clk_ctrl from 500 MHz -> 875 MHz, waits for boost_active (bit 1),
// prints "OK" via UART_TX (0x0200_C000), and verifies SVA invariants.
module tb_soc_periph;
    localparam integer NUM_CORES = 1;

    logic clk_base  = 1'b0;
    logic clk_boost = 1'b0;
    logic rst_n     = 1'b0;
    always #1.000 clk_base  = ~clk_base;
    always #0.571 clk_boost = ~clk_boost;

    logic clk, boost_en, boost_active;
    birthday_clk_ctrl u_clk (
        .clk_base(clk_base), .clk_boost(clk_boost), .rst_n(rst_n),
        .boost_en(boost_en), .boost_active(boost_active), .clk_out(clk)
    );

    logic        mem_req_valid, mem_req_ready, mem_req_write, mem_resp_valid;
    logic [31:0] mem_req_addr, mem_req_wdata, mem_resp_rdata;
    logic [3:0]  mem_req_wstrb;
    logic [31:0] pc_debug;
    logic        trap, uart_tx_valid;
    logic [7:0]  uart_tx_data;

    birthday_multicore #(.NUM_CORES(NUM_CORES)) dut (
        .clk(clk), .rst_n(rst_n),
        .mem_req_valid(mem_req_valid), .mem_req_ready(mem_req_ready),
        .mem_req_write(mem_req_write), .mem_req_addr(mem_req_addr),
        .mem_req_wdata(mem_req_wdata), .mem_req_wstrb(mem_req_wstrb),
        .mem_resp_valid(mem_resp_valid), .mem_resp_err(1'b0),
        .mem_resp_rdata(mem_resp_rdata),
        .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
        .pc_debug(pc_debug), .trap(trap),
        .uart_tx_valid(uart_tx_valid), .uart_tx_data(uart_tx_data),
        .boost_en(boost_en), .boost_active(boost_active)
    );

    birthday_sva_monitor #(.NUM_CORES(NUM_CORES)) u_sva (
        .clk(clk), .rst_n(rst_n),
        .m_req_ready(dut.m_req_ready),
        .m_resp_valid(dut.m_resp_valid),
        .m_req_is_sc(dut.m_req_is_sc),
        .s_req_valid(mem_req_valid),
        .s_req_ready(mem_req_ready),
        .s_req_write(mem_req_write),
        .snoop_valid(dut.snoop_valid),
        .trap(trap)
    );

    logic [31:0] mem [0:255];
    logic        mem_pending, mem_pending_write;
    logic [31:0] mem_pending_addr;
    logic [7:0]  tx_buf [0:3];
    integer      tx_cnt, cycles, j, k;
    logic        saw_boost;

    assign mem_req_ready = !mem_pending;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_resp_valid <= 1'b0;
            mem_pending    <= 1'b0;
            mem_pending_write <= 1'b0;
            mem_pending_addr  <= 32'd0;
            mem_resp_rdata <= 32'd0;
            tx_cnt         <= 0;
            cycles         <= 0;
            saw_boost      <= 1'b0;
        end else begin
            cycles         <= cycles + 1;
            mem_resp_valid <= 1'b0;
            if (boost_active) saw_boost <= 1'b1;

            if (uart_tx_valid && tx_cnt < 4) begin
                tx_buf[tx_cnt] <= uart_tx_data;
                tx_cnt         <= tx_cnt + 1;
            end

            if (mem_req_valid && mem_req_ready) begin
                mem_pending       <= 1'b1;
                mem_pending_write <= mem_req_write;
                mem_pending_addr  <= mem_req_addr;
                if (mem_req_write && (mem_req_addr[31:10] == 22'b0)) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (mem_req_wstrb[j])
                            mem[mem_req_addr[9:2]][j*8 +: 8] <= mem_req_wdata[j*8 +: 8];
                end
            end
            if (mem_pending) begin
                mem_resp_valid <= 1'b1;
                mem_resp_rdata <= (!mem_pending_write && (mem_pending_addr[31:10] == 22'b0))
                                  ? mem[mem_pending_addr[9:2]] : 32'd0;
                mem_pending    <= 1'b0;
            end
        end
    end

    always @(negedge clk) begin
        if (rst_n) begin
            if (trap) $fatal(1, "Unexpected trap");
            if (tx_cnt == 2) begin
                if (!saw_boost) $fatal(1, "boost_active never asserted!");
                if (tx_buf[0] !== 8'h4f || tx_buf[1] !== 8'h4b) // "OK"
                    $fatal(1, "Bad UART output: %c%c", tx_buf[0], tx_buf[1]);
                $display("PASS tb_soc_periph (UART=\"%c%c\", boost_active=1, cycles=%0d)",
                         tx_buf[0], tx_buf[1], cycles);
                $finish;
            end
            if (cycles >= 2000) $fatal(1, "TIMEOUT tb_soc_periph (tx_cnt=%0d boost=%b)", tx_cnt, boost_active);
        end
    end

    initial begin
        for (k = 0; k < 256; k = k + 1) mem[k] = 32'h0;
        // 0x00: lui  x5, 0x0200c        (0200c2b7)  # x5 = 0x0200_C000
        // 0x04: addi x6, x0, 1          (00100313)
        // 0x08: sw   x6, 4(x5)          (0062a223)  # BOOST_CTRL = 1 (request 875 MHz)
        // poll:
        // 0x0c: lw   x7, 4(x5)          (0042a383)  # read BOOST_CTRL
        // 0x10: andi x7, x7, 2          (0023f393)  # test boost_active (bit 1)
        // 0x14: beq  x7, x0, poll       (fe038ce3)
        // 0x18: addi x8, x0, 'O' (0x4f) (04f00413)
        // 0x1c: sw   x8, 0(x5)          (0082a023)  # UART_TX = 'O'
        // 0x20: addi x8, x0, 'K' (0x4b) (04b00413)
        // 0x24: sw   x8, 0(x5)          (0082a023)  # UART_TX = 'K'
        // done:
        // 0x28: jal  x0, done           (0000006f)
        mem[0]  = 32'h0200c2b7;
        mem[1]  = 32'h00100313;
        mem[2]  = 32'h0062a223;
        mem[3]  = 32'h0042a383;
        mem[4]  = 32'h0023f393;
        mem[5]  = 32'hfe038ce3;
        mem[6]  = 32'h04f00413;
        mem[7]  = 32'h0082a023;
        mem[8]  = 32'h04b00413;
        mem[9]  = 32'h0082a023;
        mem[10] = 32'h0000006f;

        #6;
        rst_n = 1'b1;
    end
endmodule
