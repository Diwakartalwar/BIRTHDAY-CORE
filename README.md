# BIRTHDAY-CORE / BIRTHDAY-APU

A synthesizable, coherent **quad-core RV32IMA (+ Zicsr / Zifencei) processor**
paired with a **4-lane SIMT/SIMD compute GPU**, a standalone **Sv32 MMU**, a
standalone **RV32C decompressor**, and a glitch-free **500 MHz / 875 MHz boost
clock controller**.

> **Target clocks**: **500 MHz base (`2.000 ns`)** / **875 MHz boost (`1.143 ns`, 1.75×)**.
> These are design targets to be proven via synthesis and multi-corner STA on a
> selected process library; they are not guaranteed frequencies.

## Highlights

- **Single-core performance**: **`1.3326` CPI (`~1.060 DMIPS/MHz`)** on Dhrystone
  (up **5.1×** from the original `0.208 DMIPS/MHz` baseline; `75.04%` of cycles
  retire useful instructions).
- **Quad-core coherent SMP**: 4 × RV32IMA cores sharing unified memory via a
  round-robin crossbar with write-invalidate D-cache snoop coherency, locked
  `AMO*.W` read-modify-write, and race-free `LR.W`/`SC.W` reservation tracking.
- **Unified-memory APU**: CPU core dispatches programmable 32-bit compute shader
  kernels (`C[i] = A[i] * B[i] + 10` FMA tested) to the 4-lane GPU over shared
  memory via MMIO (`0x0300_xxxx`).
- **OS / Virtual Memory ready**: Synthesizable `sv32_mmu` (2-level page-table
  walker, 16-entry TLB, 4 KiB pages + 4 MiB superpages, `SFENCE.VMA`, S/U
  permission checks). *(Standalone module — S/U CSR integration into
  `birthday_core` is the next step for full Linux boot.)*

## Architecture (`speed1` branch)

### CPU core (`rtl/birthday_core.sv`)
- **ISA**: RV32I + RV32M + RV32A + Zicsr + Zifencei (`misa = 0x4000_1101`).
  - `FENCE` is a NOP; `FENCE.I` flushes the pipeline, BTB/RAS, and I-cache.
  - Parameterized `HART_ID` returned by `mhartid` (`0xF14`).
- **Pipeline**: In-order 5-stage (`IF`, `ID`, `EX`, `MEM`, `WB`) with full
  forwarding, load-use/`SC` stalls, decoupled **2-entry IF skid FIFO** (breaks
  cross-cache `dcache.hit -> icache.ram_rd_en` critical path), and full
  `d_req_ready` backpressure support.
- **Branch prediction**: **64-entry 2-bit BHT + direct-mapped BTB** +
  **16-entry Return Address Stack (RAS)** following RISC-V link-register rules
  (`x1`/`x5`).
- **RV32M (`rtl/birthday_muldiv.sv`)**: **1-cycle** signed 33×33 multiplier for
  `MUL*`; restoring divider with **leading-zero skip** and early exit for
  div-by-zero, signed overflow, and `|a| < |b|`.
- **CSRs & traps**: Machine-mode CSRs (`mstatus`, `misa`, `mie`, `mtvec`,
  `mscratch`, `mepc`, `mcause`, `mtval`, `mip`, `mcycle`/`h`, `minstret`/`h`,
  `mhartid`). Misaligned accesses trap cleanly.

### Memory & caches (`rtl/direct_mapped_cache.sv`, `rtl/birthday_xbar.sv`)
- Separate **4 KiB** (1024 × 32-bit) BRAM-inferred direct-mapped L1 I/D caches
  with 1-cycle back-to-back read hits.
- **D-cache**: Write-through, **8-entry posted write FIFO** for RAM stores
  (`addr[31:28] == 4'h0`), synchronous drain before read misses/MMIO/atomics,
  bypass support (`LR`/`SC`/`AMO` and GPU MMIO `0x0300_xxxx`), and **snoop
  invalidation** port.
