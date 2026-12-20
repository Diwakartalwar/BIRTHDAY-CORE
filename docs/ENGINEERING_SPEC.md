# BIRTHDAY-CORE Engineering Specification — Rev 0.2 (5-Stage Pipeline Baseline)

## 1. Product intent

BIRTHDAY-CORE is an open, compact 32-bit RISC-V microcontroller-class CPU
baseline intended to evolve toward an ASIC implementation after verification
and physical-design work. This revision reflects the current `speed1` branch
RTL: a 5-stage in-order RV32IM pipeline with machine-mode CSRs/interrupts, a
memory-mapped timer, and 4 KiB direct-mapped BRAM-inferred L1 caches.

## 2. Top-level attributes

| Attribute | Current baseline (`speed1`) |
|---|---|
| ISA | RV32IM + Zicsr + Zifencei (no C extension) |
| XLEN | 32 |
| Issue | Single issue, in order |
| Execution | 5-stage pipeline (`IF`, `ID`, `EX`, `MEM`, `WB`) |
| Register file | 32 x 32-bit, `x0` hardwired zero |
| MULDIV | Iterative 32-cycle RV32M unit (`birthday_muldiv`) |
| I-cache | 4 KiB (1024 x 32-bit), direct-mapped, 4-byte line, read-only, `invalidate` port |
| D-cache | 4 KiB (1024 x 32-bit), direct-mapped, 4-byte line, write-through, no write allocate |
| Cache timing | Synchronous-read/write arrays (`ram_style = "block"`), 1-cycle back-to-back read hits in `LOOKUP` |
| External memory | Separate I and D request/response ports |
| Built-in device | CLINT-style timer at `0x0200_xxxx` (`mtimecmp`, `mtime`) |
| Reset | Active-low asynchronous reset |
| Clock target | 500 MHz base (`2.000 ns`) / 875 MHz boost (`1.143 ns`, 1.75× via `birthday_clk_ctrl`), unproven by STA |
| RTL | SystemVerilog |
| Endianness | Little-endian |
| Alignment | Misaligned instruction targets and halfword/word data accesses trap |

## 3. Microarchitecture

### 3.1 Pipeline stages

1. **IF**: Issues instruction fetch requests to `u_icache`, increments `if_pc`,
   and manages an in-flight request skid buffer and poison flag
   (`if_req_poison_q`) so responses from flushed fetches are discarded.
2. **ID**: Decodes opcode/fields/immediates, performs register file read with
   WB bypass, detects load-use hazards, and enforces serializing drain for
   `SYSTEM` instructions and `FENCE.I`.
3. **EX**: Performs EX/MEM and WB forwarding, ALU execution, branch/jump
   target calculation and alignment checks, CSR decode/read/modify computation,
   `birthday_muldiv` launch/wait, and issues D-cache requests (`d_req_*`).
4. **MEM**: Single commit point. Waits for D-cache response on memory ops,
   aligns/extends load data, handles bus error traps, commits architectural
   register writes and `minstret`, and drives trap entry (`mepc`, `mcause`,
   `mtval`, `mstatus`).
5. **WB**: Holds committed writeback data for forwarding into `ID` and `EX`.

A small control FSM (`CTRL_RUN`, `CTRL_IRQ_DRAIN`, `CTRL_IRQ_WAIT`,
`CTRL_TRAP_ENTRY`) coordinates precise trap entry and interrupt draining.
Compatibility observability signals (`state`, `pc`, `instr`) are maintained
for testbenches and `tb/rv32i_cov.sv`.

### 3.2 Hazards, stalls, and flushes

- **Data forwarding**: `MEM -> EX` (non-load), `WB -> EX`, and `WB -> ID`.
  During multi-cycle `EX`/`MEM` stalls, forwarded operands are latched into
  `ex_rs1_val`/`ex_rs2_val` so they are not lost when `WB` clears.
- **Load-use stall**: 1-cycle bubble inserted in `EX` when `ID` consumes the
  destination register of a load in `EX`.
- **Serializing drain**: `SYSTEM` ops and `FENCE.I` stall in `ID` until `EX`,
  `MEM`, and `WB` are empty.
- **MULDIV stall**: `ex_md_busy` stalls `EX` until `birthday_muldiv` completes.
- **Redirects and flushes**: Taken branches, `JAL`/`JALR`, `FENCE.I`, `MRET`,
  CSR ops, traps, and interrupts flush younger stages and poison any
  outstanding I-cache fetch.

