# tb_rv32i_b: Extended coverage + 7 missing OP-IMM instructions (SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI)
    addi  x1, zero, 0x200
    addi  zero, zero, 123
    addi  x2, zero, 7
    addi  x3, x2, 5
    sub   x4, x2, x3
    srai  x5, x4, 1
    slt   x6, x4, x2
    sltu  x7, x4, x2
    xor   x8, x2, x3
    or    x9, x2, x3
    and   x10, x2, x3
    sll   x11, x2, x10
    srl   x12, x4, x10
    sra   x13, x4, x6
    auipc x14, 0

    addi  x15, zero, 0
    addi  x16, zero, 1
    addi  x17, zero, 5
loop:
    add   x15, x15, x16
    addi  x16, x16, 1
    blt   x16, x17, loop
    bge   x16, x17, br_ok
    ebreak
br_ok:
    blt   x4, x2, blt_neg_ok
    ebreak
blt_neg_ok:
    bltu  x4, x2, br_ok
    bgeu  x4, x2, jump_test
    ebreak

jump_test:
    jal   x18, subr
    addi  x19, zero, after_jalr
    jalr  x19, 1(x19)
    ebreak
subr:
    addi  x15, x15, 32
    jalr  zero, 0(x18)

after_jalr:
    lui   x20, 0xaaaa5
    addi  x20, x20, 0x555
    sw    x20, 0(x1)
    lw    x21, 0x400(x1)
    lw    x22, 0(x1)
    sb    x15, 3(x1)
    sb    x4, 1(x1)
    lh    x23, 0(x1)

    # 7 previously missing OP-IMM instructions
    slti  t0, x4, 10
    slti  s9, x2, -1
    sltiu t1, x4, 10
    xori  t2, x2, 5
    ori   t3, t2, 8
    andi  t4, t3, 6
    slli  t5, t4, 4
    srli  t6, x4, 28

    sw    zero, 4(x1)
    sw    x11, 8(x1)
    sw    x12, 12(x1)
    sw    x13, 16(x1)
    sw    x14, 20(x1)
    sw    x15, 24(x1)
    sw    x19, 28(x1)
    sw    x21, 32(x1)
    sw    x22, 36(x1)
    sw    x23, 40(x1)
    sw    t0, 44(x1)
    sw    t1, 48(x1)
    sw    t2, 52(x1)
    sw    t3, 56(x1)
    sw    t4, 60(x1)
    sw    t5, 64(x1)
    sw    t6, 68(x1)
    sw    s9, 72(x1)
    ebreak
