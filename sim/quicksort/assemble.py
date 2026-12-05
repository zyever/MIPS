#!/usr/bin/env python3
"""Assemble the quick-sort MIPS subset into the ROM image used by exmemory."""

import re
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "asm" / "quick_sort.asm"
OUTPUT = Path(__file__).resolve().parent / "quicksort.hex"

REGISTERS = {
    "zero": 0, "at": 1, "v0": 2, "v1": 3,
    "a0": 4, "a1": 5, "a2": 6, "a3": 7,
    "t0": 8, "t1": 9, "t2": 10, "t3": 11,
    "t4": 12, "t5": 13, "t6": 14, "t7": 15,
    "s0": 16, "s1": 17, "s2": 18, "s3": 19,
    "s4": 20, "s5": 21, "s6": 22, "s7": 23,
    "t8": 24, "t9": 25, "k0": 26, "k1": 27,
    "gp": 28, "sp": 29, "fp": 30, "ra": 31,
}

R_FUNCTS = {
    "sll": 0x00, "sra": 0x03, "add": 0x20, "sub": 0x22,
    "xor": 0x26, "slt": 0x2A, "jr": 0x08,
}
I_OPCODES = {
    "addi": 0x08, "slti": 0x0A, "andi": 0x0C,
    "lw": 0x23, "lbu": 0x24, "sw": 0x2B, "sb": 0x28,
    "beq": 0x04, "bne": 0x05,
}


def parse_number(value):
    return int(value, 0)


def parse_register(value):
    name = value.strip().lower().removeprefix("$")
    if name not in REGISTERS:
        raise ValueError(f"unknown register: {value}")
    return REGISTERS[name]


def assemble_instruction(text, pc, labels):
    mnemonic, _, operand_text = text.strip().partition(" ")
    mnemonic = mnemonic.lower()
    operands = [part.strip() for part in operand_text.split(",") if part.strip()]

    if mnemonic in R_FUNCTS:
        funct = R_FUNCTS[mnemonic]
        if mnemonic == "jr":
            return (parse_register(operands[0]) << 21) | funct
        if mnemonic in ("sll", "sra"):
            rd, rt = map(parse_register, operands[:2])
            shamt = parse_number(operands[2])
            return (rt << 16) | (rd << 11) | (shamt << 6) | funct
        rd, rs, rt = map(parse_register, operands)
        return (rs << 21) | (rt << 16) | (rd << 11) | funct

    if mnemonic in I_OPCODES:
        opcode = I_OPCODES[mnemonic]
        if mnemonic in ("lw", "lbu", "sw", "sb"):
            rt = parse_register(operands[0])
            match = re.fullmatch(r"(.+)\((\$[\w]+)\)", operands[1])
            if not match:
                raise ValueError(f"invalid memory operand: {operands[1]}")
            immediate = parse_number(match.group(1))
            rs = parse_register(match.group(2))
        elif mnemonic in ("beq", "bne"):
            rs, rt = map(parse_register, operands[:2])
            immediate = (labels[operands[2]] - (pc + 4)) // 4
        else:
            rt, rs = map(parse_register, operands[:2])
            immediate = parse_number(operands[2])
        return (
            (opcode << 26)
            | (rs << 21)
            | (rt << 16)
            | (immediate & 0xFFFF)
        )

    if mnemonic in ("j", "jal"):
        opcode = 0x02 if mnemonic == "j" else 0x03
        target = labels[operands[0]] >> 2
        return (opcode << 26) | (target & 0x03FFFFFF)

    raise ValueError(f"unsupported instruction: {mnemonic}")


def main():
    source = re.sub(r"/\*.*?\*/", "", SOURCE.read_text(encoding="utf-8"), flags=re.S)
    labels = {}
    instructions = []
    pc = 0

    for line_number, raw_line in enumerate(source.splitlines(), 1):
        line = re.split(r"//|#", raw_line, maxsplit=1)[0].strip()
        if not line or not line[0].isascii():
            continue
        label_match = re.match(r"^([A-Za-z_]\w*):\s*(.*)$", line)
        if label_match:
            label, line = label_match.groups()
            labels[label] = pc
            line = line.strip()
            if not line:
                continue
        instructions.append((pc, line_number, line))
        pc += 4

    words = []
    for pc, line_number, line in instructions:
        try:
            words.append(assemble_instruction(line, pc, labels))
        except Exception as error:
            raise SystemExit(f"{SOURCE}:{line_number}: {line}: {error}") from error

    OUTPUT.write_text("".join(f"{word:08x}\n" for word in words), encoding="ascii")
    print(f"Wrote {len(words)} instructions to {OUTPUT}")
    for name in ("main", "input_loop", "do_sort", "show_loop", "quicksort"):
        print(f"{name}: 0x{labels[name]:08x}")


if __name__ == "__main__":
    main()
