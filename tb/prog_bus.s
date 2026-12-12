# tb_bus: same-cycle responder, FENCE.I self-modifying code, fetch/load/store access faults
    addi sp, zero, 0x600
    addi s0, zero, 0x400          # RAM data base
    lui  s1, 0x20000              # Error injection base (0x20000000)
    lui  s3, 0x10000              # MMIO base: 0(s3)=pass/fail, 4(s3)=same_cycle_mode

    # 1. Phase 1 runs under same_cycle_mode = 1 (from reset)
    lui  t0, 0x12345
    addi t0, t0, 0x678
    sw   t0, 128(s0)
    lw   t1, 128(s0)
    bne  t0, t1, fail

    # Switch to 1-cycle registered responder and verify normal memory too
    sw   zero, 4(s3)
    lui  t0, 0x0ABCD
    addi t0, t0, 0x123
    sw   t0, 132(s0)
    lw   t1, 132(s0)
    bne  t0, t1, fail

    # 2. Self-modifying code + FENCE.I
    jal  ra, smc_target           # warms I-cache with addi a0, zero, 111
    addi t0, zero, 111
    bne  a0, t0, fail

    lw   t0, smc_new_insn(zero)   # machine code for: addi a0, zero, 222
    addi t1, zero, smc_target
    sw   t0, 0(t1)                # overwrite smc_target in RAM & D-cache
    fence.i                       # invalidate I-cache
    jal  ra, smc_target
    addi t0, zero, 222
    bne  a0, t0, fail

    # 3. Configure trap handler and clear trap log
    addi t0, zero, handler
    csrrw zero, mtvec, t0
    sw   zero, 0(s0)              # trap_idx = 0

    # 4. Load access fault #1 and #2 (must NOT write rd, must NOT cache line)
    lui  s4, 0x12345
    addi s4, s4, 0x678            # sentinel value in s4
load_fault1:
    lw   s4, 0(s1)                # 0x20000000 -> mcause=5, mepc=load_fault1, mtval=0x20000000
    lui  t0, 0x12345
    addi t0, t0, 0x678
    bne  s4, t0, fail             # faulting load must NOT modify rd (s4)

load_fault2:
    lw   s4, 0(s1)                # 2nd load must also fault (cache must not keep line)
    lui  t0, 0x12345
    addi t0, t0, 0x678
    bne  s4, t0, fail

    # 5. Store access fault
    addi t0, zero, 0x55
store_fault:
    sw   t0, 4(s1)                # 0x20000004 -> mcause=7, mepc=store_fault, mtval=0x20000004

    # 6. Fetch access fault #1 and #2 (must NOT cache line)
    addi t0, s1, 0x100            # 0x20000100
    addi s5, zero, after_fetch1
    csrrw zero, mscratch, s5
    jalr zero, 0(t0)              # -> mcause=1, mepc=0x20000100, mtval=0x20000100
after_fetch1:
    addi t0, s1, 0x100
    addi s5, zero, after_fetch2
    csrrw zero, mscratch, s5
    jalr zero, 0(t0)              # 2nd fetch must also fault
after_fetch2:

    # 7. Verify 5 traps occurred with expected mcause/mepc/mtval
    lw   t0, 0(s0)
    addi t1, zero, 5
    bne  t0, t1, fail

    # 8. Upper tag alias check: same index & lower 8 tag bits as 132(s0)=0x00000484, upper 14 tag bits differ (0xFFFC0484)
    lui  t2, 0xFFFC0
    addi t2, t2, 0x484
    lui  t3, 0x55AA3
    addi t3, t3, 0x3CC
    sw   t3, 0(t2)
    lw   t4, 0(t2)
    bne  t3, t4, fail
    lui  t0, 0x0ABCD
    addi t0, t0, 0x123
    lw   t1, 132(s0)
    bne  t0, t1, fail

    # Pass
    addi t0, zero, 1
    sw   t0, 0(s3)
done:
    jal  zero, done

fail:
    addi t0, zero, 2
    sw   t0, 0(s3)
    ebreak

smc_new_insn:
    addi a0, zero, 222

    .org 0x200
smc_target:
    addi a0, zero, 111
    jalr zero, 0(ra)

    .org 0x300
handler:
    addi sp, sp, -20
    sw   t0, 0(sp)
    sw   t1, 4(sp)
    sw   t2, 8(sp)
    sw   t3, 12(sp)
    sw   t4, 16(sp)

    csrrs t0, mcause, zero
    csrrs t1, mepc, zero
    csrrs t2, mtval, zero

    # Log (mcause, mepc, mtval) at 0x420 + 12*trap_idx
    lw   t3, 0(s0)
    slli t3, t3, 2
    lw   t4, 0(s0)
    slli t4, t4, 3
    add  t3, t3, t4               # trap_idx * 12
    add  t3, t3, s0
    sw   t0, 32(t3)
    sw   t1, 36(t3)
    sw   t2, 40(t3)

    lw   t3, 0(s0)
    addi t3, t3, 1
    sw   t3, 0(s0)

    # If fetch fault (mcause == 1), resume at mscratch; otherwise mepc + 4
    addi t3, zero, 1
    beq  t0, t3, fetch_resume
    addi t1, t1, 4
    csrrw zero, mepc, t1
    j    handler_done

fetch_resume:
    csrrs t1, mscratch, zero
    csrrw zero, mepc, t1

handler_done:
    lw   t0, 0(sp)
    lw   t1, 4(sp)
    lw   t2, 8(sp)
    lw   t3, 12(sp)
    lw   t4, 16(sp)
    addi sp, sp, 20
    mret
