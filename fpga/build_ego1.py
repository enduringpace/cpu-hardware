"""Generate a JTAG-loadable EGO1 bitstream with the LA32 self-test in BRAM."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--level", type=int, choices=(5, 46), default=46)
    parser.add_argument("--vivado-bin", type=Path, help="directory containing Vivado if absent from PATH")
    args = parser.parse_args()

    vivado_path = str(args.vivado_bin.resolve()) if args.vivado_bin else None
    vivado = shutil.which("vivado", path=vivado_path)
    if vivado is None:
        parser.exit(1, "Vivado not found. Supply --vivado-bin or add Vivado to PATH.\n")

    output = ROOT / "build" / "ego1" / f"isa{args.level}"
    output.mkdir(parents=True, exist_ok=True)
    try:
        subprocess.run(
            [sys.executable, "-B", str(ROOT / "tests" / "programs.py"),
             "--level", str(args.level), "--output", str(output)],
            cwd=output, check=True,
        )
        subprocess.run(
            [vivado, "-mode", "batch", "-source", str(ROOT / "fpga" / "build_ego1.tcl"),
             "-tclargs", str(args.level)],
            cwd=output, check=True,
        )
    except (OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Build failed: {error}\nSee diagnostics in {output}\n")

    bitstream = output / f"ego1_la32_{args.level}.bit"
    if not bitstream.is_file():
        parser.exit(1, f"Vivado did not produce {bitstream}\n")
    print(f"Bitstream: {bitstream}")


if __name__ == "__main__":
    main()
