# tb_rv32i_a: Original smoke coverage (ADDI, SUB, SRAI, SLT, SLTU, SW, SH, LB, LBU, LHU, BEQ, BNE, LUI)
    addi x1, zero, 0x100
    addi x2, zero, 7
    addi x3, x2, 5
    sub  x4, x2, x3
    srai x5, x4, 1
    slt  x6, x4, x2
    sltu x7, x4, x2
    sw   x4, 0(x1)
    lb   x8, 0(x1)
    lbu  x9, 0(x1)
    sh   x8, 6(x1)
    lhu  x10, 6(x1)
    beq  x5, x8, fail
    bne  x5, x8, ok
fail:
    ebreak
ok:
    lui  x11, 0x12345
    addi x11, x11, 0x678
    sw   x11, 8(x1)
    sw   x10, 12(x1)
    sw   x6, 16(x1)
    sw   x7, 20(x1)
    sw   x9, 24(x1)
    ebreak
