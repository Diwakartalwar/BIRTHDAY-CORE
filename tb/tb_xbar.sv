`timescale 1ns/1ps
module tb_xbar;
    localparam integer N = 4;

    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk;

    logic [N-1:0]      m_req_valid;
    logic [N-1:0]      m_req_ready;
    logic [N-1:0]      m_req_write;
    logic [N*32-1:0]   m_req_addr;
    logic [N*32-1:0]   m_req_wdata;
    logic [N*4-1:0]    m_req_wstrb;
    logic [N-1:0]      m_req_is_lr;
    logic [N-1:0]      m_req_is_sc;
    logic [N-1:0]      m_req_lock;
    logic [N-1:0]      m_resp_valid;
    logic [N-1:0]      m_resp_err;
    logic [N*32-1:0]   m_resp_rdata;

    logic              s_req_valid;
    logic              s_req_ready;
    logic              s_req_write;
    logic [31:0]       s_req_addr;
    logic [31:0]       s_req_wdata;
    logic [3:0]        s_req_wstrb;
    logic              s_resp_valid;
    logic              s_resp_err;
    logic [31:0]       s_resp_rdata;

    logic              snoop_valid;
    logic [31:0]       snoop_addr;
    logic [1:0]        snoop_master;

    birthday_xbar #(.NUM_MASTERS(N)) dut (
        .clk(clk), .rst_n(rst_n),
        .m_req_valid(m_req_valid), .m_req_ready(m_req_ready),
        .m_req_write(m_req_write), .m_req_addr(m_req_addr),
        .m_req_wdata(m_req_wdata), .m_req_wstrb(m_req_wstrb),
        .m_req_is_lr(m_req_is_lr), .m_req_is_sc(m_req_is_sc),
        .m_req_lock(m_req_lock),
        .m_resp_valid(m_resp_valid), .m_resp_err(m_resp_err),
        .m_resp_rdata(m_resp_rdata),
        .s_req_valid(s_req_valid), .s_req_ready(s_req_ready),
        .s_req_write(s_req_write), .s_req_addr(s_req_addr),
        .s_req_wdata(s_req_wdata), .s_req_wstrb(s_req_wstrb),
        .s_resp_valid(s_resp_valid), .s_resp_err(s_resp_err),
        .s_resp_rdata(s_resp_rdata),
        .snoop_valid(snoop_valid), .snoop_addr(snoop_addr),
        .snoop_master(snoop_master)
    );

    integer i;
    integer seen_mask;

    initial begin
        m_req_valid  = '0;
        m_req_write  = '0;
        m_req_addr   = '0;
        m_req_wdata  = '0;
        m_req_wstrb  = '0;
        m_req_is_lr  = '0;
        m_req_is_sc  = '0;
        m_req_lock   = '0;
        s_req_ready  = 1'b1;
        s_resp_valid = 1'b0;
        s_resp_err   = 1'b0;
        s_resp_rdata = 32'b0;

        repeat (2) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        // Test 1: Simultaneous requests from all 4 masters -> round-robin grants
        seen_mask = 0;
        for (i = 0; i < N; i = i + 1) begin
            m_req_valid[i]          = 1'b1;
            m_req_write[i]          = 1'b0;
            m_req_addr[i*32 +: 32]  = 32'h0000_1000 + (i * 4);
        end

        repeat (N) begin
            #1;
            if (!s_req_valid) $fatal(1, "Expected s_req_valid high");
            for (i = 0; i < N; i = i + 1) begin
                if (m_req_ready[i]) seen_mask = seen_mask | (1 << i);
            end
            s_resp_valid = 1'b1;
            s_resp_err   = 1'b0;
            s_resp_rdata = s_req_addr ^ 32'hA5A5_0000;
            #1;
            for (i = 0; i < N; i = i + 1) begin
                if (m_req_ready[i]) begin
                    if (!m_resp_valid[i]) $fatal(1, "Expected m_resp_valid[%0d]", i);
                    if (m_resp_rdata[i*32 +: 32] !== (s_req_addr ^ 32'hA5A5_0000))
                        $fatal(1, "Bad rdata for master %0d", i);
                end
            end
            @(posedge clk);
            @(negedge clk);
            s_resp_valid = 1'b0;
        end
        m_req_valid = '0;
        if (seen_mask != 4'b1111) $fatal(1, "Round-robin missed masters: %b", seen_mask);

        // Test 2: Backpressure + multi-cycle response + error routing + snoop broadcast
        s_req_ready             = 1'b0;
        m_req_valid[2]          = 1'b1;
        m_req_write[2]          = 1'b1;
        m_req_addr[2*32 +: 32]  = 32'hDEAD_BEE0;
        m_req_wdata[2*32 +: 32] = 32'h1234_5678;
        m_req_wstrb[2*4 +: 4]   = 4'b0101;
        #1;
        if (m_req_ready != 4'b0000) $fatal(1, "Should backpressure when s_req_ready=0");
        if (snoop_valid) $fatal(1, "Should not snoop while stalled");
        @(posedge clk);
        @(negedge clk);

        s_req_ready = 1'b1;
        #1;
        if (!m_req_ready[2]) $fatal(1, "Expected master 2 grant");
        if (!snoop_valid || snoop_addr !== 32'hDEAD_BEE0 || snoop_master !== 2'd2)
            $fatal(1, "Bad snoop broadcast");
        if (!s_req_write || s_req_wstrb !== 4'b0101) $fatal(1, "Bad write/wstrb forwarding");
        @(posedge clk);
        @(negedge clk);
        m_req_valid[2] = 1'b0;

        s_resp_valid = 1'b1;
        s_resp_err   = 1'b1;
        s_resp_rdata = 32'hCAFE_BABE;
        #1;
        if (m_resp_valid !== 4'b0100) $fatal(1, "Response routed to wrong master: %b", m_resp_valid);
        if (m_resp_err   !== 4'b0100) $fatal(1, "Error routed to wrong master: %b", m_resp_err);
        @(posedge clk);
        @(negedge clk);
        s_resp_valid = 1'b0;
        s_resp_err   = 1'b0;

        // Test 3: LR/SC contention — both M0 and M1 reserve 0x2000; M0 SC wins (0), M1 SC fails (1)
        m_req_valid[0]         = 1'b1;
        m_req_write[0]         = 1'b0;
        m_req_is_lr[0]         = 1'b1;
        m_req_addr[0*32 +: 32] = 32'h0000_2000;
        s_resp_valid           = 1'b1;
        s_resp_rdata           = 32'h0000_0000;
        @(posedge clk);
        @(negedge clk);
        m_req_valid[0] = 1'b0; m_req_is_lr[0] = 1'b0;

        m_req_valid[1]         = 1'b1;
        m_req_write[1]         = 1'b0;
        m_req_is_lr[1]         = 1'b1;
        m_req_addr[1*32 +: 32] = 32'h0000_2000;
        @(posedge clk);
        @(negedge clk);
        m_req_valid[1] = 1'b0; m_req_is_lr[1] = 1'b0;

        // M0 executes SC -> succeeds (resp_rdata = 0, snoop fires)
        m_req_valid[0]          = 1'b1;
        m_req_write[0]          = 1'b1;
        m_req_is_sc[0]          = 1'b1;
        m_req_addr[0*32 +: 32]  = 32'h0000_2000;
        m_req_wdata[0*32 +: 32] = 32'h0000_0001;
        m_req_wstrb[0*4 +: 4]   = 4'b1111;
        #1;
        if (!s_req_valid || !snoop_valid || m_resp_rdata[31:0] !== 32'd0)
            $fatal(1, "Expected M0 SC.W to succeed with rdata=0");
        @(posedge clk);
        @(negedge clk);
        m_req_valid[0] = 1'b0; m_req_is_sc[0] = 1'b0;

        // M1 executes SC -> fails (suppressed slave write, resp_rdata = 1, no snoop)
        m_req_valid[1]          = 1'b1;
        m_req_write[1]          = 1'b1;
        m_req_is_sc[1]          = 1'b1;
        m_req_addr[1*32 +: 32]  = 32'h0000_2000;
        m_req_wdata[1*32 +: 32] = 32'h0000_0002;
        m_req_wstrb[1*4 +: 4]   = 4'b1111;
        #1;
        if (s_req_valid || snoop_valid)
            $fatal(1, "Failed SC.W must not issue slave write or snoop");
        if (!m_resp_valid[1] || m_resp_rdata[1*32 +: 32] !== 32'd1)
            $fatal(1, "Expected M1 SC.W to fail with rdata=1");
        @(posedge clk);
        @(negedge clk);
        m_req_valid[1] = 1'b0; m_req_is_sc[1] = 1'b0;
        s_resp_valid   = 1'b0;

        $display("PASS tb_xbar");
        $finish;
    end
endmodule