## 4. ISA, CSR, and interrupt coverage

### 4.1 Instructions

- **RV32I**: `LUI`, `AUIPC`, `JAL`, `JALR`, `BEQ`, `BNE`, `BLT`, `BGE`,
  `BLTU`, `BGEU`, `LB`, `LH`, `LW`, `LBU`, `LHU`, `SB`, `SH`, `SW`, `ADDI`,
  `SLTI`, `SLTIU`, `XORI`, `ORI`, `ANDI`, `SLLI`, `SRLI`, `SRAI`, `ADD`, `SUB`,
  `SLL`, `SLT`, `SLTU`, `XOR`, `SRL`, `SRA`, `OR`, `AND`.
- **RV32M**: `MUL`, `MULH`, `MULHSU`, `MULHU`, `DIV`, `DIVU`, `REM`, `REMU`.
- **Ordering**: `FENCE` (pipeline NOP), `FENCE.I` (flushes pipeline and asserts
  `icache_inv`).
- **System**: `ECALL`, `EBREAK`, `MRET`, `WFI`, `CSRRW`, `CSRRS`, `CSRRC`,
  `CSRRWI`, `CSRRSI`, `CSRRCI`.

### 4.2 Machine-mode CSRs

| Address | CSR | Notes |
|---|---|---|
| `0x300` | `mstatus` | Masked to `MIE`/`MPIE` (`0x0000_0088`) |
| `0x301` | `misa` | Read-only `0x4000_1100` (RV32IM) |
| `0x304` | `mie` | Masked to `MSIE`/`MTIE`/`MEIE` (`0x0000_0888`) |
| `0x305` | `mtvec` | Word-aligned direct-mode base |
| `0x340` | `mscratch` | Read/write |
| `0x341` | `mepc` | Word-aligned |
| `0x342` | `mcause` | Read/write |
| `0x343` | `mtval` | Read/write |
| `0x344` | `mip` | Read-only view of `irq_ext`, `irq_timer`, `irq_soft` |
| `0xB00`/`0xC00` | `mcycle` / `cycle` | Low 32 bits (`0xB00` writable) |
| `0xB80`/`0xC80` | `mcycleh` / `cycleh` | High 32 bits (`0xB80` writable) |
| `0xB02`/`0xC02` | `minstret` / `instret` | Low 32 bits (`0xB02` writable) |
| `0xB82`/`0xC82` | `minstreth` / `instreth` | High 32 bits (`0xB82` writable) |
| `0xF11`–`0xF13` | ID CSRs | Read-only `0x0000_0000` |
| `0xF14` | `mhartid` | Read-only `HART_ID` parameter (default `0`; `0..NUM_CORES-1` in `birthday_multicore`) |

### 4.3 Interrupts and memory-mapped timer

`birthday_soc` decodes `0x0200_xxxx` directly (bypassing `u_dcache`) for a
64-bit CLINT-style timer:
- `0x0200_4000` / `0x0200_4004`: `mtimecmp` (low / high)
- `0x0200_BFF8` / `0x0200_BFFC`: `mtime` (low / high)

`timer_irq = (mtime >= mtimecmp)` is ORed with external `irq_timer`. Priority
in `birthday_core` is external (`11`), software (`3`), timer (`7`).

## 5. Cache organization

Both `u_icache` and `u_dcache` instantiate `direct_mapped_cache #(.LINES(1024))`
(4 KiB each, 4-byte line):
- Byte offset: `addr[1:0]`
- Index: `addr[11:2]`
- Tag: `addr[31:12]`

Behavior:
- **Read hit**: Returns cached word in `LOOKUP` (`resp_valid` asserted with
  `req_ready`, allowing back-to-back 1-cycle read hits).
- **Read miss**: Transitions `LOOKUP -> MISS_SEND -> (MISS_WAIT) -> IDLE`,
  fills line on `!mem_resp_err`, returns word.
- **Store hit**: Updates selected bytes in `data_array` and writes through to
  backing memory (`STORE_SEND -> (STORE_WAIT) -> IDLE`).
- **Store miss**: Writes through without allocating. On `mem_resp_err`, the
  indexed valid bit is cleared.
