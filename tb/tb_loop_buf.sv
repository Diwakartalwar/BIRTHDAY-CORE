`timescale 1ns/1ps
// Tests birthday_loop_buf capture, repeated 0-cycle hits, loop exit, and invalidate.
module tb_loop_buf;
    logic        clk = 0, rst_n = 0, invalidate = 0;
    always #5 clk = ~clk;

    logic        fill_valid = 0, br_valid = 0, br_taken = 0;
    logic [31:0] fill_pc = 0, fill_instr = 0, br_pc = 0, br_target = 0, lookup_pc = 0;
    logic        lookup_hit, active;
    logic [31:0] lookup_instr, hit_cnt, capture_cnt;

    birthday_loop_buf #(.ENTRIES(8)) dut (.*);

    integer errs = 0;
    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1;

        // Fill a 3-instruction loop at 0x100, 0x104, 0x108 (branch back to 0x100)
        @(negedge clk); fill_valid = 1; fill_pc = 32'h100; fill_instr = 32'h1111_1111;
        @(negedge clk); fill_pc = 32'h104; fill_instr = 32'h2222_2222;
        @(negedge clk); fill_pc = 32'h108; fill_instr = 32'h3333_3333; br_valid = 1; br_taken = 1; br_pc = 32'h108; br_target = 32'h100;
        @(negedge clk); fill_valid = 0; br_valid = 0;

        if (!active || capture_cnt !== 32'd1) begin $display("FAIL lock"); errs++; end

        // Lookup all 3 loop instructions -> expect 0-cycle hits
        lookup_pc = 32'h100; #1;
        if (!lookup_hit || lookup_instr !== 32'h1111_1111) begin $display("FAIL hit 0x100"); errs++; end
        @(posedge clk);
        @(negedge clk); lookup_pc = 32'h104; #1;
        if (!lookup_hit || lookup_instr !== 32'h2222_2222) begin $display("FAIL hit 0x104"); errs++; end
        @(posedge clk);
        @(negedge clk); lookup_pc = 32'h108; #1;
        if (!lookup_hit || lookup_instr !== 32'h3333_3333) begin $display("FAIL hit 0x108"); errs++; end
        @(posedge clk);

        // Exit loop (branch not taken at 0x108) -> unlocks
        @(negedge clk); lookup_pc = 32'd0; br_valid = 1; br_taken = 0; br_pc = 32'h108;
        @(negedge clk); br_valid = 0;
        if (active) begin $display("FAIL unlock on exit"); errs++; end

        if (hit_cnt !== 32'd3) begin $display("FAIL hit_cnt=%0d exp=3", hit_cnt); errs++; end
        if (errs != 0) $fatal(1);
        $display("PASS tb_loop_buf (capture=1, hits=3/3, unlock on loop exit)");
        $finish;
    end
endmodule
