# BIRTHDAY-CORE Engineering Specification — Rev 0.3 (2-Wide Superscalar, Quad-Core APU & Linux-Ready SoC)

## 1. Product intent

BIRTHDAY-CORE is a synthesizable 32-bit RISC-V processor and APU platform
targeting **500 MHz base (`2.000 ns`) / 875 MHz boost (`1.143 ns`, 1.75×)**.
This revision reflects the current `speed1` branch RTL:
- **Core (`birthday_core`)**: 2-wide in-order superscalar RV32IMA (+ optional
  `S`/`U` Supervisor/User modes and `Sv32` MMU hooks).
- **Cluster & APU (`birthday_multicore`, `birthday_apu`)**: 4-core coherent SMP
  cluster + write-through L2 + write-back shared L3/APU-LLC + programmable
  `NUM_LANES`-wide SIMT/SIMD compute GPU (`birthday_gpu`).
- **Linux-ready SoC (`birthday_soc_linux`)**: RV32IMASU core + dual `sv32_mmu`
  instances + CLINT (`MSIP`, `mtimecmp`, `mtime`) + `birthday_plic` +
  `birthday_uart16550` (`ns16550a`).

## 2. Top-level attributes

| Attribute | Current baseline (`speed1`) |
|---|---|
| ISA | RV32IMA + `Zba`/`Zbb`/`Zbs` + Zicsr + Zifencei (`misa = 0x4000_1101`); RV32IMASU (`0x4014_1101`) when `ENABLE_SUPERVISOR=1` |
| Protection & Debug | **16-entry PMP** (`pmpcfg0..3`, `pmpaddr0..15`, `OFF`/`TOR`/`NA4`/`NAPOT`, `L` lock) + **`Sdtrig`** (`tselect`, `tdata1/2`, `tinfo`) + **`birthday_dm`** (Debug Module 0.13 DMI, `dcsr`/`dpc`/`dscratch0..1`) |
| XLEN | 32 |
| Issue | **2-wide in-order superscalar** (ALU+ALU, slot-swap ALU+MEM/BR/JAL/JALR, dual MEM+MEM with zero-cycle replay) |
| Execution | 5-stage pipeline (`IF`, `ID`, `EX`, `MEM`, `WB`) with 4-entry `ibuf` and **zero-cycle `IF→ID` bypass** |
| Branch prediction | **512-entry BTB + 512-entry gshare 2-bit PHT** (9-bit GHR) + **16-entry RAS** (with `EX→IF` call/ret bypass) |
| MULDIV | 1-cycle 33×33 signed `MUL*` + leading-zero-skip / early-exit `DIV`/`REM` (`birthday_muldiv`) |
| L1 I-cache | 4 KiB (1024 × 32-bit), even/odd banks, `DUAL_RD` 64-bit fetch, sequential next-line prefetch |
| L1 D-cache | 4 KiB (1024 × 32-bit), even/odd banks + mirrored `data_p1`/`tag_p1` dual-read copy, **16-entry posted write FIFO**, snoop invalidation |
| L2 / L3 caches | `shared_cache`: 2-way set-associative BRAM with LRU — WT L2 (CPU cluster), WB L3/APU-LLC (CPU + GPU) |
| GPU | `birthday_gpu`: parameterized `NUM_LANES` (4–8+ tested), 256-word shared scratchpad, FMA, uniform branches, barrier, scatter store |
| Clock target | 500 MHz base (`2.000 ns`) / 875 MHz boost (`1.143 ns`, 1.75× via `birthday_clk_ctrl`), unproven by STA |
| Performance | **Dhrystone: `134,268` cycles, `CPI = 0.6663`, `IPC = 1.5008`, `~2.119 DMIPS/MHz`** (500 runs, `201,506` retired insns) |
| Alignment | Misaligned fetch targets and halfword/word data accesses trap (`mcause = 0/4/6`) |

## 3. Memory maps

### 3.1 `birthday_soc` / `birthday_multicore` / `birthday_apu`
| Address range | Target |
|---|---|
| `0x0000_xxxx` | Unified RAM (cacheable, posted stores, prefetch, snoop-coherent) |
| `0x0200_4000` / `4004` | `mtimecmp` (low / high) |
| `0x0200_BFF8` / `BFFC` | `mtime` (low / high) |
| `0x0200_C000` | `UART_TX` |
| `0x0200_C004` | `BOOST_CTRL` (bit 0 RW `boost_en`, bit 1 RO `boost_active`) |
| `0x0300_0000`–`0014` | GPU MMIO (`CTRL`, `PC`, `THREADS`, `ARG0–2`, uncached) |
| `0x0400_0000`–`002C` | NPU MMIO (`birthday_npu`: INT8/UINT8/INT16/FP16/BF16, uncached) |

### 3.2 `birthday_soc_linux`
| Address range | Target |
|---|---|
| `0x0000_xxxx` | RAM (virtualized via dual `sv32_mmu` when `satp[31]=1` and `priv != M`) |
| `0x0200_0000` | CLINT `MSIP` (software interrupt) |
| `0x0200_4000` / `4004` | CLINT `mtimecmp` (low / high) |
| `0x0200_BFF8` / `BFFC` | CLINT `mtime` (low / high) |
| `0x0C00_0000`–`20_0004` | `birthday_plic` (8 sources, priority/pending/enable/threshold/claim-complete) |
| `0x1000_0000`–`001C` | `birthday_uart16550` (`ns16550a`, 8-byte RX FIFO, PLIC source 1) |

## 4. Verification summary
- Directed core suite: **8 / 8 PASS**
- Official `riscv-tests`: **67 / 67 PASS** (full `rv32ui`, `rv32um`, `rv32mi` including `ma_data`, `ma_addr`, `pmpaddr`, `breakpoint`, `ma_fetch`)
- `tb_pmp` / `tb_debug` / `tb_tcm` / `tb_rvc_core` / `tb_bitmanip` / `tb_loop_buf`: **all PASS**
- `tb_dhrystone`: **PASS (`134,268` cycles, `CPI=0.6663`, `IPC=1.5008`, `~2.119 DMIPS/MHz`)**
- `tb_linux_soc`: **PASS (`misa=0x40141101`, PLIC claim=2, Sv32 2-level PTW, `scause=13`+`SRET`, `ns16550a` `"LNX"`)**
- `tb_gpu_gfx`: **PASS (8 lanes, 256 threads 16×16 shader, `SST/SLD/BAR/SEL/ADDI/BNE/STX`)**
- `tb_rvc_shim`: **PASS (5 checks: aligned, high-half, straddle, illegal)**
- `tb_apu` / `tb_apu_stress`: **PASS (4-core + L2 + L3 + GPU, `AMO=15/15`, `FMA=8/8`, random latency/backpressure)**
- `tb_xbar`, `tb_multicore`, `tb_multicore_amo`, `tb_multicore_stress`, `tb_soc_periph`, `tb_sv32_mmu`, `tb_rv32c`, `tb_clk_ctrl`: **all PASS**

## 5. Signoff caveats
This RTL is simulation-verified and elaborated/synthesized in open-source tools
only. Foundry SRAM macros, ICG/clock-mux cells, PLL/MMCM, recreated SDC
constraints, multi-corner STA, CDC/RDC, DFT/ATPG, and DRC/LVS are required
before any silicon tape-out.
