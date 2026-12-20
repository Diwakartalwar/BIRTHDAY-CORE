# tb_m: RV32M extension tests + spec edge cases + interrupt mid-divide
    addi sp, zero, 0x600
    addi s0, zero, 0x400          # RAM data base
    lui  s3, 0x10000              # MMIO: 0(s3)=pass/fail, 8(s3)=clear irq_ext

    # 1. Verify misa = 0x40001101 (RV32IMA)
    lui  t0, 0x40001
    addi t0, t0, 0x101
    csrrs t1, misa, zero
    bne  t0, t1, fail

    # 2. MUL: 7 * -3 = -21 = 0xFFFFFFEB
    addi t0, zero, 7
    addi t1, zero, -3
    mul  t2, t0, t1
    addi t3, zero, -21
    bne  t2, t3, fail
    sw   t2, 4(s0)

    # 3. MULH: 0x80000000 * 0x80000000 -> high = 0x40000000
    lui  t0, 0x80000
    mulh t2, t0, t0
    lui  t3, 0x40000
    bne  t2, t3, fail
    sw   t2, 8(s0)

    #    MULH signed distinguisher: -1 * 1 -> high = 0xFFFFFFFF (unsigned would give 0)
    addi t0, zero, -1
    addi t1, zero, 1
    mulh t2, t0, t1
    addi t3, zero, -1
    bne  t2, t3, fail

    #    MULH: -7 * 3 -> high = 0xFFFFFFFF (unsigned would give 2)
    addi t0, zero, -7
    addi t1, zero, 3
    mulh t2, t0, t1
    bne  t2, t3, fail

    # 4. MULHU: 0xFFFFFFFF * 0xFFFFFFFF -> high = 0xFFFFFFFE
    addi t0, zero, -1
    mulhu t2, t0, t0
    addi t3, zero, -2
    bne  t2, t3, fail
    sw   t2, 12(s0)

    # 5. MULHSU: -1 * 0xFFFFFFFF -> high = 0xFFFFFFFF
    addi t0, zero, -1
    mulhsu t2, t0, t0
    addi t3, zero, -1
    bne  t2, t3, fail
    sw   t2, 16(s0)

    #    MULHSU: 0x80000000 * 2 -> high = 0xFFFFFFFF
    lui  t0, 0x80000
    addi t1, zero, 2
    mulhsu t2, t0, t1
    bne  t2, t3, fail

    # 6. DIV / REM truncation toward zero and sign of dividend:
    #    -7 / 2 -> div = -3, rem = -1
    addi t0, zero, -7
    addi t1, zero, 2
    div  t2, t0, t1
    addi t3, zero, -3
    bne  t2, t3, fail
    sw   t2, 20(s0)
    rem  t4, t0, t1
    addi t3, zero, -1
    bne  t4, t3, fail
    sw   t4, 24(s0)

    #    7 / -2 -> div = -3, rem = +1
    addi t0, zero, 7
    addi t1, zero, -2
    div  t2, t0, t1
    addi t3, zero, -3
    bne  t2, t3, fail
    sw   t2, 28(s0)
    rem  t4, t0, t1
    addi t3, zero, 1
    bne  t4, t3, fail
    sw   t4, 32(s0)

    # 7. DIVU / REMU: 0xFFFFFFFF / 2 -> divu = 0x7FFFFFFF, remu = 1
    addi t0, zero, -1
    addi t1, zero, 2
    divu t2, t0, t1
    lui  t3, 0x80000
    addi t3, t3, -1               # 0x7FFFFFFF
    bne  t2, t3, fail
    sw   t2, 36(s0)
    remu t4, t0, t1
    addi t3, zero, 1
    bne  t4, t3, fail
    sw   t4, 40(s0)

    # 8. Division by zero
    addi t0, zero, 123
    div  t2, t0, zero
    addi t3, zero, -1
    bne  t2, t3, fail
    divu t2, t0, zero
    bne  t2, t3, fail
    rem  t2, t0, zero
    bne  t2, t0, fail
    addi t0, zero, -7
    rem  t2, t0, zero
    bne  t2, t0, fail
    lui  t0, 0x12345
    addi t0, t0, 0x678
    remu t2, t0, zero
    bne  t2, t0, fail

    # 9. Signed overflow: INT_MIN / -1 -> DIV = 0x80000000, REM = 0
    lui  t0, 0x80000
    addi t1, zero, -1
    div  t2, t0, t1
    bne  t2, t0, fail
    sw   t2, 44(s0)
    rem  t4, t0, t1
    bne  t4, zero, fail
    sw   t4, 48(s0)

    # 10. rd == x0 and in-place rd == rs1
    addi t0, zero, 9
    addi t1, zero, 3
    mul  zero, t0, t1
    addi s4, zero, 45
    div  s4, s4, t1
    addi t3, zero, 15
    bne  s4, t3, fail

    # 11. Interrupt arriving mid-divide (testbench asserts irq_ext during MULDIV_WAIT)
    sw   zero, 0(s0)              # irq_count = 0
    addi t0, zero, handler
    csrrw zero, mtvec, t0
    lui  t0, 0x1
    addi t0, t0, -2048            # 0x800 (MEIE)
    csrrw zero, mie, t0
    csrrsi zero, mstatus, 8       # MIE = 1

    # 0xFFFFFFF0 / 3 = 0x55555550 (unsigned)
    addi t0, zero, -16            # 0xFFFFFFF0
    addi t1, zero, 3
    divu s5, t0, t1               # testbench drives irq_ext mid-divide
    lui  t3, 0x55555
    addi t3, t3, 0x550            # 0x55555550
    bne  s5, t3, fail
    sw   s5, 52(s0)

    lw   t0, 0(s0)
    addi t1, zero, 1
    bne  t0, t1, fail             # interrupt must have fired once after divide completed

    # Pass
    addi t0, zero, 1
    sw   t0, 0(s3)
done:
    jal  zero, done

fail:
    addi t0, zero, 2
    sw   t0, 0(s3)
    ebreak

    .org 0x300
handler:
    addi sp, sp, -8
    sw   t0, 0(sp)
    sw   t1, 4(sp)

    csrrs t0, mcause, zero
    lui  t1, 0x80000
    addi t1, t1, 11               # external interrupt (0x8000000B)
    bne  t0, t1, handler_fail

    lw   t0, 0(s0)
    addi t0, t0, 1
    sw   t0, 0(s0)

    addi t0, zero, 4
    sw   t0, 8(s3)                # clear irq_ext pin

    lw   t0, 0(sp)
    lw   t1, 4(sp)
    addi sp, sp, 8
    mret

handler_fail:
    addi t0, zero, 3
    sw   t0, 0(s3)
    ebreak
