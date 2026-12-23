"""線形性の検査が、直す前と後のコンパイラで同じ結果になるかを、乱数で作ったプログラムで比べる。

    python3 compare-linearity-errors-of-random-programs.py BEFORE AFTER PROGRAMS [SEED]

関数の中身は、線形のレコードの変数を、宣言、消費、代入、借用しながら、`if`、`case`、`while`、`for`
を入れ子にした文である。コンパイラは、最初のエラーだけを報告する。1つのプログラムに関数を 6 個置いて、
通る関数の後のエラーも比べる。
stdout、stderr、終了コードが違うプログラムを数えて書く。エラーの種類ごとの数も書く。
"""
import collections
import os
import random
import re
import subprocess
import sys
import tempfile

BEFORE, AFTER, PROGRAMS = sys.argv[1], sys.argv[2], int(sys.argv[3])
SEED = int(sys.argv[4]) if len(sys.argv) > 4 else 0
FUNCTIONS = 6
HEADER = """module body Test is
    record R: Linear is x: Int32; end;
    union Flag: Free is case Red; case Green; case Blue; end;
    function consume(rec: R): Unit is let { x: Int32 } := rec; return nil; end;
    function again(rec: R): R is return rec; end;
    generic [Q: Region] function look(rec: &[R, Q]): Int32 is return 1; end;
    generic [Q: Region] function change(rec: &![R, Q]): Unit is return nil; end;
"""


class Function:
    def __init__(self, choose: random.Random, number: int):
        self.choose, self.number, self.names, self.lines, self.mutable = choose, number, 0, [], set()

    def fresh(self) -> str:
        # 名前の順と宣言の順が揃わないように、頭の文字を乱数で選ぶ。
        self.names += 1
        return f"{self.choose.choice('abcxyz')}{self.names}"

    def consume(self, live: list, indent: str) -> None:
        name = live.pop(self.choose.randrange(len(live)))
        self.lines.append(f"{indent}consume({name});" if self.choose.random() < 0.7 else f"{indent}consume(again({name}));")

    def block(self, outer: list, depth: int, indent: str, statements: int) -> list:
        """`outer` は、まだ消費していない外の変数。返すのは、この並びの後に残る外の変数。"""
        live, own = list(outer), []
        self.lines.append(f"{indent}skip;")
        for _ in range(statements):
            kind = self.choose.random()
            usable = live + own
            if kind < 0.25 or not usable:
                name = self.fresh()
                if self.choose.random() < 0.7:
                    self.mutable.add(name)
                self.lines.append(f"{indent}{'var' if name in self.mutable else 'let'} {name}: R := R(x => 1);")
                own.append(name)
            elif kind < 0.45:
                chosen = live if live and (not own or self.choose.random() < 0.5) else own
                self.consume(chosen, indent)
            elif kind < 0.5:
                name = self.choose.choice(usable)
                self.lines.append(f"{indent}{name} := again({name});" if name in self.mutable else f"{indent}look(&{name});")
            elif kind < 0.55:
                name = self.choose.choice(usable)
                self.lines.append(f"{indent}look(&{name});" if name not in self.mutable or self.choose.random() < 0.5 else f"{indent}change(&!{name});")
            elif depth == 0:
                continue
            elif kind < 0.6:
                name, reference = self.choose.choice(usable), self.fresh()
                mark = self.choose.choice(["&", "&!"]) if name in self.mutable else "&"
                self.lines.append(f"{indent}borrow {reference}: {mark}[R, G{self.names}] := {mark}{name} do")
                self.block([v for v in usable if v != name], 0, indent + "    ", 2)
                self.lines.append(f"{indent}end borrow;")
            elif kind < 0.85:
                live, own = self.branches(live, own, depth, indent)
            else:
                name = self.fresh()
                self.lines.append(self.choose.choice([f"{indent}while false do", f"{indent}for i{name} from 0 to 1 do"]))
                closing = "end while;" if "while" in self.lines[-1] else "end for;"
                inside = usable if self.choose.random() < 0.15 else []
                self.block(inside, depth - 1, indent + "    ", self.choose.randrange(1, 4))
                self.lines.append(indent + closing)
        self.choose.shuffle(own)
        while own and self.choose.random() < 0.98:
            self.consume(own, indent)
        return live

    def branches(self, live: list, own: list, depth: int, indent: str) -> tuple:
        """枝ごとに同じ変数を消費する。小さい確率で、枝の1つが、ほかと違うものを消費する。"""
        together = [v for v in live + own if self.choose.random() < 0.5]
        is_if = self.choose.random() < 0.6
        openings = ["if true then", "else"] if is_if else ["when Red do", "when Green do", "when Blue do"]
        if not is_if:
            self.lines.append(f"{indent}case Green() of")
        for opening in openings:
            consumed = [v for v in together if self.choose.random() < 0.8] if self.choose.random() < 0.15 else list(together)
            consumed += [v for v in live + own if v not in together and self.choose.random() < 0.02]
            self.choose.shuffle(consumed)
            self.lines.append(f"{indent}{opening}")
            self.block([], depth - 1, indent + "    ", self.choose.randrange(0, 3))
            while consumed:
                self.consume(consumed, indent + "    ")
            if self.choose.random() < 0.02:
                self.lines.append(f"{indent}    return nil;")
        self.lines.append(f"{indent}end {'if' if is_if else 'case'};")
        return [v for v in live if v not in together], [v for v in own if v not in together]

    def text(self) -> str:
        parameters = [self.fresh() for _ in range(self.choose.randrange(0, 4))]
        rest = self.block(parameters, 3, "        ", self.choose.randrange(2, 9))
        for name in rest:
            self.lines.append(f"        consume({name});")
        header = "; ".join(f"{name}: R" for name in parameters)
        header = header.replace("; ", ", ")
        return f"    function f{self.number}({header}): Unit is\n" + "\n".join(self.lines) + "\n        return nil;\n    end;\n"


def result(compiler: str, path: str) -> tuple:
    run = subprocess.run([compiler, "compile", path, "--target-type=tc"], capture_output=True, text=True)
    return run.returncode, run.stdout, run.stderr


different, kinds = 0, collections.Counter()
with tempfile.TemporaryDirectory() as directory:
    for number in range(PROGRAMS):
        choose = random.Random(SEED * 1000003 + number)
        path = os.path.join(directory, "Test.zum")
        with open(path, "w") as source:
            source.write(HEADER + "".join(Function(choose, i).text() for i in range(FUNCTIONS)) + "end module body.\n")
        before, after = result(BEFORE, path), result(AFTER, path)
        for message in re.findall(r"Description:\n\s*(.*)", before[2]):
            kinds[re.sub(r"`[^`]*`", "`…`", message)] += 1
        if before != after:
            different += 1
            keep = f"different-{SEED}-{number}.zum"
            os.replace(path, keep)
            print("違う:", keep)
print(f"プログラム {PROGRAMS}、違うもの {different}")
for message, count in kinds.most_common():
    print(f"{count}\t{message}")
