`timescale 1ns/1ps
module tb_csr;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic imem_req_valid, imem_req_ready, imem_resp_valid;
    logic [31:0] imem_req_addr, imem_resp_rdata;
    logic dmem_req_valid, dmem_req_ready, dmem_req_write, dmem_resp_valid;
    logic [31:0] dmem_req_addr, dmem_req_wdata, dmem_resp_rdata;
    logic [3:0] dmem_req_wstrb;
    logic [31:0] pc_debug;
    logic trap;

    logic [31:0] mem [0:511];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;
    logic        pass_seen;
    logic [31:0] pass_val;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_err(1'b0), .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_resp_valid(dmem_resp_valid), .dmem_resp_err(1'b0), .dmem_resp_rdata(dmem_resp_rdata),
        .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
        .pc_debug(pc_debug), .trap(trap)
    );

    rv32i_cov u_cov (
        .clk(clk), .rst_n(rst_n),
        .state(dut.u_core.state), .instr(dut.u_core.instr)
    );

    assign imem_req_ready = !imem_pending;
    assign dmem_req_ready = !dmem_pending;

    integer j;

    always_ff @(posedge clk) begin
        imem_resp_valid <= 0;
        dmem_resp_valid <= 0;
        if (imem_req_valid && imem_req_ready) begin
            imem_pending <= 1;
            imem_pending_addr <= imem_req_addr;
        end
        if (imem_pending) begin
            imem_resp_valid <= 1;
            imem_resp_rdata <= mem[imem_pending_addr[10:2]];
            imem_pending <= 0;
        end
        if (dmem_req_valid && dmem_req_ready) begin
            dmem_pending <= 1;
            dmem_pending_addr <= dmem_req_addr;
            if (dmem_req_write) begin
                if (dmem_req_addr == 32'h1000_0000) begin
                    pass_seen <= 1'b1;
                    pass_val  <= dmem_req_wdata;
                end else if (dmem_req_addr[31:11] == 21'b0) begin
                    for (j = 0; j < 4; j = j + 1)
                        if (dmem_req_wstrb[j])
                            mem[dmem_req_addr[10:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
                end
            end
        end
        if (dmem_pending) begin
            dmem_resp_valid <= 1;
            dmem_resp_rdata <= mem[dmem_pending_addr[10:2]];
            dmem_pending <= 0;
        end
    end

    initial begin
        #100000;
        $display("TIMEOUT");
        $fatal(1, "tb_csr TIMEOUT after 100000 ns");
    end

    initial begin
        imem_resp_valid = 0;
        dmem_resp_valid = 0;
        imem_pending = 0;
        dmem_pending = 0;
        pass_seen = 0;
        pass_val = 0;
        for (j = 0; j < 512; j = j + 1)
            mem[j] = 32'h0000_0000;
        $readmemh("tb/prog_csr.hex", mem);

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        begin : wait_loop
            forever begin
                @(posedge clk);
                if (pass_seen) disable wait_loop;
            end
        end

        if (pass_val !== 32'h0000_0001)
            $fatal(1, "Unexpected pass/fail value at 0x10000000: %h (mcause=%h mepc=%h)",
                   pass_val, dut.u_core.mcause, dut.u_core.mepc);
        if (trap !== 1'b0)
            $fatal(1, "Unexpected HALT trap");
        if (mem[256] !== 32'd3)
            $fatal(1, "Expected 3 traps on read-only CSR writes, got %0d", mem[256]);

        $display("BIRTHDAY-CORE CSR test PASSED. traps=%0d val=%h", mem[256], pass_val);
        u_cov.report();
        $finish;
    end
endmodule
