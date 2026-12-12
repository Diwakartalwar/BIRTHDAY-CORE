# BIRTHDAY-CORE

A synthesizable, ASIC-oriented RV32I processor baseline with separate instruction
and data caches. This is a functional RTL foundation, not a tape-out-qualified
CPU. The 700 MHz figure is a design target to be proven against a selected
standard-cell library and process corner; it is not a guaranteed frequency.

## Current architecture

- RV32I integer ISA subset: integer register-register and immediate ALU ops,
  branches, JAL/JALR, LUI/AUIPC, byte/halfword/word loads and stores.
- 32 x 32-bit architectural registers; x0 is hardwired to zero.
- In-order, single-issue, multi-cycle FSM core (not a 5-stage pipeline).
- Separate direct-mapped 1 KiB instruction and data caches (256 x 32-bit words,
  4-byte line, write-through data cache, no write allocate on store miss).
- Simple word-oriented external memory handshake. Byte enables support stores.
- Misaligned data accesses and unsupported instructions raise `trap`.
- FENCE is treated as a no-op. ECALL/EBREAK raise `trap`.
- No MMU, virtual memory, privilege modes, interrupts, atomics, compressed ISA,
  floating point, debug module, or coherent DMA.

## Repository

- `rtl/birthday_core.sv`: RV32I core FSM.
- `rtl/direct_mapped_cache.sv`: parameterized direct-mapped cache.
- `rtl/birthday_soc.sv`: core + independent I/D caches + external memory ports.
- `tb/tb_smoke.sv`: small smoke testbench and memory model.
- `constraints/clock.sdc`: illustrative 700 MHz clock constraint.
- `docs/ENGINEERING_SPEC.md`: design specification and implementation plan.

## Build / simulate

With Icarus Verilog installed:

```sh
iverilog -g2012 -s tb_smoke -o simv \
  rtl/direct_mapped_cache.sv rtl/birthday_core.sv rtl/birthday_soc.sv tb/tb_smoke.sv
vvp simv
```

The testbench is a smoke test, not a complete ISA compliance suite.

## Memory interface contract

Each cache exposes:
- CPU side: `req_valid`, `req_ready`, `req_write`, `req_addr`, `req_wdata`,
  `req_wstrb`, `resp_valid`, `resp_rdata`.
- Backing-memory side: `mem_req_valid`, `mem_req_ready`, `mem_req_write`,
  `mem_req_addr`, `mem_req_wdata`, `mem_req_wstrb`, `mem_resp_valid`,
  `mem_resp_rdata`.

A request is accepted on `req_valid && req_ready`. The cache later pulses
`resp_valid`. The backing memory accepts on `mem_req_valid && mem_req_ready`
and returns a response on `mem_resp_valid`. The SoC keeps instruction and data
memory ports separate; an integration may arbitrate them onto a shared SRAM/AXI
fabric, but that arbitration is outside this baseline.

## Important ASIC note

A 700 MHz target means a 1.4286 ns clock period before clock uncertainty,
setup time, clock-to-Q, routing, and on-chip variation. This RTL has not been
synthesized, formally verified, placed, routed, or characterized. The cache
arrays are behavioral flop arrays; replace them with foundry SRAM macros or
qualified memory compiler instances for a real ASIC. Expect architecture,
floorplanning, buffering, and timing changes after STA.
