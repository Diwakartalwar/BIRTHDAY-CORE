# ASIC readiness checklist

This repository is **not** tape-out ready. Use this checklist to track progress
from the current `speed1` 2-wide RV32IMA(SU) + APU RTL to a signoff candidate.

## Verification & RTL quality
- [x] Fix `d_req_ready` backpressure handling in `rtl/birthday_core.sv`.
- [x] Parameterize `mhartid` (`HART_ID`) and add `birthday_xbar`, `birthday_multicore`, `birthday_clk_ctrl`, and `birthday_apu`.
- [x] Fix the mid-MULDIV IRQ fast-path double-commit (`minstret_cnt` and WB signals).
- [x] Add directed RV32I/M/CSR/IRQ/bus/trap regression tests (`run_tests.bat`) and `tb/rv32i_cov.sv`.
- [x] Integrate official `riscv-tests` (`rv32ui`, `rv32um`, `rv32mi`) — **67/67 pass**.
- [x] Add Dhrystone benchmark and cycle-cause profiler (`tb/tb_dhrystone.sv`) — **`2.119 DMIPS/MHz`, `IPC=1.5008`**.
- [x] Add immediate SVA protocol monitor (`tb/birthday_sva.sv`) and randomized multicore/APU stress tests (`tb_multicore_stress`, `tb_apu_stress`).
- [ ] Resolve remaining Verilator `UNOPTFLAT` static sensitivity warnings (`d_req_ready` ↔ `d_issue_en` and mutually-exclusive `EX0↔EX1` cascade).
- [ ] Add reference-model differential random instruction fuzzing and CoreMark benchmark.
- [ ] Run formal checks on cache coherency, `LR`/`SC`, and core control FSM.

## Architecture & SoC integration
- [x] Add machine-mode CSRs (`mstatus`, `misa`, `mie`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`, `mip`, `mcycle`, `minstret`, `mhartid`).
- [x] Add optional Supervisor/User-mode CSRs (`ENABLE_SUPERVISOR=1`), `SRET`, `SFENCE.VMA`, `medeleg`/`mideleg`, and dual `sv32_mmu` integration (`birthday_soc_linux.sv`).
- [x] Add CLINT (`MSIP`, `mtime`/`mtimecmp`), `birthday_plic`, and `birthday_uart16550` (`ns16550a`).
- [x] Add 2-way set-associative L2 (WT) + L3/APU-LLC (WB) (`shared_cache.sv`) and 4/8-lane GPU with extended shader ISA (`birthday_gpu.sv`).
- [x] Add RV32C expander (`rv32c_expand.sv`) and halfword-aligning fetch shim (`rvc_fetch_shim.sv`).
- [ ] Wire `rvc_fetch_shim` into `birthday_soc_linux` behind a runtime/compile-time `ENABLE_RVC` option and boot OpenSBI/Linux.
- [ ] Replace BRAM-inferred cache arrays, `data_p1`/`tag_p1`, and the 512-entry FF BTB/PHT with characterized foundry SRAM macros.
- [x] Add 16-entry PMP (`ENABLE_PMP`: `pmpcfg0..3`, `pmpaddr0..15`, `OFF`/`TOR`/`NA4`/`NAPOT`, `L` lock), `Sdtrig` triggers (`ENABLE_TRIG`: `tselect`, `tdata1/2`, `tinfo`), and minimal RISC-V Debug Module 0.13 (`birthday_dm.sv`, `dcsr`/`dpc`/`dscratch0..1`).
- [ ] Add configurable reset vector and JTAG-DTM wrapper for `birthday_dm.sv` if required.

## Physical design & signoff
- [ ] Define and recreate SDC constraints for the 500 MHz base / 875 MHz boost target on the chosen process node, voltage, temperature, RC corners, and standard-cell library.
- [ ] Replace behavioral `birthday_clk_ctrl` mux with foundry ICG/mux cells and external PLL/MMCM.
- [ ] Floorplan, place, CTS, route, extract parasitics, and run multi-corner STA.
- [ ] Run CDC/RDC, reset-domain review, DFT, scan insertion, and ATPG.
- [ ] Complete DRC, LVS, antenna, IR-drop, and electromigration signoff.
- [ ] Freeze source, constraints, tool versions, and reproducible build scripts.
