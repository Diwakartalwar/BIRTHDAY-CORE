# BIRTHDAY-CORE / BIRTHDAY-APU

A synthesizable, coherent **quad-core RV32IMA (+ Zicsr / Zifencei) processor**
paired with a **4-lane SIMT/SIMD compute GPU**, a standalone **Sv32 MMU**, a
standalone **RV32C decompressor**, and a glitch-free **500 MHz / 875 MHz boost
clock controller**.

> **Target clocks**: **500 MHz base (`2.000 ns`)** / **875 MHz boost (`1.143 ns`, 1.75×)**.
> These are design targets to be proven via synthesis and multi-corner STA on a
> selected process library; they are not guaranteed frequencies.

## Highlights

- **Single-core performance**: **`0.6663` CPI / `1.5008` IPC (`~2.119 DMIPS/MHz`)**
  on Dhrystone (up **10.2×** from the original `0.208 DMIPS/MHz` baseline;
  `134,268` cycles for 500 runs, `201,506` retired instructions).
- **Quad-core coherent SMP**: 4 × RV32IMA cores sharing unified memory via a
  round-robin crossbar with write-invalidate D-cache snoop coherency, locked
  `AMO*.W` read-modify-write, and race-free `LR.W`/`SC.W` reservation tracking.
- **Unified-memory APU**: CPU core dispatches programmable 32-bit compute shader
  kernels (`C[i] = A[i] * B[i] + 10` FMA tested) to the 4-lane GPU over shared
  memory via MMIO (`0x0300_xxxx`).
- **OS / Linux-ready SoC (`rtl/birthday_soc_linux.sv`)**: RV32IMASU mode
  (`ENABLE_SUPERVISOR=1`, `misa = 0x4014_1101`) with dual `sv32_mmu` instances,
  CLINT (`MSIP`/`mtimecmp`/`mtime`), `birthday_plic`, and `ns16550a` UART
  (`birthday_uart16550`). Verified end-to-end with M→S `MRET`, 2-level PTW,
  `SFENCE.VMA`, delegated `scause=13` page fault, and `SRET`.

## Architecture (`speed1` branch)

### CPU core (`rtl/birthday_core.sv`)
- **ISA**: RV32I + RV32M + RV32A + **`Zba`/`Zbb`/`Zbs`** (`ENABLE_BITMANIP=1`) + Zicsr + Zifencei (`misa = 0x4000_1101`).
  - `FENCE` is a NOP; `FENCE.I` flushes the pipeline, BTB/RAS, and I-cache.
  - Parameterized `HART_ID` returned by `mhartid` (`0xF14`).
- **Pipeline**: **2-wide in-order superscalar** 5-stage (`IF`, `ID`, `EX`, `MEM`,
  `WB`) with dual-bank 64-bit fetch, 4-entry `ibuf` + **zero-cycle `IF→ID`
  bypass**, full forwarding (`MEM1 > MEM0 > WB1 > WB0 > regs`), acyclic
  `EX0↔EX1` cascade, slot-swapped `(ALU, MEM/BR/JAL/JALR)` pairing, dual
  `(MEM, MEM)` issue with zero-cycle Pipe 1 replay, load-use/`SC` stalls, and
  full `d_req_ready` backpressure support.
- **Branch prediction**: **512-entry direct-mapped BTB + 512-entry gshare
  2-bit PHT** (9-bit GHR) + **16-entry Return Address Stack (RAS)** with
  `EX→IF` call/ret bypass following RISC-V link-register rules (`x1`/`x5`).
- **RV32M (`rtl/birthday_muldiv.sv`)**: **1-cycle** signed 33×33 multiplier for
  `MUL*`; restoring divider with **leading-zero skip** and early exit for
  div-by-zero, signed overflow, and `|a| < |b|`.
- **CSRs, PMP, triggers & debug**: Machine-mode CSRs (`mstatus`, `misa`, `mie`, `mtvec`,
  `mscratch`, `mepc`, `mcause`, `mtval`, `mip`, `mcycle`/`h`, `minstret`/`h`,
  `mhartid`), **16-entry PMP** (`ENABLE_PMP=1`: `pmpcfg0..3`, `pmpaddr0..15`,
  `OFF`/`TOR`/`NA4`/`NAPOT`, `R`/`W`/`X` + `L` lock bit), **`Sdtrig` hardware
  triggers** (`ENABLE_TRIG=1`: `tselect`, `tdata1`, `tdata2`, `tinfo`), and
  **Debug Mode CSRs** (`ENABLE_DEBUG=1`: `dcsr`, `dpc`, `dscratch0`,
  `dscratch1`) wired to `rtl/birthday_dm.sv` (minimal RISC-V Debug Module 0.13
  DMI interface with halt/resume, single-step, `ebreak`-to-debug, and abstract
  GPR/CSR access). Misaligned accesses trap cleanly.

