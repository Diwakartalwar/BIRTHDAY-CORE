#!/usr/bin/env python3
"""Minimal RV32I (+ SYSTEM/Zicsr) assembler for BIRTHDAY-CORE."""

import argparse
import re
import sys

ABI_REGS = {
    "zero": 0, "ra": 1, "sp": 2, "gp": 3, "tp": 4,
    "t0": 5, "t1": 6, "t2": 7,
    "s0": 8, "fp": 8, "s1": 9,
    "a0": 10, "a1": 11, "a2": 12, "a3": 13,
    "a4": 14, "a5": 15, "a6": 16, "a7": 17,
    "s2": 18, "s3": 19, "s4": 20, "s5": 21,
    "s6": 22, "s7": 23, "s8": 24, "s9": 25,
    "s10": 26, "s11": 27,
    "t3": 28, "t4": 29, "t5": 30, "t6": 31,
}
for _i in range(32):
    ABI_REGS[f"x{_i}"] = _i

CSRS = {
    "mstatus": 0x300, "misa": 0x301, "mie": 0x304, "mtvec": 0x305,
    "mscratch": 0x340, "mepc": 0x341, "mcause": 0x342, "mtval": 0x343, "mip": 0x344,
    "mcycle": 0xB00, "minstret": 0xB02, "mcycleh": 0xB80, "minstreth": 0xB82,
    "cycle": 0xC00, "instret": 0xC02, "cycleh": 0xC80, "instreth": 0xC82,
    "mhartid": 0xF14, "mvendorid": 0xF11, "marchid": 0xF12, "mimpid": 0xF13,
}

R_OPS = {
    "add":  (0b000, 0b0000000),
    "sub":  (0b000, 0b0100000),
    "sll":  (0b001, 0b0000000),
    "slt":  (0b010, 0b0000000),
    "sltu": (0b011, 0b0000000),
    "xor":  (0b100, 0b0000000),
    "srl":  (0b101, 0b0000000),
    "sra":  (0b101, 0b0100000),
    "or":   (0b110, 0b0000000),
    "and":  (0b111, 0b0000000),
    "mul":    (0b000, 0b0000001),
    "mulh":   (0b001, 0b0000001),
    "mulhsu": (0b010, 0b0000001),
    "mulhu":  (0b011, 0b0000001),
    "div":    (0b100, 0b0000001),
    "divu":   (0b101, 0b0000001),
    "rem":    (0b110, 0b0000001),
    "remu":   (0b111, 0b0000001),
}

I_ALU_OPS = {
    "addi":  0b000,
    "slti":  0b010,
    "sltiu": 0b011,
    "xori":  0b100,
    "ori":   0b110,
    "andi":  0b111,
}

I_SHIFT_OPS = {
    "slli": (0b001, 0b0000000),
    "srli": (0b101, 0b0000000),
    "srai": (0b101, 0b0100000),
}

LOAD_OPS = {
    "lb":  0b000,
    "lh":  0b001,
    "lw":  0b010,
    "lbu": 0b100,
    "lhu": 0b101,
}

STORE_OPS = {
    "sb": 0b000,
    "sh": 0b001,
    "sw": 0b010,
}

BRANCH_OPS = {
    "beq":  0b000,
    "bne":  0b001,
    "blt":  0b100,
    "bge":  0b101,
    "bltu": 0b110,
    "bgeu": 0b111,
}

CSR_OPS = {
    "csrrw":  0b001,
    "csrrs":  0b010,
    "csrrc":  0b011,
    "csrrwi": 0b101,
    "csrrsi": 0b110,
    "csrrci": 0b111,
}


def parse_reg(tok: str) -> int:
    key = tok.strip().lower()
    if key not in ABI_REGS:
        raise ValueError(f"Unknown register '{tok}'")
    return ABI_REGS[key]


def parse_csr(tok: str) -> int:
    key = tok.strip().lower()
    if key in CSRS:
        return CSRS[key]
    val = int(tok, 0)
    if not (0 <= val <= 0xFFF):
        raise ValueError(f"CSR address out of range: '{tok}'")
    return val


def parse_imm(tok: str, labels: dict[str, int] | None = None, pc: int = 0, relative: bool = False) -> int:
    t = tok.strip()
    if labels is not None and t in labels:
        return (labels[t] - pc) if relative else labels[t]
    return int(t, 0)


def parse_mem_op(tok: str) -> tuple[str, int]:
    m = re.fullmatch(r"\s*(.+?)\s*\(\s*([^)]+)\s*\)\s*", tok)
    if not m:
        raise ValueError(f"Expected imm(rs1) operand, got '{tok}'")
    return m.group(1), parse_reg(m.group(2))


