"""Offline LA32 instruction encoding and architecturally ordered reference execution."""
from dataclasses import dataclass
from pathlib import Path

MASK32 = (1 << 32) - 1
IMEM_BASE = 0x1C000000
EXCEPTION_PC = IMEM_BASE + 0x800
COUNTER_ID = 0x5A
SIGNATURE_ADDR = 0xFFC
PASS_VALUE = 0x600D
WORDS = 1024

# The mask and match constants come from the course LA32 reference manual, appendix B.
FORMATS = {
    "r": (0xFFFF8000, {
        "add.w": 0x00100000, "sub.w": 0x00110000, "slt": 0x00120000,
        "sltu": 0x00128000, "nor": 0x00140000, "and": 0x00148000,
        "or": 0x00150000, "xor": 0x00158000, "sll.w": 0x00170000,
        "srl.w": 0x00178000, "sra.w": 0x00180000, "mul.w": 0x001C0000,
        "mulh.w": 0x001C8000, "mulh.wu": 0x001D0000, "div.w": 0x00200000,
        "mod.w": 0x00208000, "div.wu": 0x00210000, "mod.wu": 0x00218000,
    }),
    "i5": (0xFFFF8000, {
        "slli.w": 0x00408000, "srli.w": 0x00448000, "srai.w": 0x00488000,
    }),
    "i12": (0xFFC00000, {
        "slti": 0x02000000, "sltui": 0x02400000, "addi.w": 0x02800000,
        "andi": 0x03400000, "ori": 0x03800000, "xori": 0x03C00000,
        "ld.b": 0x28000000, "ld.h": 0x28400000, "ld.w": 0x28800000,
        "st.b": 0x29000000, "st.h": 0x29400000, "st.w": 0x29800000,
        "ld.bu": 0x2A000000, "ld.hu": 0x2A400000, "preld": 0x2AC00000,
    }),
    "atomic": (0xFF000000, {"ll.w": 0x20000000, "sc.w": 0x21000000}),
    "hint": (0xFFFF8000, {
        "break": 0x002A0000, "syscall": 0x002B0000, "dbar": 0x38720000, "ibar": 0x38728000,
    }),
    "counter": (0xFFFFFFE0, {"rdcntvl.w": 0x00006000, "rdcntvh.w": 0x00006400}),
    "counter_id": (0xFFFFFC1F, {"rdcntid.w": 0x00006000}),
    "i20": (0xFE000000, {"lu12i.w": 0x14000000, "pcaddu12i": 0x1C000000}),
    "i16": (0xFC000000, {
        "jirl": 0x4C000000, "beq": 0x58000000, "bne": 0x5C000000,
        "blt": 0x60000000, "bge": 0x64000000, "bltu": 0x68000000, "bgeu": 0x6C000000,
    }),
    "i26": (0xFC000000, {"b": 0x50000000, "bl": 0x54000000}),
}
ENCODING = {name: (fmt, op) for fmt, (_, names) in FORMATS.items() for name, op in names.items()}
OPCODE = {fmt: {op: name for name, op in names.items()} for fmt, (_, names) in FORMATS.items()}
ISA5 = frozenset("add.w addi.w ld.w st.w bne".split())
ISA40_ONLY = frozenset("slti sltui srli.w srai.w xori pcaddu12i blt bge bltu bgeu".split())
ISA56_ONLY = frozenset(
    "ld.b ld.bu ld.h ld.hu st.b st.h preld ll.w sc.w dbar ibar syscall break rdcntvl.w rdcntvh.w rdcntid.w".split()
)
ISA40 = frozenset(ENCODING) - ISA56_ONLY
ISA = {5: ISA5, 30: ISA40 - ISA40_ONLY, 40: ISA40, 56: frozenset(ENCODING)}
CONDITIONAL = frozenset("beq bne blt bge bltu bgeu".split())
MEMORY_SIZE = {
    "ld.b": 1, "ld.bu": 1, "ld.h": 2, "ld.hu": 2, "ld.w": 4,
    "st.b": 1, "st.h": 2, "st.w": 4, "ll.w": 4, "sc.w": 4,
}


def unsigned(value):
    return value & MASK32


def signed(value, bits=32):
    high = 1 << (bits - 1)
    value &= (high * 2) - 1
    return (value ^ high) - high


def field(value, bits, signed_field=True):
    bound = 1 << (bits - 1) if signed_field else 1 << bits
    if not (-bound if signed_field else 0) <= value < bound:
        raise ValueError(f"{value} does not fit a {bits}-bit field")
    return value & ((1 << bits) - 1)