### Memory & caches (`rtl/direct_mapped_cache.sv`, `rtl/shared_cache.sv`, `rtl/birthday_xbar.sv`)
- Separate **4 KiB** (1024 × 32-bit) BRAM-inferred direct-mapped L1 I/D caches
  with even/odd word banks and 1-cycle back-to-back read hits.
- **D-cache (`DUAL_RW`)**: Dual-issue RAM loads/stores (`(L,L)`, `(S,S)`, `(L,S)`,
  `(S,L)`) with a mirrored dual-read copy for conflict-free `(L,L)` pairs,
  write-through **16-entry posted write FIFO** (`addr[31:28] == 4'h0`),
  synchronous drain before read misses/MMIO/atomics, bypass support
  (`LR`/`SC`/`AMO` and GPU MMIO `0x0300_xxxx`), and **snoop invalidation**.
- **I-cache (`DUAL_RD`)**: Read-only 64-bit dual-word fetch (`addr`, `addr+4`)
  with **sequential next-line prefetch** (aborts on `invalidate`/`FENCE.I`).
- **L2 & L3 / APU-LLC (`shared_cache`)**: 2-way set-associative BRAM caches with
  LRU replacement — write-through **L2** for the CPU cluster and write-back
  shared **L3/APU-LLC** unifying CPU and GPU traffic.
- **Crossbar (`birthday_xbar`)**: Parameterized N-to-1 round-robin arbiter with
  write-invalidate snoop broadcast, atomic bus lock (`m_req_lock`), and
  serialized `LR.W`/`SC.W` reservation tracking.

### GPU & APU (`rtl/birthday_gpu.sv`, `rtl/birthday_apu.sv`)
- **Parameterized 4/8-lane SIMT/SIMD compute GPU** (inspired by `tiny-gpu`;
  original synthesizable RTL):
  - `NUM_LANES` × 8 × 32-bit vector registers (`r5–r7` preloaded with kernel
    args) + **256-word on-chip shared scratchpad (`smem`)**.
  - Shader ISA: `NOP`, `MOVI`, `ADD`, `SUB`, `MUL`, `FMA`, `AND`, `OR`, `XOR`,
    `SHL`, `SHR`, `LD`, `ST`, `TID`, `RET`, plus extended `0xE` ops:
    `BRA`/`BEQ`/`BNE`/`BLT`, `SLT`, `SLD`/`SST`, `BAR`, `ADDI`, `SEL`, `STX`
    (scatter store for framebuffer rendering).
  - Dispatches multi-warp kernels from unified shared memory and raises
    `irq_done` on completion.
- **`birthday_apu`**: Integrates `birthday_multicore` (4 cores), `birthday_gpu`
  (4 lanes), `birthday_clk_ctrl`, and a top-level unified-memory crossbar.
  - Note: No external GPU repository is vendored; the `0x0300_xxxx` MMIO +
    `mem_req_*` interface makes it straightforward to swap in an external
    open-source GPU (e.g., `tiny-gpu`, `Vortex`, or `MIAOW`).

### Memory map
| Range | Target | Notes |
|---|---|---|
| `0x0000_xxxx` | Unified RAM | Cacheable, posted stores & prefetch enabled |
| `0x0010_0000`–`03FF` | Per-core TCM | Private **1 KiB TCM** per CPU core (`birthday_tcm`, zero xbar/cache traffic) |
| `0x0200_4000` / `4004` | `mtimecmp` | 64-bit CLINT-style timer compare (lo/hi) |
| `0x0200_BFF8` / `BFFC` | `mtime` | 64-bit CLINT-style timer counter (lo/hi) |
| `0x0200_C000` | `UART_TX` | Write byte pulses `uart_tx_valid`/`uart_tx_data` |
| `0x0200_C004` | `BOOST_CTRL` | Bit 0 R/W `boost_en`, bit 1 RO `boost_active` |
| `0x0300_0000`–`0014` | GPU MMIO | `CTRL`, `PC`, `THREADS`, `ARG0–2` (per-CU **1 KiB TCM** via `SLD`/`SST`) |
| `0x0400_0000`–`0034` | NPU MMIO | `CTRL`, `CFG`, `A/B/C/BIAS`, `M/N/K`, `RESULT`, `CYCLES`, `MACS`, cache telemetry |
| `0x0400_1000`–`13FF` | NPU TCM | Private **1 KiB TCM** inside `birthday_npu` (CPU preload + zero-miss compute) |

