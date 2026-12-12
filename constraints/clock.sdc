# Illustrative only. Replace clock port name, IO delays, uncertainties,
# operating corners, derates and library setup with foundry/project values.
create_clock -name core_clk -period 1.4286 [get_ports clk]
set_clock_uncertainty 0.080 [get_clocks core_clk]
