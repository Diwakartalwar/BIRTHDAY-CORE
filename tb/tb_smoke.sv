`timescale 1ns/1ps
module tb_smoke;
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

    logic [31:0] mem [0:255];
    logic [31:0] imem_pending_addr, dmem_pending_addr;
    logic imem_pending, dmem_pending;

    birthday_soc dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req_valid(imem_req_valid), .imem_req_ready(imem_req_ready),
        .imem_req_addr(imem_req_addr), .imem_resp_valid(imem_resp_valid),
        .imem_resp_rdata(imem_resp_rdata),
        .dmem_req_valid(dmem_req_valid), .dmem_req_ready(dmem_req_ready),
        .dmem_req_write(dmem_req_write), .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata), .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_resp_valid(dmem_resp_valid), .dmem_resp_rdata(dmem_resp_rdata),
        .pc_debug(pc_debug), .trap(trap)
    );

    assign imem_req_ready = !imem_pending;
    assign dmem_req_ready = !dmem_pending;

    always_ff @(posedge clk) begin
        imem_resp_valid <= 0;
        dmem_resp_valid <= 0;
        if (imem_req_valid && imem_req_ready) begin
            imem_pending <= 1;
            imem_pending_addr <= imem_req_addr;
        end
        if (imem_pending) begin
            imem_resp_valid <= 1;
            imem_resp_rdata <= mem[imem_pending_addr[9:2]];
            imem_pending <= 0;
        end
        if (dmem_req_valid && dmem_req_ready) begin
            dmem_pending <= 1;
            dmem_pending_addr <= dmem_req_addr;
            if (dmem_req_write) begin
                for (integer j=0; j<4; j=j+1)
                    if (dmem_req_wstrb[j])
                        mem[dmem_req_addr[9:2]][j*8 +: 8] <= dmem_req_wdata[j*8 +: 8];
            end
        end
        if (dmem_pending) begin
            dmem_resp_valid <= 1;
            dmem_resp_rdata <= mem[dmem_pending_addr[9:2]];
            dmem_pending <= 0;
        end
    end

    initial begin
        imem_resp_valid = 0;
        dmem_resp_valid = 0;
        imem_pending = 0;
        dmem_pending = 0;
        // addi x1,x0,7; addi x2,x1,5; ebreak
        mem[0] = 32'h00700093;
        mem[1] = 32'h00508113;
        mem[2] = 32'h00100073;
        repeat (4) @(posedge clk);
        rst_n = 1;
        repeat (80) @(posedge clk);
        if (!trap) $fatal(1, "Expected EBREAK trap was not observed");
        $display("BIRTHDAY-CORE smoke test reached EBREAK. PC=%h", pc_debug);
        $finish;
    end
endmodule