### Standalone expansion modules
- `rtl/sv32_mmu.sv` — Sv32 2-level page-table walker + 16-entry TLB + `SFENCE.VMA`.
- `rtl/rv32c_expand.sv` — Q0/Q1/Q2 16→32-bit RV32C instruction decompressor
  (kept standalone so `rv32mi-p-ma_fetch` continues to trap on `PC[1:0] != 0`).
- `rtl/birthday_clk_ctrl.sv` — Glitch-free 2:1 clock mux (`500 MHz ↔ 875 MHz`).

## Repository structure

```text
rtl/
  birthday_core.sv        2-wide RV32IMA pipeline (512-entry BTB/PHT, 16-entry RAS)
  birthday_muldiv.sv      1-cycle MUL* + leading-zero-skip DIV/REM
  direct_mapped_cache.sv  4 KiB BRAM L1 cache (DUAL_RD/DUAL_RW, 16-entry WB FIFO)
  shared_cache.sv         2-way set-associative BRAM L2/L3 cache (LRU, WT/WB)
  birthday_soc.sv         Single core + caches + timer + UART + BOOST_CTRL
  birthday_xbar.sv        N-to-1 round-robin xbar + snoop + lock + LR/SC
  birthday_multicore.sv   Quad-core coherent SMP cluster
  birthday_gpu.sv         4/8-lane SIMT/SIMD compute GPU core
  birthday_npu.sv         INT8/UINT8/INT16/FP16/BF16 edge NPU accelerator
  birthday_apu.sv         Unified-memory APU (4-core CPU + L2 + L3/LLC + GPU + NPU)
  birthday_dm.sv          Minimal RISC-V Debug Module 0.13 (DMI)
  birthday_tcm.sv         Reusable 1 KiB (256x32) Tightly Coupled Memory (CPU/NPU)
  birthday_rvc_fetch.sv   RV32C halfword-aligning fetch front-end (wraps rvc_fetch_shim)
  birthday_loop_buf.sv    8-entry (32-byte) standalone loop stream buffer
  birthday_clk_ctrl.sv    Glitch-free base/boost clock mux
  sv32_mmu.sv             Sv32 2-level MMU + 16-entry TLB
  rv32c_expand.sv         RV32C 16->32-bit decompressor
tb/
  tb_smoke.sv, tb_traps.sv, tb_rv32i_a.sv, tb_rv32i_b.sv,
  tb_irq.sv, tb_m.sv, tb_bus.sv, tb_csr.sv, rv32i_cov.sv
  tb_xbar.sv, tb_multicore.sv, tb_multicore_amo.sv, tb_multicore_stress.sv
  tb_clk_ctrl.sv, tb_soc_periph.sv, tb_sv32_mmu.sv, tb_rv32c.sv, tb_apu.sv
  tb_riscv_tests.sv, tb_dhrystone.sv, birthday_sva.sv
tools/
  asm.py, run_riscv_tests.py, linker scripts
docs/
  ENGINEERING_SPEC.md, ASIC_READINESS_CHECKLIST.md
```

## Verification & benchmarks