- **Invalidate**: Asserting `invalidate` clears `valid_array`.

`data_array` and `tag_array` are synchronous-read/write without reset so synthesis
tools can infer block RAM; `valid_array` is a packed 1024-bit async-reset vector.

## 6. Verification and benchmarking

- **Directed suite (`run_tests.bat`)**: Self-tests `tools/asm.py`, assembles
  directed programs, and runs `tb_smoke`, `tb_traps`, `tb_rv32i_a`,
  `tb_rv32i_b`, `tb_irq`, `tb_m`, `tb_bus`, and `tb_csr` under Icarus Verilog
  with `tb/rv32i_cov.sv`.
- **Architectural tests (`tools/run_riscv_tests.py`)**: Builds and runs
  `rv32ui-p-*`, `rv32um-p-*`, and `rv32mi-p-*` from `third_party/riscv-tests`
  via `tb/tb_riscv_tests.sv`.
- **Dhrystone profiler (`tb/tb_dhrystone.sv`)**: Runs Dhrystone with a 256 KiB
  RAM, HTIF console output, I/D cache hit/miss counters, and mutually-exclusive
  cycle-cause attribution.

## 7. Known RTL issues and limitations

- **Mid-MULDIV IRQ fast-path double-commit**: If a valid `MEM` instruction
  commits on the same cycle an M-op finishes in `EX` with `irq_take` asserted,
  two non-blocking increments to `minstret_cnt` only add 1 instead of 2, and
  `wb_valid`/`wb_rd`/`wb_wdata` from `EX` overwrite those from `MEM`.
- **Cross-cache combinational path**: `u_dcache.hit -> d_resp_valid ->
  stall_mem -> stall_id -> stall_if -> i_req_valid -> u_icache.ram_rd_en`.
  Combined with the 1024-bit async-reset `valid_array` mux, this is a primary
  timing/area optimization target.
- **Over-serialization of CSR reads**: All `SYSTEM` instructions drain the
  entire pipeline, including read-only CSR reads (e.g., `mcycle`).
- **Missing features**: No MMU/virtual memory, U/S privilege modes, atomics,
  compressed ISA, floating point, debug module, L2/L3 caches, or multi-core
  coherency.
- **ASIC signoff**: Behavioral/BRAM-inferred arrays must be replaced with
  characterized foundry SRAM macros for tape-out. Multi-corner STA (to prove
  the 500 MHz base / 875 MHz boost targets), CDC/RDC, DFT, DRC, and LVS have
  not been run. `constraints/` has been removed pending selection of the final
  target library and process corner.

## 8. Multi-core & clock-switching modules

- **`rtl/birthday_xbar.sv`**: Parameterized N-to-1 round-robin arbiter
  (`NUM_MASTERS`) supporting decoupled `req_valid`/`req_ready` + `resp_valid`,
  same-cycle and multi-cycle responses, and `resp_err` routing.
- **`rtl/birthday_multicore.sv`**: Parameterized `NUM_CORES` (default `4`)
  cluster wiring each core's `imem` and `dmem` ports through `birthday_xbar`
  to a single unified backing-memory port, with unique `HART_ID` per core.
  (`d_req_ready` backpressure is implemented and verified.)
- **`rtl/birthday_clk_ctrl.sv`**: Glitch-free 2:1 clock mux switching between
  `clk_base` (500 MHz target) and `clk_boost` (875 MHz = 1.75× target) with a
  `boost_active` status signal. External PLL/MMCM generation and foundry ICG
  replacement are required for silicon.

## 8. Roadmap

- Rev 0.1 (complete): Functional multi-cycle RV32I FSM core and 1 KiB caches.
- Rev 0.2 (current): 5-stage RV32IM pipeline, Zicsr/Zifencei, M-mode traps and
  interrupts, CLINT-style timer, 4 KiB BRAM-inferred caches, `riscv-tests`, and
  Dhrystone cycle profiler.
- Rev 0.3 (planned): Fix `d_req_ready` backpressure and MULDIV IRQ fast-path,
  break cross-cache critical path, add SVA/formal checks, and replace cache
  arrays with SRAM wrappers.
- Rev 1.0+ (planned): See `.kilo/plans/1797152640932-birthday-core-evolution.md`
  for the longer-term multi-core and cache-hierarchy proposal (note: target
  frequency vs. process node still requires reconciliation).