def enc_r(funct7: int, rs2: int, rs1: int, funct3: int, rd: int, opcode: int) -> int:
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_i(imm: int, rs1: int, funct3: int, rd: int, opcode: int) -> int:
    if not (-2048 <= imm <= 2047):
        raise ValueError(f"12-bit signed immediate out of range: {imm}")
    return ((imm & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_s(imm: int, rs2: int, rs1: int, funct3: int, opcode: int) -> int:
    if not (-2048 <= imm <= 2047):
        raise ValueError(f"12-bit signed S-immediate out of range: {imm}")
    u = imm & 0xFFF
    return (((u >> 5) & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | ((u & 0x1F) << 7) | (opcode & 0x7F)


def enc_b(imm: int, rs2: int, rs1: int, funct3: int, opcode: int) -> int:
    if imm % 2 != 0 or not (-4096 <= imm <= 4094):
        raise ValueError(f"13-bit branch offset out of range or misaligned: {imm}")
    u = imm & 0x1FFF
    return (((u >> 12) & 1) << 31) | (((u >> 5) & 0x3F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | (((u >> 1) & 0xF) << 8) | (((u >> 11) & 1) << 7) | (opcode & 0x7F)


def enc_u(imm20: int, rd: int, opcode: int) -> int:
    if not (-0x80000 <= imm20 <= 0xFFFFF):
        raise ValueError(f"20-bit U-immediate out of range: {imm20}")
    return ((imm20 & 0xFFFFF) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_j(imm: int, rd: int, opcode: int) -> int:
    if imm % 2 != 0 or not (-1048576 <= imm <= 1048574):
        raise ValueError(f"21-bit J-offset out of range or misaligned: {imm}")
    u = imm & 0x1FFFFF
    return (((u >> 20) & 1) << 31) | (((u >> 1) & 0x3FF) << 21) | (((u >> 11) & 1) << 20) | (((u >> 12) & 0xFF) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def strip_comment(line: str) -> str:
    for sep in ("#", "//", ";"):
        idx = line.find(sep)
        if idx != -1:
            line = line[:idx]
    return line.strip()


def split_operands(rest: str) -> list[str]:
    if not rest.strip():
        return []
    return [p.strip() for p in rest.split(",")]


def assemble(src: str, base_addr: int = 0) -> list[int]:
    items: list[tuple[int, str, list[str], int]] = []
    labels: dict[str, int] = {}
    pc = base_addr

    for lineno, raw in enumerate(src.splitlines(), 1):
        line = strip_comment(raw)
        while ":" in line:
            lbl, after = line.split(":", 1)
            lbl = lbl.strip()
            if not lbl:
                raise ValueError(f"Line {lineno}: empty label")
            if lbl in labels:
                raise ValueError(f"Line {lineno}: duplicate label '{lbl}'")
            labels[lbl] = pc
            line = after.strip()
        if not line:
            continue

        parts = line.split(None, 1)
        op = parts[0].lower()
        ops = split_operands(parts[1] if len(parts) > 1 else "")

        if op == ".org":
            if len(ops) != 1:
                raise ValueError(f"Line {lineno}: .org takes 1 argument")
            target = int(ops[0], 0)
            if target < pc or (target - base_addr) % 4 != 0:
                raise ValueError(f"Line {lineno}: invalid .org target 0x{target:x}")
            while pc < target:
                items.append((pc, ".word", ["0"], lineno))
                pc += 4
            continue

        items.append((pc, op, ops, lineno))
        pc += 4

    words: list[int] = []
    for cur_pc, op, ops, lineno in items:
        try:
            if op == ".word":
                word = int(ops[0], 0) & 0xFFFFFFFF
            elif op == "nop":
                word = enc_i(0, 0, 0, 0, 0b0010011)
            elif op == "mv":
                word = enc_i(0, parse_reg(ops[1]), 0, parse_reg(ops[0]), 0b0010011)
            elif op == "j":
                off = parse_imm(ops[0], labels, cur_pc, relative=True)
                word = enc_j(off, 0, 0b1101111)
            elif op == "jr":
                word = enc_i(0, parse_reg(ops[0]), 0, 0, 0b1100111)
            elif op == "ret":
                word = enc_i(0, 1, 0, 0, 0b1100111)
            elif op in R_OPS:
                funct3, funct7 = R_OPS[op]
                word = enc_r(funct7, parse_reg(ops[2]), parse_reg(ops[1]), funct3, parse_reg(ops[0]), 0b0110011)
            elif op in I_ALU_OPS:
                imm = parse_imm(ops[2], labels, cur_pc, relative=False)
                word = enc_i(imm, parse_reg(ops[1]), I_ALU_OPS[op], parse_reg(ops[0]), 0b0010011)
            elif op in I_SHIFT_OPS:
                funct3, funct7 = I_SHIFT_OPS[op]
                shamt = parse_imm(ops[2])
                if not (0 <= shamt <= 31):
                    raise ValueError(f"Shift amount out of range: {shamt}")
                word = enc_r(funct7, shamt, parse_reg(ops[1]), funct3, parse_reg(ops[0]), 0b0010011)
            elif op in LOAD_OPS:
                imm_s, rs1 = parse_mem_op(ops[1])
                word = enc_i(parse_imm(imm_s, labels, cur_pc, relative=False), rs1, LOAD_OPS[op], parse_reg(ops[0]), 0b0000011)
            elif op in STORE_OPS:
                imm_s, rs1 = parse_mem_op(ops[1])
                word = enc_s(parse_imm(imm_s, labels, cur_pc, relative=False), parse_reg(ops[0]), rs1, STORE_OPS[op], 0b0100011)
            elif op in BRANCH_OPS:
                off = parse_imm(ops[2], labels, cur_pc, relative=True)
                word = enc_b(off, parse_reg(ops[1]), parse_reg(ops[0]), BRANCH_OPS[op], 0b1100011)
            elif op == "lui":
                word = enc_u(parse_imm(ops[1]), parse_reg(ops[0]), 0b0110111)
            elif op == "auipc":
                word = enc_u(parse_imm(ops[1]), parse_reg(ops[0]), 0b0010111)
            elif op == "jal":
                if len(ops) == 1:
                    rd = 1
                    off = parse_imm(ops[0], labels, cur_pc, relative=True)
                else:
                    rd = parse_reg(ops[0])
                    off = parse_imm(ops[1], labels, cur_pc, relative=True)
                word = enc_j(off, rd, 0b1101111)
            elif op == "jalr":
                if len(ops) == 2:
                    imm_s, rs1 = parse_mem_op(ops[1])
                    word = enc_i(parse_imm(imm_s), rs1, 0b000, parse_reg(ops[0]), 0b1100111)
                elif len(ops) == 3:
                    word = enc_i(parse_imm(ops[2]), parse_reg(ops[1]), 0b000, parse_reg(ops[0]), 0b1100111)
                else:
                    raise ValueError("jalr expects rd, imm(rs1) or rd, rs1, imm")
            elif op == "fence":
                word = 0x0FF0000F if not ops else 0x0000000F
            elif op == "fence.i":
                word = 0x0000100F
            elif op == "ecall":
                word = 0x00000073
            elif op == "ebreak":
                word = 0x00100073
            elif op == "mret":
                word = 0x30200073
            elif op == "wfi":
                word = 0x10500073
            elif op in CSR_OPS:
                funct3 = CSR_OPS[op]
                rd = parse_reg(ops[0])
                csr = parse_csr(ops[1])
                if funct3 & 0b100:
                    rs1_or_uimm = parse_imm(ops[2])
                    if not (0 <= rs1_or_uimm <= 31):
                        raise ValueError(f"CSR uimm out of range: {rs1_or_uimm}")
                else:
                    rs1_or_uimm = parse_reg(ops[2])
                word = ((csr & 0xFFF) << 20) | ((rs1_or_uimm & 0x1F) << 15) | (funct3 << 12) | (rd << 7) | 0b1110011
            else:
                raise ValueError(f"Unsupported instruction '{op}'")
        except Exception as exc:
            raise ValueError(f"Line {lineno} ({op} {', '.join(ops)}): {exc}") from exc
        words.append(word & 0xFFFFFFFF)
    return words


def self_test() -> None:
    checks = [
        ("blt x16, x17, -8", 0xFF184CE3),
        ("bltu x4, x2, -4",  0xFE226EE3),
        ("sw x1, 0x100(x0)", 0x10102023),
        ("mul x3, x1, x2",     0x022081B3),
        ("mulh x4, x5, x6",    0x02629233),
        ("mulhsu x1, x2, x3",  0x023120B3),
        ("mulhu x2, x3, x4",   0x0241B133),
        ("div x7, x8, x9",     0x029443B3),
        ("divu x5, x6, x7",    0x027352B3),
        ("rem x8, x9, x10",    0x02A4E433),
        ("remu x10, x11, x12", 0x02C5F533),
        ("fence.i",               0x0000100F),
        ("csrrs a0, mimpid, zero", 0xF1302573),
    ]
    for asm_line, expected in checks:
        got = assemble(asm_line)[0]
        if got != expected:
            raise AssertionError(f"{asm_line}: got 0x{got:08x}, expected 0x{expected:08x}")
        print(f"OK: {asm_line:20s} -> 0x{got:08x}")


def main() -> int:
    ap = argparse.ArgumentParser(description="RV32I assembler for BIRTHDAY-CORE")
    ap.add_argument("input", nargs="?", help="Input assembly (.s) file")
    ap.add_argument("-o", "--output", help="Output hex file (default stdout)")
    ap.add_argument("--base", default="0", help="Base address (default 0)")
    ap.add_argument("--self-test", action="store_true", help="Run built-in encoding checks")
    args = ap.parse_args()

    if args.self_test:
        self_test()
        if not args.input:
            return 0

    if not args.input:
        ap.error("input assembly file required unless --self-test is used")

    with open(args.input, "r", encoding="utf-8") as f:
        src = f.read()
    words = assemble(src, base_addr=int(args.base, 0))
    text = "\n".join(f"{w:08x}" for w in words) + "\n"
    if args.output:
        with open(args.output, "w", encoding="utf-8") as f:
            f.write(text)
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
