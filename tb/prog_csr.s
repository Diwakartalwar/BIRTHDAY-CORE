# tb_csr: mvendorid/marchid/mimpid read-only=0 & write=illegal; minstret/minstreth/mcycle/mcycleh write inhibit
    addi sp, zero, 0x600
    addi s0, zero, 0x400          # RAM data base
    lui  s3, 0x10000              # MMIO pass/fail (0x10000000)

    addi t0, zero, handler
    csrrw zero, mtvec, t0
    sw   zero, 0(s0)              # trap_count = 0

    # 1. mvendorid, marchid, mimpid must read as 0 without trapping
    csrrs a0, mvendorid, zero
    bne  a0, zero, fail
    csrrs a1, marchid, zero
    bne  a1, zero, fail
    csrrs a2, mimpid, zero
    bne  a2, zero, fail
    lw   t0, 0(s0)
    bne  t0, zero, fail

    # 2. Writes to mvendorid, marchid, mimpid must raise illegal-instruction traps (mcause=2)
    addi t0, zero, 1
    csrrw zero, mvendorid, t0
    csrrs zero, marchid, t0
    csrrc zero, mimpid, t0
    lw   t0, 0(s0)
    addi t1, zero, 3
    bne  t0, t1, fail

    # 3. minstret low-half write must suppress auto-increment (even at 0xFFFFFFFF -> no carry to minstreth)
    csrrw zero, minstreth, zero
    addi t0, zero, -1
    csrrw zero, minstret, t0
    csrrw zero, minstret, zero
    csrrs a0, minstret, zero
    bne  a0, zero, fail
    csrrs a1, minstreth, zero
    bne  a1, zero, fail

    # 4. minstreth high-half write must suppress auto-increment (minstret stays 0xFFFFFFFF across csrw minstreth)
    addi t0, zero, -1
    csrrw zero, minstret, t0
    csrrw zero, minstreth, t0
    nop
    csrrs a0, minstret, zero
    bne  a0, zero, fail
    csrrs a1, minstreth, zero
    bne  a1, zero, fail

    # 5. mcycleh write must suppress auto-increment (2-pass loop warms I-cache so pass 2 hits)
    addi s2, zero, 2
mcycleh_loop:
    addi t0, zero, -5             # 0xFFFFFFFB: +4 cycles between csrrw mcycle and csrrw mcycleh -> 0xFFFFFFFF at EXEC
    csrrw zero, mcycle, t0
    csrrw zero, mcycleh, zero
    csrrs a0, mcycleh, zero
    addi s2, s2, -1
    bne  s2, zero, mcycleh_loop
    addi t1, zero, 1
    bne  a0, t1, fail

    # 6. mcycle low-half write must suppress auto-increment (no carry to mcycleh when mcycle == 0xFFFFFFFF)
    addi s2, zero, 2
mcycle_loop:
    csrrw zero, mcycleh, zero
    addi t0, zero, -5
    csrrw zero, mcycle, t0
    csrrw zero, mcycle, zero
    csrrs a0, mcycleh, zero
    addi s2, s2, -1
    bne  s2, zero, mcycle_loop
    bne  a0, zero, fail

    # Pass
    addi t0, zero, 1
    sw   t0, 0(s3)
done:
    jal  zero, done

fail:
    addi t0, zero, 2
    sw   t0, 0(s3)
    ebreak

    .org 0x200
handler:
    addi sp, sp, -12
    sw   t0, 0(sp)
    sw   t1, 4(sp)
    sw   t2, 8(sp)

    csrrs t0, mcause, zero
    addi t1, zero, 2
    bne  t0, t1, handler_fail

    lw   t0, 0(s0)
    addi t0, t0, 1
    sw   t0, 0(s0)

    csrrs t1, mepc, zero
    addi t1, t1, 4
    csrrw zero, mepc, t1

    lw   t0, 0(sp)
    lw   t1, 4(sp)
    lw   t2, 8(sp)
    addi sp, sp, 12
    mret

handler_fail:
    addi t0, zero, 3
    sw   t0, 0(s3)
    ebreak