- **I-cache**: Read-only with **sequential next-line prefetch** (aborts on
  `invalidate`/`FENCE.I`).
- **Crossbar (`birthday_xbar`)**: Parameterized N-to-1 round-robin arbiter with
  write-invalidate snoop broadcast, atomic bus lock (`m_req_lock`), and
  serialized `LR.W`/`SC.W` reservation tracking.

### GPU & APU (`rtl/birthday_gpu.sv`, `rtl/birthday_apu.sv`)
- **4-lane SIMT/SIMD compute GPU** (inspired by `tiny-gpu`; original
  synthesizable RTL):
  - 4 lanes × 8 × 32-bit vector registers (`r5–r7` preloaded with kernel args).
  - Shader ISA: `NOP`, `MOVI`, `ADD`, `SUB`, `MUL`, `FMA`, `AND`, `OR`, `XOR`,
    `SHL`, `SHR`, `LD`, `ST`, `TID`, `RET`.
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
| `0x0200_4000` / `4004` | `mtimecmp` | 64-bit CLINT-style timer compare (lo/hi) |
| `0x0200_BFF8` / `BFFC` | `mtime` | 64-bit CLINT-style timer counter (lo/hi) |
| `0x0200_C000` | `UART_TX` | Write byte pulses `uart_tx_valid`/`uart_tx_data` |
| `0x0200_C004` | `BOOST_CTRL` | Bit 0 R/W `boost_en`, bit 1 RO `boost_active` |
| `0x0300_0000`–`0014` | GPU MMIO | `CTRL`, `PC`, `THREADS`, `ARG0`, `ARG1`, `ARG2` (uncached) |

### Standalone expansion modules
- `rtl/sv32_mmu.sv` — Sv32 2-level page-table walker + 16-entry TLB + `SFENCE.VMA`.
- `rtl/rv32c_expand.sv` — Q0/Q1/Q2 16→32-bit RV32C instruction decompressor
  (kept standalone so `rv32mi-p-ma_fetch` continues to trap on `PC[1:0] != 0`).
- `rtl/birthday_clk_ctrl.sv` — Glitch-free 2:1 clock mux (`500 MHz ↔ 875 MHz`).

## Repository structure

```text
rtl/
  birthday_core.sv        5-stage RV32IMA pipeline (BHT+BTB, 16-entry RAS)
  birthday_muldiv.sv      1-cycle MUL* + leading-zero-skip DIV/REM
  direct_mapped_cache.sv  4 KiB BRAM cache (8-entry WB FIFO, prefetch, snoop)
  birthday_soc.sv         Single core + caches + timer + UART + BOOST_CTRL
  birthday_xbar.sv        N-to-1 round-robin xbar + snoop + lock + LR/SC
  birthday_multicore.sv   Quad-core coherent SMP cluster
  birthday_gpu.sv         4-lane SIMT/SIMD compute GPU core
  birthday_apu.sv         Unified-memory APU (4-core CPU + 4-lane GPU + clk mux)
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
| `tb_dhrystone.sv` | **PASS** | `268,531` cycles, **`cpi = 1.3326`**, **`~1.060 DMIPS/MHz`** (I-cache `99.89%`, D-cache read `99.89%`) |
| `tb_multicore.sv` / `tb_multicore_amo.sv` | **PASS** | 4-core SMP, `AMOADD=40/40`, `LR`/`SC` spinlock `20/20`, snoop coherency |
| `tb_multicore_stress.sv` | **PASS** | Randomized 1–4 cycle latency + random backpressure + SVA + `x0 == 0` |
| `tb_apu.sv` | **PASS** | 4-core CPU + 4-lane GPU, 8-thread FMA shader kernel, UART `"APU"` |
| `tb_soc_periph.sv` | **PASS** | Software `BOOST_CTRL` switch (`500 → 875 MHz`) + UART `"OK"` + SVA |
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
