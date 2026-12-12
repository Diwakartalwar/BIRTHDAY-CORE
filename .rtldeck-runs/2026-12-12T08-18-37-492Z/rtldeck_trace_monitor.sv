module rtldeck_trace_monitor;
  initial begin
    $dumpfile("rtldeck.vcd");
    $dumpvars(0, tb_smoke);
  end
endmodule
