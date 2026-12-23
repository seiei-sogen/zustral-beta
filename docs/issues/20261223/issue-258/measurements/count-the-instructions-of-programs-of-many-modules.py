"""モジュール、取り込み、union の case を多く持つプログラムで、コンパイラの命令数を数える。

    python3 count-the-instructions-of-programs-of-many-modules.py COMPILER SHAPE N [N...]

命令数は callgrind で数える。N ごとに、形、N、命令数、1つ前の N との比を書き、
最後の N で、命令数の多い関数を8つ書く。形の名前は、下の `program_` で始まる関数の、残りの部分である。
"""
import pathlib
import re
import subprocess
import sys
import tempfile


def module_with_function(number: int, body: str, imports: str = "") -> dict[str, str]:
    return {
        f"M{number}.zui": f"module M{number} is\n    function f{number}(x: Int32): Int32;\nend module.\n",
        f"M{number}.zum": f"{imports}module body M{number} is\n    function f{number}(x: Int32): Int32 is\n        return {body};\n    end;\nend module body.\n",
    }


def main_that_calls(imports: str, calls: list[str], declarations: str = "") -> dict[str, str]:
    statements = "".join(f"        {call};\n" for call in calls)
    return {"Main.zum": f"{imports}module body Main is\n{declarations}    function main(): ExitCode is\n{statements}        return ExitSuccess();\n    end;\nend module body.\n"}


def program_many_modules(n: int) -> dict[str, str]:
    files = {name: text for i in range(n) for name, text in module_with_function(i, "x").items()}
    return files | main_that_calls("".join(f"import M{i} (f{i});\n" for i in range(n)), [f"f{i}(1)" for i in range(n)])


def program_chain_of_modules(n: int) -> dict[str, str]:
    files = module_with_function(0, "x")
    for i in range(1, n):
        files |= module_with_function(i, f"f{i - 1}(x)", f"import M{i - 1} (f{i - 1});\n")
    return files | main_that_calls(f"import M{n - 1} (f{n - 1});\n", [f"f{n - 1}(1)"])


def program_imports_of_one_module(n: int) -> dict[str, str]:
    declarations = "".join(f"    function f{i}(x: Int32): Int32;\n" for i in range(n))
    definitions = "".join(f"    function f{i}(x: Int32): Int32 is\n        return x;\n    end;\n" for i in range(n))
    names = ", ".join(f"f{i}" for i in range(n))
    return {
        "Lib.zui": f"module Lib is\n{declarations}end module.\n",
        "Lib.zum": f"module body Lib is\n{definitions}end module body.\n",
    } | main_that_calls(f"import Lib ({names});\n", [f"f{i}(1)" for i in range(n)])


def program_modules_that_import_from_a_module_of_many_instances(n: int) -> dict[str, str]:
    typeclass = "    typeclass Show(T: Free) is\n        method show(value: T): Int32;\n    end;\n"
    declarations = "".join(f"    record R{i}: Free is x: Int32; end;\n    instance Show(R{i});\n" for i in range(n))
    method = "        method show(value: R{0}): Int32 is\n            return value.x;\n        end;\n"
    definitions = "".join(f"    instance Show(R{i}) is\n{method.format(i)}    end;\n" for i in range(n))
    files = {"Lib.zui": f"module Lib is\n{typeclass}{declarations}end module.\n", "Lib.zum": f"module body Lib is\n{definitions}end module body.\n"}
    for i in range(n):
        files |= module_with_function(i, f"show(R{i}(x => x))", f"import Lib (R{i}, show);\n")
    return files | main_that_calls("import M0 (f0);\n", ["f0(1)"])


def program_cases_of_one_union(n: int) -> dict[str, str]:
    cases = "".join(f"        case C{i} is v: Int32;\n" for i in range(n))
    whens = "".join(f"            when C{i}(v: Int32) do\n                return v;\n" for i in range(n))
    return main_that_calls("", ["f(C0(v => 1))"], f"    union U: Free is\n{cases}    end;\n    function f(u: U): Int32 is\n        case u of\n{whens}        end case;\n    end;\n")


def functions_that_take_the_most(directory: str) -> list[str]:
    table = subprocess.run(["callgrind_annotate", "--inclusive=no", "out.callgrind"], cwd=directory, capture_output=True, text=True, check=True).stdout
    rows = [line for line in table.splitlines() if re.match(r"\s*[\d,]+ \(", line)]
    return [re.sub(r"\S*/", "", row.split(" [")[0]) for row in rows[1:9]]


compiler, shape, sizes = str(pathlib.Path(sys.argv[1]).resolve()), sys.argv[2], [int(n) for n in sys.argv[3:]]
before, top = None, []
for n in sizes:
    with tempfile.TemporaryDirectory() as directory:
        files = globals()[f"program_{shape}"](n)
        for name, text in files.items():
            (pathlib.Path(directory) / name).write_text(text)
        modules = [f"{name[:-4]}.zui,{name}" for name in files if name.endswith(".zum") and name != "Main.zum"]
        command = ["valgrind", "--tool=callgrind", "--callgrind-out-file=out.callgrind", compiler, "compile", *modules, "Main.zum", "--entrypoint=Main:main", "--target-type=c", "--output=out.c"]
        run = subprocess.run(command, cwd=directory, capture_output=True, text=True)
        if run.returncode != 0:
            sys.exit(run.stdout + run.stderr)
        instructions = int(re.search(r"Collected : (\d+)", run.stderr).group(1))
        top = functions_that_take_the_most(directory)
    ratio = f"\t比 {instructions / before:.2f}" if before else ""
    print(f"{shape}\t{n}\t{instructions:,}{ratio}", flush=True)
    before = instructions
print("\n".join(top))
