`timescale 1ns/1ps
// Compact 16550-compatible UART (ns16550a) for OpenSBI / Linux earlycon & console.
// Register map (byte offsets 0x0..0x7, 32-bit word-aligned accesses supported via addr[4:2] or addr[2:0]):
//   0x0: RBR (R) / THR (W) / DLL (when LCR[7]=1)
//   0x1: IER (RW) / DLM (when LCR[7]=1)
//   0x2: IIR (R) / FCR (W)
//   0x3: LCR (RW)
//   0x4: MCR (RW)
//   0x5: LSR (R: bit0=DR, bit5=THRE, bit6=TEMT)
//   0x6: MSR (R)
//   0x7: SCR (RW)
module birthday_uart16550 #(
    parameter integer FIFO_DEPTH = 8
) (
    input  logic       clk,
    input  logic       rst_n,

    input  logic       req_valid,
    input  logic       req_write,
    input  logic [2:0] reg_addr,
    input  logic [7:0] req_wdata,
    output logic       resp_valid,
    output logic [7:0] resp_rdata,

    // External byte-stream console interface
    output logic       tx_valid,
    output logic [7:0] tx_data,
    input  logic       rx_valid,
    input  logic [7:0] rx_data,

    output logic       irq_out
);
    localparam integer PW = (FIFO_DEPTH > 1) ? $clog2(FIFO_DEPTH) : 1;
    localparam integer CW = $clog2(FIFO_DEPTH + 1);

    logic [7:0] ier_q, fcr_q, lcr_q, mcr_q, scr_q, dll_q, dlm_q;
    logic [7:0] rx_fifo [0:FIFO_DEPTH-1];
    logic [PW-1:0] rx_rd_q, rx_wr_q;
    logic [CW-1:0] rx_cnt_q;
    logic          rx_empty, rx_full;
    logic          rx_push, rx_pop;
    logic          dlab;
    logic          irq_rx, irq_tx;
    logic [7:0]    iir_val, lsr_val;
    integer i;

    assign dlab     = lcr_q[7];
    assign rx_empty = (rx_cnt_q == '0);
    assign rx_full  = (rx_cnt_q == FIFO_DEPTH[CW-1:0]);
    assign lsr_val  = {1'b0, 1'b1, 1'b1, 4'b0000, !rx_empty}; // TEMT=1, THRE=1, DR=!rx_empty
    assign irq_rx   = ier_q[0] && !rx_empty;
    assign irq_tx   = ier_q[1];
    assign irq_out  = irq_rx || irq_tx;
    assign iir_val  = irq_rx ? 8'hC4 : (irq_tx ? 8'hC2 : 8'hC1);

    assign rx_push  = rx_valid && !rx_full;
    assign rx_pop   = req_valid && !req_write && !dlab && (reg_addr == 3'd0) && !rx_empty;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ier_q      <= 8'd0;
            fcr_q      <= 8'd0;
            lcr_q      <= 8'd0;
            mcr_q      <= 8'd0;
            scr_q      <= 8'd0;
            dll_q      <= 8'd1;
            dlm_q      <= 8'd0;
            rx_rd_q    <= '0;
            rx_wr_q    <= '0;
            rx_cnt_q   <= '0;
            tx_valid   <= 1'b0;
            tx_data    <= 8'd0;
            resp_valid <= 1'b0;
            resp_rdata <= 8'd0;
            for (i = 0; i < FIFO_DEPTH; i = i + 1)
                rx_fifo[i] <= 8'd0;
        end else begin
            tx_valid   <= 1'b0;
            resp_valid <= 1'b0;

            if (rx_push) begin
                rx_fifo[rx_wr_q] <= rx_data;
                rx_wr_q          <= rx_wr_q + {{(PW-1){1'b0}}, 1'b1};
            end
            if (rx_pop) begin
                rx_rd_q <= rx_rd_q + {{(PW-1){1'b0}}, 1'b1};
            end
            if (rx_push && !rx_pop)
                rx_cnt_q <= rx_cnt_q + {{(CW-1){1'b0}}, 1'b1};
            else if (!rx_push && rx_pop)
                rx_cnt_q <= rx_cnt_q - {{(CW-1){1'b0}}, 1'b1};

            if (req_valid) begin
                resp_valid <= 1'b1;
                resp_rdata <= 8'd0;
                if (req_write) begin
                    case (reg_addr)
                        3'd0: if (dlab) dll_q <= req_wdata;
                              else begin tx_valid <= 1'b1; tx_data <= req_wdata; end
                        3'd1: if (dlab) dlm_q <= req_wdata;
                              else ier_q <= req_wdata;
                        3'd2: begin
                            fcr_q <= req_wdata;
                            if (req_wdata[1]) begin
                                rx_rd_q  <= '0;
                                rx_wr_q  <= '0;
                                rx_cnt_q <= '0;
                            end
                        end
                        3'd3: lcr_q <= req_wdata;
                        3'd4: mcr_q <= req_wdata;
                        3'd7: scr_q <= req_wdata;
                        default: ;
                    endcase
                end else begin
                    case (reg_addr)
                        3'd0: resp_rdata <= dlab ? dll_q : (rx_empty ? 8'd0 : rx_fifo[rx_rd_q]);
                        3'd1: resp_rdata <= dlab ? dlm_q : ier_q;
                        3'd2: resp_rdata <= iir_val;
                        3'd3: resp_rdata <= lcr_q;
                        3'd4: resp_rdata <= mcr_q;
                        3'd5: resp_rdata <= lsr_val;
                        3'd6: resp_rdata <= 8'hB0; // DCD/DSR/CTS ready
                        3'd7: resp_rdata <= scr_q;
                    endcase
                end
            end
        end
    end
endmodule
