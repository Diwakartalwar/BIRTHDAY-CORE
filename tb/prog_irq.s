# tb_irq: Interrupts (timer, software, external), MIE gating, priority, and CLINT timer bypass
    addi sp, zero, 0x600
    addi s0, zero, 0x400          # RAM data base
    lui  s1, 0x02004              # mtimecmp base (0x02004000)
    lui  s2, 0x0200C
    addi s2, s2, -8               # mtime base (0x0200BFF8)
    lui  s3, 0x10000              # MMIO pass/fail (0x10000000) and irq stim (0x10000004/8)

    # Set mtvec = handler
    addi t0, zero, handler
    csrrw zero, mtvec, t0

    # Clear counters in RAM
    sw   zero, 0(s0)              # timer_count
    sw   zero, 4(s0)              # soft_count
    sw   zero, 8(s0)              # ext_count
    sw   zero, 16(s0)             # cause_log_idx

    # 1. Verify mtime advances (device registers must bypass D-cache)
    lw   t0, 0(s2)
    lw   t1, 0(s2)
    bltu t0, t1, mtime_ok
    j    fail
mtime_ok:
    lw   t2, 4(s2)
    bne  t2, zero, fail

    # 2. Verify byte/halfword strobes on mtimecmp_lo (0x02004000) while mtimecmp_hi stays all-1s
    lui  t0, 0x11223
    addi t0, t0, 0x344            # 0x11223344
    sw   t0, 0(s1)
    addi t0, zero, 0xAA
    sb   t0, 1(s1)                # 0x1122AA44
    lui  t0, 0x0000C
    addi t0, t0, -1076            # 0x0000BBCC
    sh   t0, 2(s1)                # 0xBBCCAA44
    lw   t1, 0(s1)
    lui  t2, 0xBBCCB
    addi t2, t2, -1468            # 0xBBCCAA44
    bne  t1, t2, fail

    # 3. Verify interrupts do NOT fire when mstatus.MIE = 0
    csrrci zero, mstatus, 8       # MIE = 0
    addi t0, zero, 0x444
    slli t0, t0, 1                # 0x888 (MEIE | MTIE | MSIE)
    csrrw zero, mie, t0
    addi t0, zero, 1
    sw   t0, 0(s1)                # mtimecmp_lo = 1
    sw   zero, 4(s1)              # mtimecmp_hi = 0 -> irq_timer = 1 now
    addi t0, zero, 6              # drive irq_ext=1, irq_soft=1
    sw   t0, 4(s3)
    csrrs t1, mip, zero
    addi t0, zero, 0x444
    slli t0, t0, 1                # 0x888
    and  t1, t1, t0
    bne  t1, t0, fail             # mip must reflect all 3 pending inputs

    addi t0, zero, 16
mie_off_loop:
    addi t0, t0, -1
    bne  t0, zero, mie_off_loop
    lw   t1, 16(s0)
    bne  t1, zero, fail           # no interrupt may have fired with MIE=0

    # 4. Enable MIE with all 3 pending: external (11) > software (3) > timer (7)
    #    Also count 8 addi instructions to prove mepc=pc (not pc+4) across interrupt entry/mret
    addi s4, zero, 0
    csrrsi zero, mstatus, 8       # MIE = 1 -> ext, then soft, then timer fire immediately
    addi s4, s4, 1
    addi s4, s4, 1
    addi s4, s4, 1
    addi s4, s4, 1
    addi s4, s4, 1
    addi s4, s4, 1
    addi s4, s4, 1
    addi s4, s4, 1
    addi t0, zero, 8
    bne  s4, t0, fail

    lw   t0, 16(s0)
    addi t1, zero, 3
    bne  t0, t1, fail
    lw   t0, 8(s0)                # ext_count == 1
    addi t1, zero, 1
    bne  t0, t1, fail
    lw   t0, 4(s0)                # soft_count == 1
    bne  t0, t1, fail
    lw   t0, 0(s0)                # timer_count == 1
    bne  t0, t1, fail

    # Check logged mcause order: [0]=0x8000000B, [1]=0x80000003, [2]=0x80000007
    lui  t2, 0x80000
    lw   t0, 32(s0)
    addi t1, t2, 11
    bne  t0, t1, fail
    lw   t0, 36(s0)
    addi t1, t2, 3
    bne  t0, t1, fail
    lw   t0, 40(s0)
    addi t1, t2, 7
    bne  t0, t1, fail

    # Park mtimecmp_hi at all-1s so timer stays quiet during standalone soft/ext tests
    addi t0, zero, -1
    sw   t0, 4(s1)

    # 5. Standalone software interrupt and external interrupt
    addi t0, zero, 2              # irq_soft = 1
    sw   t0, 4(s3)
wait_soft:
    lw   t0, 4(s0)
    addi t1, zero, 2
    blt  t0, t1, wait_soft
    bne  t0, t1, fail

    addi t0, zero, 4              # irq_ext = 1
    sw   t0, 4(s3)
wait_ext:
    lw   t0, 8(s0)
    addi t1, zero, 2
    blt  t0, t1, wait_ext
    bne  t0, t1, fail

    # 6. Main timer loop: enable only timer bit in mie, reset timer_count = 0,
    #    set mtimecmp small (mtime + 120), loop until counter == 3, then pass.
    csrrci zero, mstatus, 8       # MIE = 0 while re-arming timer
    sw   zero, 0(s0)              # timer_count = 0
    addi t0, zero, 0x080          # mie = MTIE only
    csrrw zero, mie, t0
    lw   t0, 0(s2)                # read mtime_lo
    addi t0, t0, 500              # mtimecmp = mtime + 500
    sw   t0, 0(s1)
    sw   zero, 4(s1)
    csrrsi zero, mstatus, 8       # MIE = 1

    addi s5, zero, 3
timer_loop:
    lw   t0, 0(s0)
    blt  t0, s5, timer_loop
    bne  t0, s5, fail

    # Success: write 1 to 0x10000000 and park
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

    # mtval must be 0 on interrupt entry
    csrrs t0, mtval, zero
    bne  t0, zero, handler_fail

    # Log mcause
    csrrs t0, mcause, zero
    lw   t1, 16(s0)
    slli t2, t1, 2
    add  t2, t2, s0
    sw   t0, 32(t2)
    addi t1, t1, 1
    sw   t1, 16(s0)

    lui  t2, 0x80000
    addi t1, t2, 11
    beq  t0, t1, handle_ext
    addi t1, t2, 3
    beq  t0, t1, handle_soft
    addi t1, t2, 7
    beq  t0, t1, handle_timer
    j    handler_fail

handle_ext:
    lw   t1, 8(s0)
    addi t1, t1, 1
    sw   t1, 8(s0)
    addi t1, zero, 4
    sw   t1, 8(s3)                # clear irq_ext pin
    j    handler_done

handle_soft:
    lw   t1, 4(s0)
    addi t1, t1, 1
    sw   t1, 4(s0)
    addi t1, zero, 2
    sw   t1, 8(s3)                # clear irq_soft pin
    j    handler_done

handle_timer:
    lw   t1, 0(s0)
    addi t1, t1, 1
    sw   t1, 0(s0)
    lw   t1, 0(s2)                # read mtime_lo
    addi t1, t1, 500              # push mtimecmp forward
    sw   t1, 0(s1)
    j    handler_done

handler_done:
    lw   t0, 0(sp)
    lw   t1, 4(sp)
    lw   t2, 8(sp)
    addi sp, sp, 12
    mret

handler_fail:
    addi t0, zero, 3
    sw   t0, 0(s3)
    ebreak
