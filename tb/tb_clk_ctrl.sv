`timescale 1ns/1ps
module tb_clk_ctrl;
    // 500 MHz base (2.000 ns period) and 875 MHz boost (1.142 ns period ~ 1.75x)
    logic clk_base  = 1'b0;
    logic clk_boost = 1'b0;
    logic rst_n     = 1'b0;
    logic boost_en  = 1'b0;
    logic boost_active;
    logic clk_out;

    always #1.000 clk_base  = ~clk_base;
    always #0.571 clk_boost = ~clk_boost;

    birthday_clk_ctrl dut (
        .clk_base(clk_base),
        .clk_boost(clk_boost),
        .rst_n(rst_n),
        .boost_en(boost_en),
        .boost_active(boost_active),
        .clk_out(clk_out)
    );

    realtime last_rise;
    realtime period_ns;
    integer  base_edges, boost_edges, return_edges;
    real     base_freq_mhz, boost_freq_mhz, ratio;

    // Glitch detector: while out of reset, no rising-to-rising interval may be
    // shorter than the 875 MHz boost period (minus tiny rounding tolerance).
    always @(posedge clk_out) begin
        if (rst_n && (last_rise > 0.0)) begin
            period_ns = $realtime - last_rise;
            if (period_ns < 1.12) begin
                $fatal(1, "GLITCH detected on clk_out: period=%0.3f ns at t=%0.3f ns",
                       period_ns, $realtime);
            end
        end
        last_rise = $realtime;
    end

    initial begin
        last_rise    = 0.0;
        base_edges   = 0;
        boost_edges  = 0;
        return_edges = 0;

        #5;
        rst_n = 1'b1;

        // 1. Measure 500 MHz base clock frequency (10 cycles)
        repeat (2) @(posedge clk_out);
        if (boost_active) $fatal(1, "Expected boost_active=0 after reset");
        begin : measure_base
            realtime t0, t1;
            @(posedge clk_out);
            t0 = $realtime;
            repeat (10) begin
                @(posedge clk_out);
                base_edges = base_edges + 1;
            end
            t1 = $realtime;
            base_freq_mhz = (1000.0 * base_edges) / (t1 - t0);
        end

        // 2. Enable 1.75x boost mode (875 MHz) and wait for clean handoff
        boost_en = 1'b1;
        wait (boost_active === 1'b1);
        repeat (2) @(posedge clk_out);
        begin : measure_boost
            realtime t0, t1;
            @(posedge clk_out);
            t0 = $realtime;
            repeat (20) begin
                @(posedge clk_out);
                boost_edges = boost_edges + 1;
            end
            t1 = $realtime;
            boost_freq_mhz = (1000.0 * boost_edges) / (t1 - t0);
        end

        // 3. Switch back to base clock cleanly
        boost_en = 1'b0;
        wait (boost_active === 1'b0);
        repeat (5) begin
            @(posedge clk_out);
            return_edges = return_edges + 1;
        end

        ratio = boost_freq_mhz / base_freq_mhz;
        $display("BASE=%.2f MHz  BOOST=%.2f MHz  RATIO=%.3fx  (return edges=%0d)",
                 base_freq_mhz, boost_freq_mhz, ratio, return_edges);
        if (ratio < 1.74 || ratio > 1.76)
            $fatal(1, "Expected ~1.75x boost ratio, got %0.3fx", ratio);

        $display("PASS tb_clk_ctrl");
        $finish;
    end
endmodule