def encode(name, rd=0, rj=0, operand=0):
    fmt, op = ENCODING[name]
    registers = field(rd, 5, False) | (field(rj, 5, False) << 5)
    if fmt in ("r", "i5"):
        return op | registers | (field(operand, 5, False) << 10)
    if fmt == "i12":
        sign = name not in {"andi", "ori", "xori"}
        return op | registers | (field(operand, 12, sign) << 10)
    if fmt == "i20":
        return op | rd | (field(operand, 20) << 5)
    if fmt == "hint":
        return op | field(operand, 15, False)
    if fmt == "counter":
        return op | field(rd, 5, False)
    if fmt == "counter_id":
        return op | (field(rd, 5, False) << 5)
    if operand % 4:
        raise ValueError(f"unaligned byte offset {operand}")
    if fmt == "atomic":
        return op | registers | (field(operand // 4, 14) << 10)
    if fmt == "i16":
        return op | registers | (field(operand // 4, 16) << 10)
    offset = field(operand // 4, 26)
    return op | ((offset & 0xFFFF) << 10) | (offset >> 16)


def decode(word):
    for fmt, (mask, _) in FORMATS.items():
        name = OPCODE[fmt].get(word & mask)
        if name is not None:
            return name
    raise ValueError(f"unsupported machine word: {word:08x}")


def check_encoding():
    known = (
        (("add.w", 3, 4, 5), 0x00101483), (("sltui", 5, 4, -1), 0x027FFC85),
        (("st.w", 3, 4, -4), 0x29BFF083), (("b", 0, 0, 4), 0x50000400),
        (("b", 0, 0, -4), 0x53FFFFFF), (("andi", 0, 0, 0), 0x03400000),
        (("ld.hu", 7, 3, 2), 0x2A400867), (("ll.w", 7, 3, -4), 0x20FFFC67),
        (("sc.w", 7, 3, 4), 0x21000467), (("rdcntid.w", 7), 0x000060E0),
        (("rdcntvl.w", 7), 0x00006007), (("rdcntvh.w", 7), 0x00006407),
        (("ibar", 0, 0, 0), 0x38728000), (("syscall", 0, 0, 7), 0x002B0007),
    )
    for args, word in known:
        if encode(*args) != word or decode(word) != args[0]:
            raise AssertionError(f"LA32 encoding check failed for {args}")
    for level, names in ISA.items():
        if level != len(names):
            raise AssertionError(f"ISA level {level} has {len(names)} instructions")


@dataclass
class Trace:
    pc: int
    word: int
    next_pc: int
    gpr_we: int
    rd: int
    value: int
    store_we: int
    addr: int
    wdata: int
    mask: int
    exception: int = 0
    dynamic_counter: int = 0

    def fields(self):
        return vars(self).values()


def word_index(addr, base):
    offset = addr - base
    if offset % 4 or not 0 <= offset < WORDS * 4:
        raise ValueError(f"unaligned or out-of-range address {addr:08x} (base {base:08x})")
    return offset // 4


def divide(a, b, remainder):
    if not b:
        return 0
    q = abs(a) // abs(b)
    q = -q if (a < 0) != (b < 0) else q
    return a - q * b if remainder else q


def execute(code, data, level):
    regs = [0] * 32
    memory = list(data)
    executable = list(code)
    pc = IMEM_BASE
    trace = []
    coverage = {}
    signature_index = None
    signature_event = None
    retired = 0
    reservation = None
    for step in range(4000):
        name = None
        cause, badv = 0, 0
        word = 0
        if level >= 56 and pc % 4:
            cause, badv = 0x08, pc
        else:
            word = executable[word_index(pc, IMEM_BASE)]
            try:
                name = decode(word)
            except ValueError:
                if level < 56:
                    raise
            if name not in ISA[level]:
                if level < 56:
                    raise ValueError(f"{name} at {pc:08x} exceeds ISA level {level}")
                cause = 0x0D
        outcomes = coverage.setdefault(name, set()) if name in ISA[level] else set()
        next_pc = unsigned(pc + 4)
        rd, rj, rk = word & 31, (word >> 5) & 31, (word >> 10) & 31
        j, k, d = regs[rj], regs[rk], regs[rd]
        sj, sk = signed(j), signed(k)
        ui12 = (word >> 10) & 0xFFF
        si12 = signed(ui12, 12)
        value = addr = wdata = mask = None
        dynamic_counter = 0

        if name == "add.w":
            value = j + k
        elif name == "sub.w":
            value = j - k
        elif name == "nor":
            value = ~(j | k)
        elif name == "and":
            value = j & k
        elif name == "or":
            value = j | k
        elif name == "xor":
            value = j ^ k
        elif name == "slt":
            value = int(sj < sk)
        elif name == "sltu":
            value = int(j < k)
        elif name == "slti":
            value = int(sj < si12)
        elif name == "sltui":
            value = int(j < unsigned(si12))
        elif name == "addi.w":
            value = j + si12
        elif name == "andi":
            value = j & ui12
        elif name == "ori":
            value = j | ui12
        elif name == "xori":
            value = j ^ ui12
        elif name == "lu12i.w":
            value = (word >> 5) << 12
        elif name == "pcaddu12i":
            value = pc + ((word >> 5) << 12)
        elif name in {"sll.w", "slli.w"}:
            value = j << ((k & 31) if name == "sll.w" else rk)
        elif name in {"srl.w", "srli.w"}:
            value = j >> ((k & 31) if name == "srl.w" else rk)
        elif name in {"sra.w", "srai.w"}:
            value = sj >> ((k & 31) if name == "sra.w" else rk)
        elif name == "mul.w":
            value = j * k
        elif name == "mulh.w":
            value = (sj * sk) >> 32
        elif name == "mulh.wu":
            value = (j * k) >> 32
        elif name in {"div.w", "mod.w"}:
            value = divide(sj, sk, name == "mod.w")
        elif name in {"div.wu", "mod.wu"}:
            value = divide(j, k, name == "mod.wu")
        elif name in MEMORY_SIZE:
            size = MEMORY_SIZE[name]
            ea = unsigned(j + (signed(word >> 10, 14) * 4 if name in {"ll.w", "sc.w"} else si12))
            aligned = ea & ~3
            if ea % size:
                if level < 56:
                    raise ValueError(f"unaligned data address {ea:08x}")
                cause, badv = 0x09, ea
            else:
                code_access = level >= 56 and IMEM_BASE <= ea < IMEM_BASE + WORDS * 4
                target = executable if code_access else memory
                index = word_index(aligned, IMEM_BASE if code_access else 0)
                shift = (ea & 3) * 8
                bits = (1 << (8 * size)) - 1
                if name.startswith("ld.") or name == "ll.w":
                    part = (target[index] >> shift) & bits
                    value = signed(part, 8 * size) if name in {"ld.b", "ld.h"} else part
                    if name == "ll.w":
                        reservation = aligned
                else:
                    if name == "sc.w":
                        value = int(reservation == aligned)
                        reservation = None
                    if name != "sc.w" or value:
                        addr, wdata, mask = ea, (d & bits) << shift, ((1 << size) - 1) << (ea & 3)
                        target[index] = (target[index] & ~(bits << shift)) | wdata
                        if reservation == aligned:
                            reservation = None
        elif name == "rdcntid.w":
            rd, value = rj, COUNTER_ID
        elif name in {"rdcntvl.w", "rdcntvh.w"}:
            # The scoreboard checks the actual clock-cycle sample separately.
            dynamic_counter = 1 if name == "rdcntvl.w" else 2
            value = step + 1 if dynamic_counter == 1 else 0
        elif name in {"syscall", "break"}:
            cause = 0x0B if name == "syscall" else 0x0C
        elif name in CONDITIONAL:
            taken = {
                "beq": j == d, "bne": j != d, "blt": sj < signed(d),
                "bge": sj >= signed(d), "bltu": j < d, "bgeu": j >= d,
            }[name]
            outcomes.add(taken)
            if taken:
                next_pc = unsigned(pc + signed(word >> 10, 16) * 4)
        elif name in {"b", "bl"}:
            offset = ((word & 1023) << 16) | ((word >> 10) & 65535)
            next_pc = unsigned(pc + signed(offset, 26) * 4)
            if name == "bl":
                rd, value = 1, pc + 4
        elif name == "jirl":
            next_pc = unsigned(j + signed(word >> 10, 16) * 4)
            value = pc + 4

        if cause:
            reservation = None
            trace.append(Trace(pc, word, EXCEPTION_PC, 0, 0, 0, 0, badv, 0, 0, cause))
            pc = EXCEPTION_PC
            continue

        gpr_we = value is not None and rd != 0
        if gpr_we:
            regs[rd] = unsigned(value)
        store_we = addr is not None
        trace.append(Trace(
            pc, word, next_pc, int(gpr_we), rd if gpr_we else 0,
            regs[rd] if gpr_we else 0, int(store_we), addr or 0, wdata or 0, mask or 0,
            dynamic_counter=dynamic_counter if gpr_we else 0,
        ))
        retired += 1
        if addr == SIGNATURE_ADDR and mask == 15:
            if wdata != PASS_VALUE or signature_index is not None:
                raise ValueError(f"unexpected signature {wdata:#x} at {pc:#x}")
            signature_index = retired
            signature_event = len(trace)
        if signature_event is not None and len(trace) == signature_event + 8:
            return trace, coverage, signature_index
        pc = next_pc
    raise ValueError("reference execution timed out")


def save_case(directory, code, data, trace):
    directory.mkdir(parents=True, exist_ok=True)
    for name, words in (("imem.hex", code), ("dmem.hex", data)):
        (directory / name).write_text("".join(f"{word:08x}\n" for word in words), encoding="ascii")
    (directory / "retire.txt").write_text(
        "".join(" ".join(f"{field:x}" for field in item.fields()) + "\n" for item in trace),
        encoding="ascii",
    )
    (directory / "stores.txt").write_text(
        "".join(f"{item.addr & ~3:x} {item.wdata:x} {item.mask:x}\n" for item in trace if item.store_we),
        encoding="ascii",
    )
