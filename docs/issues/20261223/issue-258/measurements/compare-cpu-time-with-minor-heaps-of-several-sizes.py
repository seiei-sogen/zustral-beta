"""コンパイラの CPU 時間を、小さいヒープの大きさを変えて比べる。

    python3 compare-cpu-time-with-minor-heaps-of-several-sizes.py COMPILER ROUNDS

6つのプログラムを、256k（既定）、1M、4M ワードで、代わる代わる ROUNDS 回ずつコンパイルする。
CPU 時間（user と system の和）の、中央値と最小を、秒で書く。
"""
import os
import pathlib
import resource
import statistics
import subprocess
import sys
import tempfile

COMPILER, ROUNDS = str(pathlib.Path(sys.argv[1]).resolve()), int(sys.argv[2])
HEAPS = ("256k", "1M", "4M")
SHAPES = (("variables-in-main", 4000), ("function-per-type", 4000), ("union-per-type", 3200), ("instance-per-type", 1600), ("ifs-in-main", 4000))
GENERATOR = pathlib.Path(__file__).resolve().parents[3] / "20261124" / "issue-177" / "generate-program-with-many-variables-in-one-function.py"
HELLO = """module body Test is
    function main(): ExitCode is
        printLn("hello");
        return ExitSuccess();
    end;
end module body.
"""


def cpu_seconds_of_compiling(program: pathlib.Path, module: str, heap: str) -> float:
    command = [COMPILER, "compile", str(program), f"--entrypoint={module}:main", "--target-type=c", "--output=/dev/null"]
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    subprocess.run(command, env=dict(os.environ, OCAMLRUNPARAM=f"s={heap}"), check=True, stdout=subprocess.DEVNULL)
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    return after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime


programs = {"hello": HELLO}
for shape, n in SHAPES:
    programs[f"{shape} {n}"] = subprocess.run([sys.executable, str(GENERATOR), shape, str(n)], capture_output=True, text=True, check=True).stdout
with tempfile.TemporaryDirectory() as directory:
    for name, text in programs.items():
        module = text.split("module body ")[1].split()[0]
        program = pathlib.Path(directory) / f"{module}.zum"
        program.write_text(text)
        seconds: dict[str, list[float]] = {heap: [] for heap in HEAPS}
        for _ in range(ROUNDS):
            for heap in HEAPS:
                seconds[heap].append(cpu_seconds_of_compiling(program, module, heap))
        print(name, *(f"{heap}: 中央値 {statistics.median(seconds[heap]):.3f} 最小 {min(seconds[heap]):.3f}" for heap in HEAPS), sep="\t", flush=True)
