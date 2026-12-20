# ASIC readiness checklist

This repository is **not** tape-out ready. Use this checklist to track progress
from the current `speed1` 5-stage RV32IM RTL baseline to a signoff candidate.

## Verification & RTL quality
- [x] Fix `d_req_ready` backpressure handling in `rtl/birthday_core.sv`.
- [x] Parameterize `mhartid` (`HART_ID`) and add `birthday_xbar`, `birthday_multicore`, and `birthday_clk_ctrl`.
- [ ] Fix the mid-MULDIV IRQ fast-path double-commit (`minstret_cnt` and WB signals).
- [ ] Fix and review all lint warnings across at least two independent toolchains (e.g., Verilator, Yosys, Icarus Verilog).
- [x] Add directed RV32I/M/CSR/IRQ/bus/trap regression tests (`run_tests.bat`) and `tb/rv32i_cov.sv`.
- [x] Integrate official `riscv-tests` (`rv32ui`, `rv32um`, `rv32mi`) via `tools/run_riscv_tests.py`.
- [x] Add Dhrystone benchmark and cycle-cause profiler (`tb/tb_dhrystone.sv`).
- [ ] Add reference-model differential random testing.
- [ ] Add SVA for cache protocol, pipeline invariants, and core control FSM.
- [ ] Run formal checks on cache and control logic.

## Architecture & SoC integration
- [x] Add machine-mode CSRs (`mstatus`, `misa`, `mie`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`, `mip`, `mcycle`, `minstret`).
- [x] Add CLINT-style timer (`mtime`/`mtimecmp` at `0x0200_xxxx`) and interrupt handling.
- [ ] Decide final memory map, bus protocol, boot ROM, UART, and external interrupt controller.
- [ ] Add configurable reset vector and debug module if required.
- [ ] Replace BRAM-inferred cache arrays with characterized foundry SRAM macros.
- [ ] Re-evaluate `valid_array` (1024-bit async-reset FF mux) and the cross-cache combinational path (`dcache.hit` -> `i_req_valid`).

## Physical design & signoff
- [ ] Define and recreate SDC constraints for the 500 MHz base / 875 MHz boost target on the chosen process node, voltage, temperature, RC corners, and standard-cell library.
- [ ] Synthesize and inspect area, timing, power, and inferred memories.
- [ ] Floorplan, place, CTS, route, extract parasitics, and run multi-corner STA.
- [ ] Run CDC/RDC, reset-domain review, DFT, scan insertion, and ATPG.
- [ ] Complete DRC, LVS, antenna, IR-drop, and electromigration signoff.
- [ ] Freeze source, constraints, tool versions, and reproducible build scripts.
