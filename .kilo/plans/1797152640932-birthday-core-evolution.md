# Plan: BIRTHDAY-CORE Evolution to High-Performance Multi-Core

## Goal
Evolve the existing single-issue RV32I baseline into a 7-stage pipelined, multi-core (up to 8) processor with L1/L2/L3 cache hierarchy (total ≤ 1 MB) targeting 1 GHz and ≥ 0.85 DMIPS/MHz, competitive with ARM Cortex-M5-class cores.

## Current Baseline
- Single-issue in-order RV32I, multi-cycle FSM, 3-stage interlock.
- Separate 4 KiB (1024-line) direct-mapped L1 I/D caches (README says 1 KiB — doc mismatch).
- No L2/L3, no multi-core, no coherency.
- 100 MHz SDC (README claims 700 MHz aspirational).
- No synthesis/STA characterization.

## Target Architecture Decisions

### 1. Pipeline (7-stage)
Stages: IF1, IF2, ID, EX1, EX2, MEM, WB.
- Split IF into two stages for 1 GHz timing (cache tag lookup in IF1, data in IF2).
- Split EX into EX1 (ALU/branch) and EX2 (mul/div result / address gen) to break critical path.
- MEM: data cache access + load align.
- WB: register writeback.
- Hazard units: full forwarding (EX→EX, MEM→EX, WB→EX), load-use stall, branch mispredict flush (predict-not-taken or simple BHT).
- Branch prediction: 2-bit saturating counters, 256-entry BHT, target buffer for JAL/JALR.

### 2. Cache Hierarchy (total ≤ 1 MB across L1+L2+L3)
Per-core L1:
- I-cache: 16 KiB, 4-way set-associative, 32-byte line.
- D-cache: 16 KiB, 4-way, write-back, write-allocate, 32-byte line.
- L1 total per core: 32 KiB.
L2 (shared per cluster of 4 cores): 256 KiB, 8-way, inclusive, 64-byte line.
L3 (shared system): 512 KiB, 16-way, inclusive, 64-byte line.
- 8 cores → 8×32 + 2×256 + 512 = 256 + 512 + 512 = 1280 KiB > 1 MB.
- Adjust: L2 128 KiB per cluster (2 clusters) = 256 KiB; L3 256 KiB. Total = 8×32 + 256 + 256 = 512 KiB. Under 1 MB. Or scale L3 to 512 with L2 64 each: 256 + 128 + 512 = 896 KiB. Final sizing TBD by STA/area.
- Coherency: MESI directory-based or snoop-based between L1s; L2 is point of coherence.

### 3. Multi-Core (up to 8)
- Homogeneous cores, RV32I + M extension (mul/div) + CSR.
- Shared L2/L3 and memory controller.
- Interconnect: crossbar or ring; evaluate area vs timing.
- Each core has private L1; no SMT.

### 4. Frequency (1 GHz)
- 1 ns period. Requires:
  - Split critical paths (IF cache, EX ALU, MEM).
  - Registered outputs on all memory arrays.
  - Clock gating on idle units.
  - Synthesis + STA against target library; tune microarchitecture iteratively.

### 5. DMIPS/MHz Target (≥ 0.85)
- Baseline RV32I without pipeline ≈ 0.3–0.5 DMIPS/MHz.
- 7-stage pipeline + branch prediction + mul/div → target 0.85+.
- Key levers: branch prediction accuracy, load-use stall reduction (forwarding), mul/div latency (move to dedicated unit, possibly 3-cycle).
- Validate with Dhrystone (already have `tb_dhrystone.sv` + `dhrystone_link.ld`).

## Implementation Phases

### Phase A — Pipeline Refactor (single core)
1. Split `birthday_core.sv` into stage modules: `if_stage`, `id_stage`, `ex_stage`, `mem_stage`, `wb_stage` + hazard unit.
2. Add forwarding and stall/flush logic.
3. Add 2-bit branch predictor.
4. Keep M extension (reuse `birthday_muldiv`, wrap for EX2).
5. Update testbenches to new interface.

### Phase B — Cache Hierarchy
1. Convert L1 to set-associative (4-way) with LRU/PLRU.
2. Add write-back + write-allocate D-cache.
3. Implement L2 cache module (shared, inclusive).
4. Implement L3 cache module.
5. Add cache coherency protocol (MESI) for multi-core readiness.

### Phase C — Multi-Core Integration
1. Wrap single core+L1 into `core_tile`.
2. Instantiate N cores (parameterizable, max 8) sharing L2/L3.
3. Add interconnect + arbitration.
4. Add per-core interrupt routing.

### Phase D — Timing Closure @ 1 GHz
1. Synthesize with target library; run STA.
2. Iterate: pipeline splits, register insertion, critical path fixes.
3. Clock gating.
4. Power/area report.

### Phase E — Performance Validation
1. Run Dhrystone, compute DMIPS/MHz.
2. Run RISC-V compliance tests (`tb_riscv_tests.sv`).
3. Compare against ARM Cortex-M5 reference (public Dhrystone numbers).

## Risks & Unknowns
- 1 GHz on a 7-stage RV32I is aggressive; may require 9–10 stages or deeper. Plan includes fallback to add stages.
- Coherency complexity; may descope to 2–4 cores first.
- Area budget: 8 cores + 3-level cache may exceed target die; size caches per Phase B budget.
- No foundry library in repo; STA cannot be run here. Need external toolchain.

## Out of Scope (this plan)
- Out-of-order execution, superscalar issue.
- Floating point, atomics, privilege beyond M-mode.
- Linux/OS support.

## Validation Plan
- Unit: each stage module with directed tests.
- Integration: full SoC simulation with existing testbenches.
- Performance: Dhrystone ≥ 0.85 DMIPS/MHz.
- Compliance: RISC-V ISA tests pass.
- Timing: STA report showing 1 GHz closure (external).

## Open Questions
1. Target process node / library? (affects 1 GHz feasibility)(180nm scl mohali)
2. Coherency protocol preference: MESI vs MOESI?(moesi)
3. Memory interface: keep simple word handshake or move to AXI?(simple word handshake)
4. Max core count default for first tape-out: 4 or 8?(4)
Recommended: start with 4 cores, scale to 8 after timing closure.
