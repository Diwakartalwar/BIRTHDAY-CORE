#!/usr/bin/env python3
"""Build and run official riscv-tests (rv32ui-p-*, rv32um-p-*, rv32mi-p-*) on birthday_core."""

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RISCV_TESTS = ROOT / "third_party" / "riscv-tests"
ISA_DIR = RISCV_TESTS / "isa"
ENV_P = RISCV_TESTS / "env" / "p"
MACROS_DIR = ISA_DIR / "macros" / "scalar"
LINK_LD = ROOT / "tools" / "riscv_tests_link.ld"
BUILD_DIR = ROOT / "tb" / "riscv_tests_build"

XPACK_BIN = Path(os.environ.get("LOCALAPPDATA", "")) / "xpack-riscv-none-elf-gcc" / "bin"
GCC = XPACK_BIN / "riscv-none-elf-gcc.exe"
OBJCOPY = XPACK_BIN / "riscv-none-elf-objcopy.exe"
NM = XPACK_BIN / "riscv-none-elf-nm.exe"

OSS_BIN = Path(r"C:\Program Files\RTLDeck\resources\oss-cad-suite\bin")
OSS_LIB = Path(r"C:\Program Files\RTLDeck\resources\oss-cad-suite\lib")
IVERILOG = OSS_BIN / "iverilog.exe"
VVP = OSS_BIN / "vvp.exe"

SUITES = ("rv32ui", "rv32um", "rv32mi")


def parse_makefrag(suite: str) -> list[str]:
    text = (ISA_DIR / suite / "Makefrag").read_text(encoding="utf-8")
    # Strip line continuations and extract tokens after '=' up to blank line / next assignment
    m = re.search(rf"{suite}_sc_tests\s*=\s*(.*?)(?:\n\s*\n|\n[a-zA-Z0-9_]+\s*=)", text, re.S)
    if not m:
        raise RuntimeError(f"Could not parse {suite}/Makefrag")
    body = m.group(1).replace("\\", " ")
    return [tok.strip() for tok in body.split() if tok.strip()]


def build_test(suite: str, name: str) -> tuple[Path, str]:
    src = ISA_DIR / suite / f"{name}.S"
    elf = BUILD_DIR / f"{suite}-p-{name}.elf"
    bin_path = BUILD_DIR / f"{suite}-p-{name}.bin"
    hex_path = BUILD_DIR / f"{suite}-p-{name}.hex"

    cmd_gcc = [
        str(GCC),
        "-march=rv32g_zicsr_zifencei",
        "-mabi=ilp32",
        "-static",
        "-mcmodel=medany",
        "-fvisibility=hidden",
        "-nostdlib",
        "-nostartfiles",
        "-Wl,--no-warn-rwx-segments",
        f"-I{ENV_P}",
        f"-I{MACROS_DIR}",
        "-T",
        str(LINK_LD),
        str(src),
        "-o",
        str(elf),
    ]
    res = subprocess.run(cmd_gcc, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"GCC failed for {suite}-p-{name}:\n{res.stderr}")

    res_nm = subprocess.run([str(NM), str(elf)], capture_output=True, text=True, check=True)
    tohost_hex = None
    for line in res_nm.stdout.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[2] == "tohost":
            tohost_hex = parts[0]
            break
    if not tohost_hex:
        raise RuntimeError(f"Symbol 'tohost' not found in {elf}")

    subprocess.run([str(OBJCOPY), "-O", "binary", str(elf), str(bin_path)], check=True)
    data = bin_path.read_bytes()
    if len(data) > 65536:
        raise RuntimeError(f"{elf.name} binary size {len(data)} exceeds 64 KiB RAM")
    while len(data) % 4 != 0:
        data += b"\x00"

    words = [int.from_bytes(data[i : i + 4], "little") for i in range(0, len(data), 4)]
    hex_path.write_text("\n".join(f"{w:08x}" for w in words) + "\n", encoding="utf-8")
    return hex_path, tohost_hex


def compile_sim() -> Path:
    simv = BUILD_DIR / "simv_riscv_tests.out"
    env = os.environ.copy()
    env["PATH"] = f"{OSS_BIN};{OSS_LIB};{env.get('PATH', '')}"
    cmd = [
        str(IVERILOG),
        "-g2012",
        "-Wall",
        "-s",
        "tb_riscv_tests",
        "-o",
        str(simv),
        str(ROOT / "rtl" / "direct_mapped_cache.sv"),
        str(ROOT / "rtl" / "birthday_muldiv.sv"),
        str(ROOT / "rtl" / "birthday_core.sv"),
        str(ROOT / "rtl" / "birthday_soc.sv"),
        str(ROOT / "tb" / "tb_riscv_tests.sv"),
    ]
    subprocess.run(cmd, env=env, check=True)
    return simv


def run_one(simv: Path, hex_path: Path, tohost_hex: str, max_cycles: int = 200000) -> str:
    env = os.environ.copy()
    env["PATH"] = f"{OSS_BIN};{OSS_LIB};{env.get('PATH', '')}"
    rel_hex = hex_path.relative_to(ROOT).as_posix()
    cmd = [
        str(VVP),
        str(simv),
        f"+HEX={rel_hex}",
        f"+TOHOST={tohost_hex}",
        f"+MAX_CYCLES={max_cycles}",
    ]
    res = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True)
    if res.returncode != 0:
        return f"ERROR rc={res.returncode}: {res.stdout.strip()} {res.stderr.strip()}"
    for line in res.stdout.splitlines():
        if line.startswith(("PASS ", "FAIL ", "HALT ", "TIMEOUT ")):
            return line
    return f"UNKNOWN: {res.stdout.strip()}"


def main() -> int:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    simv = compile_sim()

    total = 0
    passed = 0
    for suite in SUITES:
        names = parse_makefrag(suite)
        for name in names:
            total += 1
            tname = f"{suite}-p-{name}"
            try:
                hex_path, tohost_hex = build_test(suite, name)
                out = run_one(simv, hex_path, tohost_hex)
            except Exception as exc:
                out = f"BUILD_FAIL: {exc}"
            if out.startswith("PASS "):
                passed += 1
            print(f"{tname:24s} | {out}")
    print(f"SUMMARY: {passed}/{total} passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
