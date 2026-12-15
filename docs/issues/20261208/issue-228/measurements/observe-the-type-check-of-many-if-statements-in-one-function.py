"""1つの関数に if 文を N 個並べたプログラムの型検査（--target-type=tc）を、直す前と後のコンパイラで比べる。

単位 6 のレビュアーが、32000 個で、直した後の方が遅いと報告した。その数を確かめ、時間の出どころを見る。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-228/measurements/observe-the-type-check-of-many-if-statements-in-one-function.py times BEFORE AFTER SHAPE RUNS N...
    python3 ... instructions BEFORE AFTER SHAPE N
    python3 ... samples BEFORE AFTER SHAPE N

SHAPE は、次の3つである。
    ifs-in-main: main に、変数1つと if 文 N 個。
    ifs-in-main-after-other-declarations: モジュールに union とレコードと関数を足し、main の頭に let を 5 個足す。
    ifs-in-main-after-other-declarations-without-indentation: 上と同じで、if 文の行を字下げしない。レビュアーが使ったプログラムと、同じバイト列である。

times は、2つのコンパイラを1回ごとに交互に実行して、利用者 CPU 時間と、実行時が終わりに出す GC の数を書く。
環境変数 MINOR_HEAP_WORDS があれば、小さいヒープの大きさ（OCAMLRUNPARAM の s）にする。
instructions は、callgrind で命令数を数え、合計と、多い関数を 6 つ書く。
samples は、実行中のプログラムが、どの関数にいるかを、gdb で 0.7 秒ごとに見て、関数ごとの回数を書く。
"""
import collections
import os
import re
import subprocess
import sys
import tempfile
import time

mode, before, after, shape = sys.argv[1], os.path.realpath(sys.argv[2]), os.path.realpath(sys.argv[3]), sys.argv[4]
compilers = {"before": before, "after": after}
work = tempfile.mkdtemp()
other_declarations = """    union Flag: Free is case Off; case On; end;
    record Box: Free is value: Int32; end;
    record Wide: Free is f0: Int32; f1: Int32; f2: Int32; end;
    union Many: Free is case K0 is x0: Int32; case K1 is x1: Int32; case K2 is x2: Int32; end;
    union Fat: Free is case Thin; case Thick is f0: Int32; f1: Int32; f2: Int32; end;
    function side(x: Int32): Int32 is return x; end;
"""
other_variables = """        let flag: Flag := On();
        let box: Box := Box(value => 0);
        let wide: Wide := Wide(f0 => 0, f1 => 1, f2 => 2);
        let many: Many := K2(x2 => 1);
        let fat: Fat := Thick(f0 => 0, f1 => 1, f2 => 2);
"""
shapes = ("ifs-in-main", "ifs-in-main-after-other-declarations", "ifs-in-main-after-other-declarations-without-indentation")
if shape not in shapes:
    sys.exit(__doc__)
with_others = shape != "ifs-in-main"
indentation = "" if shape.endswith("-without-indentation") else "        "


def program_with_if_statements(count):
    path = os.path.join(work, f"ifs-{count}.zum")
    with open(path, "w") as source:
        source.write("module body Test is\n" + (other_declarations if with_others else ""))
        source.write("    function main(): ExitCode is\n        var total: Int32 := 0;\n" + (other_variables if with_others else ""))
        for index in range(count):
            source.write(f"{indentation}if total = {index} then total := total + 1; else skip; end if;\n")
        source.write("        return ExitSuccess();\n    end;\nend module body.\n")
    return path


def type_check(compiler, count):
    return [compiler, "compile", program_with_if_statements(count), "--target-type=tc"]


if mode == "times":
    runs, counts = int(sys.argv[5]), [int(text) for text in sys.argv[6:]]
    minor_heap = os.environ.get("MINOR_HEAP_WORDS")
    parameters = "v=0x400" + (f",s={minor_heap}" if minor_heap else "")
    print("# load average", "%.2f" % os.getloadavg()[0], "OCAMLRUNPARAM=" + parameters, flush=True)
    for count in counts:
        for _ in range(runs):
            for name, compiler in compilers.items():
                start = os.times()
                run = subprocess.run(type_check(compiler, count), stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, env=dict(os.environ, OCAMLRUNPARAM=parameters), text=True)
                seconds = os.times().children_user - start.children_user
                counters = dict(line.split(": ") for line in run.stderr.splitlines() if ": " in line)
                print(f"{shape}\t{count}\t{name}\t{seconds:.2f} 秒\tminor_collections {counters.get('minor_collections')}\tminor_words {counters.get('minor_words')}\texit={run.returncode}", flush=True)
elif mode == "instructions":
    count = int(sys.argv[5])
    for name, compiler in compilers.items():
        out = os.path.join(work, f"callgrind-{name}.out")
        subprocess.run(["valgrind", "--tool=callgrind", f"--callgrind-out-file={out}"] + type_check(compiler, count), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
        annotated = subprocess.run(["callgrind_annotate", out], capture_output=True, text=True).stdout
        rows = re.findall(r"^ *([0-9,]+) \( *([0-9.]+%)\) +(\S+)", annotated, re.MULTILINE)
        for instructions, share, where in rows[:7]:
            function = "合計" if where == "PROGRAM" else where.split(":")[-1]
            print(f"{shape}\t{count}\t{name}\t{instructions}\t{share}\t{function}", flush=True)
elif mode == "samples":
    count = int(sys.argv[5])
    for name, compiler in compilers.items():
        process = subprocess.Popen(type_check(compiler, count), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        seen = collections.Counter()
        time.sleep(1)
        while process.poll() is None:
            frames = [line for line in subprocess.run(["gdb", "-p", str(process.pid), "-batch", "-ex", "bt 1"], capture_output=True, text=True).stdout.splitlines() if line.startswith("#0")]
            if frames:
                words = frames[0].split()
                seen[words[3] if words[2] == "in" else words[1]] += 1
            time.sleep(0.7)
        for function, times_seen in seen.most_common(4):
            print(f"{shape}\t{count}\t{name}\t{sum(seen.values())} 回のうち {times_seen} 回\t{function}", flush=True)
else:
    sys.exit(__doc__)
