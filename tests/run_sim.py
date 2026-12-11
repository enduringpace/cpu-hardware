"""Run LA32 RTL regressions with Icarus Verilog or Vivado XSim."""
import argparse
from dataclasses import dataclass
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile

from programs import create_case

ROOT = Path(__file__).resolve().parents[1]


@dataclass
class Case:
    name: str
    top: str = "tb_core"
    level: int = 40
    forward: int = 1
    program: str = "coverage"
    delay: int = 0
    seed: int = 0x13579BDF


CASES = (
    Case("mdu", top="tb_mdu"),
    Case("single5", top="tb_single_cycle", level=5),
    Case("soc5", top="tb_soc", level=5, forward=0),
    Case("core5", level=5),
    Case("core30", level=30),
    Case("core40"),
    Case("core40_random", delay=1),
    Case("core40_overlap", delay=2, seed=0x2468ACE),
    Case("core46", level=46),
    Case("core46_p0", level=46, forward=0),
    Case("core46_random", level=46, delay=1),
    Case("core46_overlap", level=46, delay=2, seed=0x2468ACE),
    Case("soc46", top="tb_soc", level=46),
    Case("ego1_5", top="tb_ego1", level=5),
    Case("ego1_46", top="tb_ego1", level=46),
    Case("perf_p0", forward=0, program="perf"),
    Case("perf_p1", program="perf"),
)


def resolve_tool(name, directory=None):
    executable = shutil.which(name, path=str(directory) if directory is not None else None)
    if executable is None:
        raise RuntimeError(f"cannot find {name}" + (f" under {directory}" if directory else " in PATH"))
    return executable


def run(command, directory, log_name):
    command = [os.fspath(item) for item in command]
    result = subprocess.run(
        command, cwd=directory, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace", timeout=240, check=False,
    )
    (directory / log_name).write_text(result.stdout, encoding="utf-8")
    if result.returncode:
        detail = ""
        for log in sorted(directory.glob("xsim.dir/**/*.log")):
            detail += f"\n{log.name}\n{log.read_text(encoding='utf-8', errors='replace')[-2000:]}"
        raise RuntimeError(
            f"{command[0]} returned {result.returncode}\n{result.stdout[-5000:]}{detail}"
        )
    return result.stdout


def make_sim_command(case, directory, args, plus_args):
    rtl = sorted((ROOT / "rtl").glob("*.v"))
    bench = [ROOT / "sim" / f"{case.top}.v"]
    if case.top == "tb_single_cycle":
        bench.insert(0, ROOT / "sim" / "tb_core.v")
    if case.top == "tb_ego1":
        bench.insert(0, ROOT / "fpga" / "ego1_top.v")
    params = (
        {"ISA_LEVEL": case.level, "FORWARD_EN": case.forward}
        if case.top in {"tb_core", "tb_soc", "tb_ego1"} else {}
    )
    if args.backend == "iverilog":
        compiler = resolve_tool("iverilog")
        runtime = resolve_tool("vvp")
        run(
            [compiler, "-g2012", "-I", ROOT / "rtl", "-s", case.top, "-o", "test.vvp",
             *(f"-P{case.top}.{key}={value}" for key, value in params.items()), *rtl, *bench],
            directory, "compile.log",
        )
        return [runtime, "test.vvp", *(f"+{arg}" for arg in plus_args)]

    xvlog, xelab, xsim = (
        resolve_tool(tool, args.vivado_bin) for tool in ("xvlog", "xelab", "xsim")
    )
    run([xvlog, "-sv", "-i", ROOT / "rtl", *rtl, *bench], directory, "compile.log")
    # Vivado's Windows batch wrapper splits command-line name=value arguments.
    generics = []
    if params:
        (directory / "xelab.args").write_text("".join(f'-generic_top "{k}={v}"\n' for k, v in params.items()), encoding="ascii")
        generics = ["-f", "xelab.args"]
    run(
        [xelab, "--timescale", "1ns/1ps", "--override_timeunit",
         "--override_timeprecision", "-debug", "typical", *generics, case.top, "-s", "la32_sim"],
        directory, "elaborate.log",
    )
    arguments = []
    if plus_args:
        (directory / "xsim.args").write_text("".join(f'-testplusarg "{arg}"\n' for arg in plus_args), encoding="ascii")
        arguments = ["-f", "xsim.args"]
    return [xsim, "la32_sim", "-R", *arguments]


def run_case(case, build, args):
    print(f"[{args.backend}] {case.name}", flush=True)
    directory = build / case.name
    directory.mkdir(parents=True, exist_ok=True)
    plus_args = []
    covered = 0
    if case.top != "tb_mdu":
        covered, signature, events = create_case(directory, case.level, case.program)
        plus_args = [
            f"EVENTS={events}", f"SIGNATURE={signature}",
            f"DELAY_MODE={case.delay}", f"SEED={case.seed}",
        ]
    output = run(make_sim_command(case, directory, args, plus_args), directory, "simulation.log")
    if case.top == "tb_mdu":
        if not re.search(r"(?:\bPASS\b|\bTB_PASS\b)", output, re.IGNORECASE):
            raise RuntimeError(f"{case.name} did not report success\n{output[-5000:]}")
        print(f"  {case.name} PASS")
        return {}
    match = re.search(r"\bTB_PASS ([^\r\n]+)", output)
    if not match:
        raise RuntimeError(f"{case.name} did not report success\n{output[-5000:]}")
    if covered:
        print(f"  {covered} encodings, {match[1]}")
    metrics = {key: int(value) for key, value in re.findall(r"(\w+)=(\d+)", match[1])}
    if case.delay and not metrics.get("mem_rsp"):
        raise RuntimeError(f"{case.name} did not exercise delayed reads")
    if case.delay == 2 and not metrics.get("mdu_wait"):
        raise RuntimeError(f"{case.name} did not exercise MDU completion during MEM backpressure")
    return metrics


def run_suite(build, args):
    result = {}
    chosen = set(args.case) if args.case else {case.name for case in CASES}
    for case in CASES:
        if case.name in chosen:
            result[case.name] = run_case(case, build, args)
    if "perf_p0" in result and "perf_p1" in result:
        p0, p1 = result["perf_p0"], result["perf_p1"]
        if p0["instret"] != p1["instret"] or p1["cycles"] >= p0["cycles"] or p1["raw"] >= p0["raw"]:
            raise RuntimeError(f"forwarding did not reduce dependency cycles: P0={p0}, P1={p1}")
        print(
            f"Forwarding: P0 {p0['cycles']} cycles / {p0['instret']} instructions, "
            f"P1 {p1['cycles']} cycles / {p1['instret']} instructions"
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--backend", choices=("iverilog", "xsim"),
                        default="iverilog" if shutil.which("iverilog") else "xsim")
    parser.add_argument("--vivado-bin", type=Path, help="Vivado bin directory if XSim is absent from PATH")
    parser.add_argument("--work-dir", type=Path, help="retain mirrors and diagnostics in this directory")
    parser.add_argument("--case", action="append", choices=[case.name for case in CASES])
    args = parser.parse_args()
    if args.vivado_bin is not None:
        args.vivado_bin = args.vivado_bin.resolve()
    try:
        if args.work_dir:
            run_suite(args.work_dir.resolve(), args)
        else:
            with tempfile.TemporaryDirectory(prefix="la32-") as work:
                run_suite(Path(work), args)
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
