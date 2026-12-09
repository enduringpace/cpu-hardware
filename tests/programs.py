"""Build self-checking bare-metal images and reference traces without an external toolchain."""
import argparse
from pathlib import Path

from la32_reference import (
    CONDITIONAL, COUNTER_ID, EXCEPTION_PC, IMEM_BASE, ISA, PASS_VALUE, WORDS,
    check_encoding, encode, execute, save_case, unsigned,
)

OUTSIDE_PATH = 0x44
LONG_READ = 0x80


class Program:
    def __init__(self, level):
        self.level = level
        self.instructions = []
        self.labels = {}
        self.data = [0] * WORDS
        self.constants = {}
        self.label_words = []
        self.next_const = 0x100
        self.case_number = 0

    def label(self, name):
        if name in self.labels:
            raise ValueError(f"duplicate label {name}")
        self.labels[name] = IMEM_BASE + len(self.instructions) * 4

    def emit(self, name, rd=0, rj=0, operand=0):
        if name not in ISA[self.level]:
            raise ValueError(f"{name} exceeds ISA level {self.level}")
        self.instructions.append((name, rd, rj, operand))

    def const(self, rd, value):
        value = unsigned(value)
        if value not in self.constants:
            self.constants[value] = self.next_const
            self.data[self.next_const // 4] = value
            self.next_const += 4
        self.emit("ld.w", rd, 0, self.constants[value])

    def addr(self, rd, label):
        self.label_words.append((self.next_const, label))
        self.emit("ld.w", rd, 0, self.next_const)
        self.next_const += 4

    def branch(self, name, rj, rd, target):
        self.emit(name, rd, rj, target)

    def jump(self, target):
        if self.level == 5:
            self.branch("bne", 30, 0, target)
        else:
            self.emit("b", operand=target)

    def mark_case(self):
        self.case_number += 1
        self.emit("addi.w", 31, 0, self.case_number)

    def check(self, register, value):
        self.const(26, value)
        self.branch("bne", register, 26, "fail")

    def start(self):
        self.emit("addi.w", 30, 0, 1)
        # r29 = SIGNATURE_ADDR = 4092, representable with three signed immediates.
        self.emit("addi.w", 29, 0, 2044)
        self.emit("addi.w", 29, 29, 2044)
        self.emit("addi.w", 29, 29, 4)

    def finish(self):
        self.const(28, PASS_VALUE)
        self.emit("st.w", 28, 29, 0)
        self.label("pass")
        self.jump("pass")
        self.label("fail")
        self.emit("st.w", 31, 29, 0)
        self.jump("fail")

    def image(self):
        if self.next_const > 2048 or len(self.instructions) >= WORDS:
            raise ValueError("program or constants exceed their memory region")
        code = []
        for i, (name, rd, rj, operand) in enumerate(self.instructions):
            if isinstance(operand, str):
                operand = self.labels[operand] - (IMEM_BASE + i * 4)
            code.append(encode(name, rd, rj, operand))
        for addr, label in self.label_words:
            self.data[addr // 4] = self.labels[label]
        return code + [encode("addi.w")] * (WORDS - len(code)), self.data


def smoke(p):
    p.mark_case()
    p.emit("addi.w", 2, 0, 7)
    p.emit("add.w", 0, 2, 2)
    p.emit("add.w", 3, 0, 2)
    p.emit("addi.w", 4, 3, 25)
    p.emit("st.w", 3, 4, 0)
    p.emit("ld.w", 5, 4, 0)
    p.emit("add.w", 6, 5, 2)
    p.check(6, 14)

    p.mark_case()
    for value in (1, 2, 3):
        p.emit("addi.w", 7, 0, value)
    p.emit("add.w", 8, 7, 7)
    p.check(8, 6)
    p.emit("addi.w", 7, 0, 33)
    p.emit("ld.w", 7, 4, 0)
    p.emit("add.w", 8, 7, 7)
    p.check(8, 14)

    p.mark_case()
    p.emit("addi.w", 11, 0, 14)
    p.emit("addi.w", 12, 0, 0)
    p.branch("bne", 11, 0, "taken")
    p.emit("st.w", 11, 0, OUTSIDE_PATH)
    p.emit("addi.w", 12, 0, 17)
    p.label("taken")
    p.check(12, 0)
    p.emit("ld.w", 13, 0, OUTSIDE_PATH)
    p.check(13, 0)
    p.emit("addi.w", 13, 0, 3)
    p.label("loop")
    p.emit("addi.w", 13, 13, -1)
    p.branch("bne", 13, 0, "loop")
    p.check(13, 0)


def calc_cases(p):
    cases = [
        ("add.w", 0x7FFFFFFF, 1, 0x80000000),
        ("sub.w", 0x80000000, 1, 0x7FFFFFFF),
        ("nor", 0x80000000, 1, 0x7FFFFFFE),
        ("and", 0x80000001, 0x7FFFFFFF, 1),
        ("or", 0x80000000, 0x7FFFFFFF, 0xFFFFFFFF),
        ("xor", 0xFFFFFFFF, 0x80000001, 0x7FFFFFFE),
        ("slt", -1, 1, 1),
        ("sltu", -1, 1, 0),
        ("sll.w", 0x80000001, 32, 0x80000001),
        ("sll.w", 0x80000001, 63, 0x80000000),
        ("srl.w", 0x80000001, 63, 1),
        ("sra.w", 0x80000001, 63, 0xFFFFFFFF),
        ("mul.w", 0xFFFFFFFF, 2, 0xFFFFFFFE),
        ("mulh.w", 0xFFFFFFFF, 2, 0xFFFFFFFF),
        ("mulh.wu", 0xFFFFFFFF, 2, 1),
        ("div.w", -7, 3, -2),
        ("mod.w", -7, 3, -1),
        ("div.w", 7, -3, -2),
        ("mod.w", 7, -3, 1),
        ("div.wu", 0xFFFFFFFF, 2, 0x7FFFFFFF),
        ("mod.wu", 0xFFFFFFFF, 2, 1),
        ("div.w", 0x80000000, -1, 0x80000000),
        ("mod.w", 0x80000000, -1, 0),
        ("div.w", -7, 0, 0),
        ("mod.w", -7, 0, 0),
        ("div.wu", 0xFFFFFFFF, 0, 0),
        ("mod.wu", 0xFFFFFFFF, 0, 0),
    ]
    for name, a, b, expected in cases:
        p.mark_case()
        p.const(14, a)
        p.const(15, b)
        p.emit(name, 16, 14, 15)
        p.check(16, expected)

    cases = [
        ("addi.w", -1, 1, 0),
        ("andi", 0xFFFFFFFF, 0x801, 0x801),
        ("ori", 0x1000, 0x801, 0x1801),
        ("slli.w", 1, 31, 0x80000000),
        ("slti", 0x80000000, -1, 1),
        ("sltui", 0x80000000, -1, 1),
        ("xori", 0xFFFFFFFF, 0x801, 0xFFFFF7FE),
        ("srli.w", 0x80000000, 31, 1),
        ("srai.w", 0x80000000, 31, 0xFFFFFFFF),
        ("srai.w", 0x80000000, 0, 0x80000000),
    ]
    for name, a, imm, expected in cases:
        if name not in ISA[p.level]:
            continue
        p.mark_case()
        p.const(14, a)
        p.emit(name, 16, 14, imm)
        p.check(16, expected)
    p.mark_case()
    p.emit("lu12i.w", 16, operand=-0x80000)
    p.check(16, 0x80000000)
    if p.level >= 40:
        p.mark_case()
        pc = IMEM_BASE + len(p.instructions) * 4
        p.emit("pcaddu12i", 16, operand=-1)
        p.check(16, pc - 4096)


def control_cases(p):
    for name, yes, no in [
        ("beq", (1, 1), (1, 2)),
        ("blt", (-1, 1), (1, -1)),
        ("bge", (1, -1), (-1, 1)),
        ("bltu", (1, -1), (-1, 1)),
        ("bgeu", (-1, 1), (1, -1)),
    ]:
        if name not in ISA[p.level]:
            continue
        p.mark_case()
        p.const(14, no[0])
        p.const(15, no[1])
        p.branch(name, 14, 15, "fail")
        p.const(14, yes[0])
        p.const(15, yes[1])
        p.branch(name, 14, 15, name + "_yes")
        p.jump("fail")
        p.label(name + "_yes")

    p.mark_case()
    p.jump("back_entry")
    p.label("back_target")
    p.emit("addi.w", 17, 0, 9)
    p.jump("back_end")
    p.label("back_entry")
    p.jump("back_target")
    p.label("back_end")
    p.check(17, 9)

    p.mark_case()
    p.emit("bl", operand="subroutine")
    p.label("return")
    p.jump("after_subroutine")
    p.label("subroutine")
    p.addr(26, "return")
    p.branch("bne", 1, 26, "fail")
    p.emit("add.w", 17, 1, 0)
    p.emit("jirl", 17, 17, 0)
    p.label("link")
    p.jump("fail")
    p.label("after_subroutine")
    p.addr(26, "link")
    p.branch("bne", 17, 26, "fail")


def memory_overlap(p):
    p.mark_case()
    p.emit("addi.w", 18, 0, 0x90)
    p.emit("addi.w", 19, 0, 7)
    p.emit("st.w", 19, 18, -4)
    p.emit("ld.w", 20, 18, -4)
    p.check(20, 7)

    p.mark_case()
    p.data[LONG_READ // 4] = 5
    p.emit("addi.w", 14, 0, -7)
    p.emit("addi.w", 15, 0, 3)
    # The testbench can prolong this load so that MEM outlasts the younger DIV in EX.
    p.emit("ld.w", 20, 0, LONG_READ)
    p.emit("div.w", 16, 14, 15)
    p.emit("mod.w", 17, 14, 15)
    p.emit("mul.w", 19, 16, 15)
    p.emit("add.w", 21, 19, 20)
    p.check(21, -1)
    p.check(17, -1)

    p.mark_case()
    p.emit("ld.w", 20, 0, LONG_READ)
    p.branch("bne", 30, 0, "after_blocked_branch")
    p.emit("st.w", 30, 0, OUTSIDE_PATH)
    p.emit("div.w", 20, 14, 15)
    p.label("after_blocked_branch")
    p.check(20, 5)


def extended_cases(p):
    p.mark_case()
    p.data[0x90 // 4] = 0x80FF7F01
    for lane, signed_byte, unsigned_byte in [(0, 1, 1), (1, 127, 127), (2, -1, 255), (3, -128, 128)]:
        p.emit("ld.b", 20, 0, 0x90 + lane)
        p.check(20, signed_byte)
        p.emit("ld.bu", 20, 0, 0x90 + lane)
        p.check(20, unsigned_byte)
    for lane, signed_half, unsigned_half in [(0, 0x7F01, 0x7F01), (2, -32513, 0x80FF)]:
        p.emit("ld.h", 20, 0, 0x90 + lane)
        p.check(20, signed_half)
        p.emit("ld.hu", 20, 0, 0x90 + lane)
        p.check(20, unsigned_half)
    p.const(19, 0x12345678)
    p.emit("st.b", 19, 0, 0x91)
    p.emit("st.h", 19, 0, 0x92)
    p.emit("dbar", operand=0)
    p.emit("ld.w", 20, 0, 0x90)
    p.check(20, 0x56787801)
    p.emit("preld", 0, 0, -1)  # Unmapped address must not trigger a read or exception.

    p.mark_case()
    p.emit("addi.w", 18, 0, 0x98)
    p.data[0x94 // 4] = 10
    p.emit("ll.w", 19, 18, -4)
    p.emit("addi.w", 19, 19, 1)
    p.emit("sc.w", 19, 18, -4)
    p.check(19, 1)
    p.emit("ld.w", 20, 18, -4)
    p.check(20, 11)
    p.emit("sc.w", 19, 18, -4)
    p.check(19, 0)
    p.emit("ll.w", 19, 18, -4)
    p.emit("sc.w", 19, 18, 0)
    p.check(19, 0)
    p.emit("ll.w", 19, 18, -4)
    p.emit("st.b", 30, 18, -3)
    p.emit("sc.w", 19, 18, -4)
    p.check(19, 0)
    p.emit("ld.w", 20, 18, -4)
    p.check(20, 0x10B)

    p.mark_case()
    p.emit("rdcntid.w", 20)
    p.check(20, COUNTER_ID)
    p.emit("rdcntvh.w", 20)
    p.check(20, 0)
    p.emit("rdcntvl.w", 21)
    p.emit("rdcntvl.w", 22)
    p.emit("sltu", 20, 21, 22)
    p.check(20, 1)

    p.mark_case()
    p.addr(18, "patch_target")
    replacement = encode("addi.w", 20, 0, 7)
    p.const(19, replacement)
    p.emit("st.w", 19, 18)
    p.emit("ibar", operand=0)
    p.label("patch_target")
    p.emit("addi.w", 20, 0, 99)
    p.check(20, 7)
    p.emit("ld.w", 20, 18)
    p.check(20, replacement)

    for instruction, rd, offset in [("syscall", 0, 1), ("break", 0, 2), ("st.h", 30, 0x91)]:
        p.mark_case()
        resume = "resume_" + instruction
        p.addr(25, resume)
        p.emit(instruction, rd, 0, offset)
        p.emit("st.w", 30, 0, OUTSIDE_PATH)
        p.label(resume)
    p.mark_case()
    p.addr(25, "resume_adef")
    p.emit("addi.w", 18, 25, 1)
    p.emit("jirl", 0, 18)
    p.label("resume_adef")


def create_case(directory, level, program):
    check_encoding()
    p = Program(level)
    p.start()
    if program == "perf":
        p.mark_case()
        p.emit("addi.w", 2, 0, 0)
        for _ in range(64):
            p.emit("addi.w", 2, 2, 1)
        p.check(2, 64)
    else:
        smoke(p)
        if level > 5:
            calc_cases(p)
            control_cases(p)
            memory_overlap(p)
        if level >= 56:
            extended_cases(p)
    p.finish()
    if level >= 56:
        handler_index = (EXCEPTION_PC - IMEM_BASE) // 4
        if len(p.instructions) > handler_index:
            raise ValueError("test program overlaps the exception handler")
        while len(p.instructions) < handler_index:
            p.emit("addi.w")
        p.emit("jirl", 0, 25)
    code, data = p.image()
    trace, coverage, signature_index = execute(code, data, level)
    if program == "coverage":
        uncovered = ISA[level] - coverage.keys()
        missing_direction = {
            inst for inst in ISA[level] & CONDITIONAL if coverage.get(inst) != {False, True}
        }
        if uncovered or missing_direction:
            raise AssertionError(f"coverage gaps: {uncovered}, directions {missing_direction}")
    save_case(directory, code, data, trace)
    (directory / "coverage.txt").write_text(
        "".join(
            f"{inst}" + (" taken and not taken" if outcomes == {False, True} else "") + "\n"
            for inst, outcomes in sorted(coverage.items())
        ),
        encoding="ascii",
    )
    return len(coverage), signature_index, len(trace)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--level", type=int, choices=ISA, default=56)
    parser.add_argument("--program", choices=("coverage", "perf"), default="coverage")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    covered, signature, _ = create_case(args.output, args.level, args.program)
    print(f"{covered} instruction encodings covered, signature at retire number {signature}")


if __name__ == "__main__":
    main()
