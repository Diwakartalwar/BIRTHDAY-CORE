`timescale 1ns/1ps
// Glitch-free 2:1 clock mux for base vs. boost mode (e.g. 1.0x -> 1.75x).
//
// Important hardware note:
//   - clk_boost must be generated externally by a PLL / MMCM (e.g. 875 MHz
//     from a 500 MHz clk_base). RTL cannot multiply clock frequency on its own.
//   - For ASIC tape-out, replace the behavioral clock-gating AND/OR cells
//     below with foundry-qualified integrated clock-gating (ICG) / clock-mux
//     standard cells and prove timing closure at clk_boost via STA.
module birthday_clk_ctrl (
    input  logic clk_base,      // Base clock (e.g. 500 MHz)
    input  logic clk_boost,     // Boost clock (e.g. 875 MHz = 1.75x base)
    input  logic rst_n,         // Active-low async reset (defaults to clk_base)
    input  logic boost_en,      // 0 = base clock, 1 = boost clock
    output logic boost_active,  // High once switch to clk_boost is complete
    output logic clk_out        // Glitch-free muxed clock output
);
    logic base_meta,  base_en_q;
    logic boost_meta, boost_en_q;

    // Base-clock synchronizer and negedge-aligned enable
    always_ff @(posedge clk_base or negedge rst_n) begin
        if (!rst_n)
            base_meta <= 1'b1;
        else
            base_meta <= (~boost_en) & (~boost_en_q);
    end

    always_ff @(negedge clk_base or negedge rst_n) begin
        if (!rst_n)
            base_en_q <= 1'b1;
        else
            base_en_q <= base_meta;
    end

    // Boost-clock synchronizer and negedge-aligned enable
    always_ff @(posedge clk_boost or negedge rst_n) begin
        if (!rst_n)
            boost_meta <= 1'b0;
        else
            boost_meta <= boost_en & (~base_en_q);
    end

    always_ff @(negedge clk_boost or negedge rst_n) begin
        if (!rst_n)
            boost_en_q <= 1'b0;
        else
            boost_en_q <= boost_meta;
    end

    // Dead-time-protected clock mux (swap with foundry ICG cells for ASIC)
    assign clk_out      = (clk_base & base_en_q) | (clk_boost & boost_en_q);
    assign boost_active = boost_en_q;
endmodule
