# Conservative 100 MHz target for the multi-cycle RV32I baseline.
# Replace clock port name, IO delays, uncertainties, operating corners,
# derates and library setup with foundry/project values.
create_clock -name core_clk -period 10.000 [get_ports clk]
set_clock_uncertainty 0.200 [get_clocks core_clk]
