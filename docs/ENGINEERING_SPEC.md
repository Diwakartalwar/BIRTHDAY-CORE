# BIRTHDAY-CORE Engineering Specification — Rev 0.1

## 1. Product intent

BIRTHDAY-CORE is an open, compact 32-bit RISC-V microcontroller-class CPU
baseline intended to become an ASIC implementation after verification and
physical-design work. The first milestone prioritizes correctness, inspectable
RTL, and a clean integration boundary over peak throughput.

## 2. Top-level targets

| Attribute | Rev 0.1 target |
|---|---|
| ISA | RV32I integer base, no C extension |
| XLEN | 32 |
| Issue | Single issue, in order |
| Execution | Multi-cycle FSM |
| Register file | 32 x 32-bit, x0 hardwired zero |
| I-cache | 1 KiB, direct mapped, 4-byte line |
| D-cache | 1 KiB, direct mapped, 4-byte line, write-through |
| External memory | Separate I and D request/response ports |
| Reset | Active-low asynchronous reset |
| Clock target | 700 MHz (1.4286 ns period), unproven |
| RTL | SystemVerilog |
| Endianness | Little-endian |
| Alignment | Misaligned halfword/word accesses trap |

## 3. Microarchitecture

The core uses a finite-state machine:
1. `FETCH_REQ`: request instruction at PC.
2. `FETCH_WAIT`: wait for I-cache response.
3. `EXEC`: decode and execute one instruction; update PC or launch data access.
4. `MEM_REQ`: request load/store from D-cache.
5. `MEM_WAIT`: wait for D-cache completion; perform load writeback.
6. `HALT`: sticky trap state.

This design has no pipeline hazards because only one instruction is in flight.
Its throughput is lower than a pipelined implementation. This is deliberate for
the first correctness milestone. A later Rev 1.x can pipeline the core after
the cache protocol and ISA tests are stable.

## 4. ISA coverage

Implemented instruction families:
- LUI, AUIPC
- JAL, JALR
- BEQ, BNE, BLT, BGE, BLTU, BGEU
- LB, LH, LW, LBU, LHU
- SB, SH, SW
- ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI
- ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND
- FENCE as a no-op

ECALL, EBREAK, unsupported opcodes, and unsupported SYSTEM operations trap.
This is not a privileged architecture implementation and does not claim full
platform compliance.

## 5. Cache organization

Both caches are direct-mapped and contain 256 words (1 KiB total each).
Address mapping:
- byte offset: `addr[1:0]` (word accesses use all four bytes)
- index: `addr[9:2]`
- tag: `addr[31:10]`

The I-cache is read-only. The D-cache is write-through:
- Read hit: return cached word.
- Read miss: issue backing-memory read, fill line, return word.
- Store hit: update selected bytes in cache and forward write to memory.
- Store miss: forward write to memory without allocating a line.

The backing-memory response protocol is decoupled: request acceptance and
response may occur on different cycles. The SoC has separate I/D memory ports.
A real integration must define arbitration, ordering, reset contents, and
interaction with DMA or other bus masters.

## 6. Exceptions and limitations

`trap` is a sticky output and the core enters HALT. The current interface does
not yet expose a machine-readable `mcause`, `mepc`, or trap vector. No interrupt
controller, privilege levels, PMP, MMU, atomics, debug, performance counters,
or formal RISC-V compliance claim is included.

## 7. 700 MHz feasibility

700 MHz corresponds to 1.4286 ns. Feasibility cannot be established from RTL
alone. Required evidence:
- selected foundry process and standard-cell library,
- SRAM macro timing models,
- synthesis constraints and operating corners,
- post-placement and post-route STA,
- clock-tree synthesis and extracted parasitics,
- IR-drop, electromigration, DRC and LVS signoff.

The present FSM architecture is a functional baseline, not a frequency-optimized
microarchitecture. The asynchronous read behavior of the behavioral cache
arrays may map to flops/muxes and become a critical path. For ASIC use, infer or
instantiate foundry SRAMs with a defined synchronous latency and redesign the
cache controller accordingly.

## 8. Verification exit criteria before tape-out

1. Compile/lint with at least two independent SystemVerilog toolchains.
2. Directed tests for every implemented opcode and every load/store size.
3. Random instruction testing against a trusted RV32I reference model.
4. RISC-V architectural tests where applicable.
5. Assertions for cache request stability, response ordering, x0 invariance,
   legal state transitions, and no duplicate side effects.
6. Formal checks for control FSMs and cache protocol.
7. Gate-level simulation with timing models.
8. Synthesis, STA, CDC/reset review, DFT, scan insertion, ATPG, DRC/LVS.

## 9. Revision roadmap

- Rev 0.1: functional FSM core, separate direct-mapped caches, smoke test.
- Rev 0.2: full directed ISA regression, assertions, formal protocol checks.
- Rev 0.3: SRAM macro wrappers, bus adaptation, machine trap CSRs.
- Rev 0.4: synthesis/PPA baseline and timing optimization.
- Rev 1.0: pipelined implementation only after reference-model equivalence.
- Rev 2.0: physical-design and signoff candidate for a named process.
