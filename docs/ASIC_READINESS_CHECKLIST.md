# ASIC readiness checklist

This repository is **not** tape-out ready. Use this checklist to move from RTL
prototype to a signoff candidate.

- [ ] Fix and review all lint warnings (multiple tools).
- [ ] Run full RV32I directed tests and architectural tests.
- [ ] Add reference-model differential random testing.
- [ ] Add SVA for cache protocol and core state machine.
- [ ] Run formal checks on cache and control logic.
- [ ] Add machine-mode CSRs, trap cause/PC, reset vector configuration.
- [ ] Decide memory map, bus protocol, boot ROM, timer, UART and interrupt model.
- [ ] Replace behavioral arrays with characterized SRAM macros.
- [ ] Define process, voltage, temperature, RC corners and standard-cell library.
- [ ] Synthesize and inspect area, timing, power and inferred memories.
- [ ] Floorplan, place, CTS, route, extract parasitics, run multi-corner STA.
- [ ] Run CDC/RDC, reset-domain review, DFT/scan/ATPG.
- [ ] Complete DRC, LVS, antenna, IR-drop and electromigration signoff.
- [ ] Freeze source, constraints, tool versions and reproducible build scripts.