| Suite | Result | Notes |
|---|---|---|
| Directed core suite (`run_tests.bat`) | **8 / 8 PASS** | `smoke`, `traps`, `rv32i_a`, `rv32i_b`, `irq`, `m`, `bus`, `csr` |
| Official `riscv-tests` (`tools/run_riscv_tests.py`) | **64 / 67 PASS** | All mandatory tests pass; 3 failures are optional `breakpoint` (Sdtrig), `pmpaddr` (PMP), and `ma_data` (hardware misaligned) |
| `tb_dhrystone.sv` | **PASS** | `134,268` cycles, **`cpi = 0.6663`**, **`ipc = 1.5008`**, **`~2.119 DMIPS/MHz`** (`0` store stalls, `208` D-load stalls) |
| `tb_linux_soc.sv` | **PASS** | RV32IMASU (`misa=0x40141101`), PLIC claim=2, Sv32 2-level PTW, `scause=13`+`SRET`, `ns16550a` `"LNX"` |
| `tb_gpu_gfx.sv` | **PASS** | 8 lanes, 256-thread 16×16 shader (`SST/SLD/BAR/SEL/ADDI/BNE/STX`, `3,329` cycles, `gpu_checker.ppm`) |
| `tb_rvc_shim.sv` | **PASS** | 5 checks (aligned, high-half, word-straddle, illegal) |
| `tb_multicore.sv` / `tb_multicore_amo.sv` | **PASS** | 4-core SMP (`377` cycles), `AMOADD=40/40`, `LR`/`SC` spinlock `20/20`, snoop coherency |
| `tb_multicore_stress.sv` | **PASS** | Randomized 1–4 cycle latency + random backpressure + SVA + `x0 == 0` (`2,504` cycles) |
| `tb_npu.sv` | **PASS** | 8 tests: INT8 GEMM+bias+ReLU, UINT8 DOT, INT16 DOT, FP16 DOT (`15.0`), BF16 DOT (`2.0`), REQUANT, MAX, LeakyReLU |
| `tb_apu_npu.sv` | **PASS** | 4-core CPU + L2 + L3/LLC + GPU + NPU INT8 `dp4a` = `30`, UART `"NPU"` |
| `tb_apu.sv` / `tb_apu_stress.sv` | **PASS** | 4-core + L2 + L3/LLC + GPU (`514` cycles); stress: `AMO=15/15`, `FMA=8/8`, UART `"APU"` |
| `tb_soc_periph.sv` | **PASS** | Software `BOOST_CTRL` switch (`500 → 875 MHz`) + UART `"OK"` + SVA (`53` cycles) |
| `tb_clk_ctrl.sv` | **PASS** | Glitch-free `500.00 → 875.66 MHz` (`1.751×`) |
| `tb_sv32_mmu.sv` | **PASS** | 4 KiB PTW, 4 MiB superpage, TLB hit/fault, `SUM`, `SFENCE.VMA` |
| `tb_rv32c.sv` | **PASS** | 21 compressed + illegal + passthrough checks |
| Yosys synthesis (`birthday_soc`) | **PASS** | `4 $mem_v2` (BRAM arrays), `1 $mul` |

### Quick commands (Icarus Verilog)

```sh
# Full APU (4-core CPU + 4-lane GPU + clock mux)
iverilog -g2012 -s tb_apu -o simv_apu.out \
  rtl/birthday_clk_ctrl.sv rtl/direct_mapped_cache.sv rtl/birthday_muldiv.sv \
  rtl/birthday_core.sv rtl/birthday_soc.sv rtl/birthday_xbar.sv \
  rtl/birthday_multicore.sv rtl/birthday_gpu.sv rtl/birthday_apu.sv tb/tb_apu.sv
vvp simv_apu.out

# Sv32 MMU
iverilog -g2012 -Wall -s tb_sv32_mmu -o simv_mmu.out rtl/sv32_mmu.sv tb/tb_sv32_mmu.sv
vvp simv_mmu.out

# 4-core randomized stress test with SVA monitor
iverilog -g2012 -s tb_multicore_stress -o simv_stress.out \
  rtl/direct_mapped_cache.sv rtl/birthday_muldiv.sv rtl/birthday_core.sv \
  rtl/birthday_soc.sv rtl/birthday_xbar.sv rtl/birthday_multicore.sv \
  tb/birthday_sva.sv tb/tb_multicore_stress.sv
vvp simv_stress.out
```

## ASIC / signoff note

This RTL is verified in simulation and elaborated in Yosys, but has **not**
been taped out or closed with foundry STA. Before silicon:
- Replace behavioral/BRAM-inferred cache arrays with characterized SRAM macros.
- Replace the behavioral clock mux in `birthday_clk_ctrl` with foundry ICG/mux
  cells and supply the 875 MHz boost clock from an external PLL/MMCM.
- Recreate SDC constraints for your chosen process node, run multi-corner STA,
  CDC/RDC, DFT/scan/ATPG, DRC/LVS, and IR-drop signoff.
- Integrate `sv32_mmu.sv` with S/U-mode CSRs (`satp`, `sstatus`, `stvec`, `sepc`,
  `scause`, `stval`, `medeleg`, `mideleg`, `SRET`, `SFENCE.VMA`) if full OS /
  Linux boot is required.
