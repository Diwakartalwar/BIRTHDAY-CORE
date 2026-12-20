# BIRTHDAY-CORE

A synthesizable, ASIC-oriented RV32IM (+ Zicsr / Zifencei) 5-stage pipelined
processor with separate 4 KiB direct-mapped L1 caches, machine-mode CSRs and
interrupts, a round-robin multi-core crossbar, and a glitch-free boost clock
controller.

Target clock: **500 MHz base (`2.000 ns`)** / **875 MHz boost (`1.143 ns`, 1.75×)**.
These are design targets to be proven via synthesis and STA against a selected
process library; they are not guaranteed frequencies.

## Current architecture (`speed1` branch)

- **ISA**: RV32I + RV32M (`MUL*`/`DIV*`/`REM*`) + Zicsr + Zifencei.
  `FENCE` is a NOP; `FENCE.I` flushes the pipeline and invalidates the I-cache.
- **Pipeline**: In-order, single-issue 5-stage pipeline (`IF`, `ID`, `EX`,
  `MEM`, `WB`) with forwarding, load-use stall, I-cache skid buffer/poisoning,
  and full `d_req_ready` backpressure support.
- **CSRs & traps**: Machine-mode CSRs (`mstatus`, `misa`, `mie`, `mtvec`,
  `mscratch`, `mepc`, `mcause`, `mtval`, `mip`, `mcycle`/`h`, `minstret`/`h`,
  and parameterized `mhartid`), plus CLINT-style timer (`0x0200_4000` / `0x0200_BFF8`).
- **Caches**: Separate direct-mapped 4 KiB (1024 × 32-bit) BRAM-inferred L1 I/D
  caches with 1-cycle back-to-back read hits; D-cache is write-through / no write
  allocate.
- **Multi-core & boost**: Parameterized N-to-1 round-robin arbiter
  (`birthday_xbar`), 4-core SMP cluster wrapper (`birthday_multicore`), and a
  glitch-free 2:1 base/boost clock mux (`birthday_clk_ctrl`).
- **Not yet included**: MMU/virtual memory, U/S privilege modes, RV32A atomics,
  compressed ISA, floating point, debug triggers (Sdtrig), PMP, or D-cache
  coherency/snooping.

## Repository

- `rtl/birthday_core.sv` — 5-stage RV32IM pipeline (`HART_ID` parameter).
- `rtl/birthday_muldiv.sv` — Iterative 32-cycle RV32M unit.
- `rtl/direct_mapped_cache.sv` — Parameterized BRAM-inferred direct-mapped cache.
- `rtl/birthday_soc.sv` — Core + I/D caches + CLINT-style timer.
- `rtl/birthday_xbar.sv` — Parameterized N-to-1 round-robin crossbar/arbiter.
- `rtl/birthday_multicore.sv` — Parameterized multi-core cluster wrapper.
- `rtl/birthday_clk_ctrl.sv` — Glitch-free base/boost clock mux (500 / 875 MHz target).
- `tb/` — Directed testbenches, `tb_xbar.sv`, `tb_multicore.sv`, `tb_clk_ctrl.sv`, `tb_riscv_tests.sv`, `tb_dhrystone.sv`, and `rv32i_cov.sv`.
- `tools/` — `asm.py`, linker scripts, and `run_riscv_tests.py`.
- `docs/ENGINEERING_SPEC.md` — Engineering specification (Rev 0.2).
- `docs/ASIC_READINESS_CHECKLIST.md` — Tape-out readiness checklist.

## Build / simulate

- **Directed regression**: `run_tests.bat` (runs `asm.py` self-test + 8 core testbenches).
- **Multi-core & crossbar & clock controller** (with Icarus Verilog):
  ```sh
  iverilog -g2012 -Wall -s tb_multicore -o simv_mc.out \
    rtl/direct_mapped_cache.sv rtl/birthday_muldiv.sv rtl/birthday_core.sv \
    rtl/birthday_soc.sv rtl/birthday_xbar.sv rtl/birthday_multicore.sv tb/tb_multicore.sv
  vvp simv_mc.out

  iverilog -g2012 -Wall -s tb_clk_ctrl -o simv_clk.out \
    rtl/birthday_clk_ctrl.sv tb/tb_clk_ctrl.sv
  vvp simv_clk.out
  ```
- **Official `riscv-tests`**: `python tools/run_riscv_tests.py` (64/67 pass; the 3
  failures are optional `breakpoint`/Sdtrig, `pmpaddr`/PMP, and `ma_data`
  hardware-misaligned tests).

## ASIC note

This RTL has not been synthesized with a foundry library, formally verified,
placed, routed, or closed with multi-corner STA. For tape-out, replace the
cache arrays with foundry SRAM macros, replace the behavioral clock mux with
foundry ICG/mux cells, supply the 875 MHz boost clock from an external PLL/MMCM,
and recreate SDC constraints for your target process.
