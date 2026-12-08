"""issue #177 の測定に使うプログラムを書き出す。

    python3 generate-program-with-many-variables-in-one-function.py SHAPE N > program.zum

SHAPE は次のどれかである。

- variables-in-main: #143 のプログラム。レコードを N 個宣言し、main に変数を N 個置く。
- function-per-type: 同じレコードを、型ごとに1つの関数で汎用の関数に通す。main の変数は1個もない。
- if-after-each-variable: variables-in-main の各変数の後に if 文を置く。分岐の後で表を比べる処理を測る。

次の形は、issue #228 で足した。どれも、1つの関数の中の文の数を、N と関係なく小さく保つ。
関数を N 個使う形は、`main` から順に呼ばず、`use{i}` が `use{i-1}` を呼ぶ鎖にしてある。
文が N 個並ぶと、文の入れ子が N 段になって、測りたいものと混ざるからである。

- methods-in-one-instance: 型クラスを1つ、メソッドを N 個。インスタンスは1つで、メソッドの本体が N 個。
- instance-per-type: 型クラスを1つ、メソッドを1つ。レコードを N 個宣言し、型ごとにインスタンスを1つ置く。
- union-per-type: union を N 個宣言し、型ごとに1つの関数で、値を作って `case` 文に通す。
- typeclass-per-type: 型クラスを N 個宣言し、それぞれに `Int32` のインスタンスを1つ置いて、メソッドを1回呼ぶ。
- nested-if、nested-while、nested-for、nested-case、nested-borrow: `main` の中で、その文を N 段の入れ子にする。
"""

import sys

SHAPES_WITH_ONE_RECORD_PER_VARIABLE = ("variables-in-main", "function-per-type", "if-after-each-variable")

OPENING_AND_CLOSING_OF_NESTED_STATEMENT = {
    "nested-if": ("if total = 0 then\n", "end if;\n"),
    "nested-while": ("while total = 0 do\n", "end while;\n"),
    "nested-for": ("for i{depth} from 0 to 0 do\n", "end for;\n"),
    "nested-case": ("case flag of when Off do skip; when On do\n", "end case;\n"),
    "nested-borrow": ("borrow ref{depth}: &[Box, R{depth}] := &box do\n", "end borrow;\n"),
}

SHAPES = (
    *SHAPES_WITH_ONE_RECORD_PER_VARIABLE,
    "methods-in-one-instance",
    "instance-per-type",
    "union-per-type",
    "typeclass-per-type",
    *OPENING_AND_CLOSING_OF_NESTED_STATEMENT,
)

HEADER = """module body Test is
    record Box[T: Free]: Free is value: T; end;
    generic [T: Free] function ident(x: T): T is let y: T := x; return y; end;
    generic [T: Free] function wrap(x: T): Box[T] is let y: T := ident(x); return Box(value => y); end;
    generic [T: Free] function wrap2(x: T): Box[Box[T]] is let b: Box[T] := wrap(x); return wrap(b); end;
"""


def chain_of_functions_that_each_call_the_one_before(n: int, expression_of_function: str) -> list[str]:
    """`use0` から `use{n-1}` までを書く。`{before}` は、1つ前の関数の呼び出し（`use0` では `0`）に置き換わる。"""
    return [
        "    function use{i}(): Int32 is return {expression}; end;\n".format(
            i=i, expression=expression_of_function.format(i=i, before=f"use{i - 1}()" if i else "0"))
        for i in range(n)
    ]


def main_that_calls_the_last_function_of_the_chain(n: int) -> str:
    return f"    function main(): ExitCode is let total: Int32 := use{n - 1}(); return ExitSuccess(); end;\nend module body.\n"


def program_with_many_methods_in_one_instance(n: int) -> str:
    lines = ["module body Test is\n    typeclass Many(T: Free) is\n"]
    lines += [f"        method m{i}(x: T): T;\n" for i in range(n)]
    lines.append("    end;\n    instance Many(Int32) is\n")
    lines += [
        f"        method m{i}(x: Int32): Int32 is return {f'm{i - 1}(x)' if i else 'x'}; end;\n"
        for i in range(n)
    ]
    lines.append(f"    end;\n    function use{n - 1}(): Int32 is return m{n - 1}(0); end;\n")
    lines.append(main_that_calls_the_last_function_of_the_chain(n))
    return "".join(lines)


def program_with_one_instance_per_type(n: int) -> str:
    lines = ["module body Test is\n    typeclass Shown(T: Free) is method shown(x: T): Int32; end;\n"]
    for i in range(n):
        lines.append(f"    record R{i}: Free is n: Int32; end;\n")
        lines.append(f"    instance Shown(R{i}) is method shown(x: R{i}): Int32 is return x.n; end; end;\n")
    lines += chain_of_functions_that_each_call_the_one_before(n, "shown(R{i}(n => {i})) + {before}")
    lines.append(main_that_calls_the_last_function_of_the_chain(n))
    return "".join(lines)


def program_with_one_union_per_type(n: int) -> str:
    lines = ["module body Test is\n"]
    lines += [f"    union U{i}: Free is case A{i}; case B{i} is value: Int32; end;\n" for i in range(n)]
    for i in range(n):
        lines.append(
            f"    function use{i}(): Int32 is\n"
            f"        var total: Int32 := {f'use{i - 1}()' if i else '0'};\n"
            f"        let u: U{i} := B{i}(value => {i});\n"
            f"        case u of when A{i} do skip; when B{i}(value: Int32) do total := total + value; end case;\n"
            f"        return total;\n    end;\n"
        )
    lines.append(main_that_calls_the_last_function_of_the_chain(n))
    return "".join(lines)


def program_with_one_typeclass_per_type(n: int) -> str:
    lines = ["module body Test is\n"]
    for i in range(n):
        lines.append(f"    typeclass C{i}(T: Free) is method m{i}(x: T): T; end;\n")
        lines.append(f"    instance C{i}(Int32) is method m{i}(x: Int32): Int32 is return x; end; end;\n")
    lines += chain_of_functions_that_each_call_the_one_before(n, "m{i}({before})")
    lines.append(main_that_calls_the_last_function_of_the_chain(n))
    return "".join(lines)


def program_with_one_statement_nested_in_itself(shape: str, n: int) -> str:
    opening, closing = OPENING_AND_CLOSING_OF_NESTED_STATEMENT[shape]
    lines = [
        "module body Test is\n"
        "    union Flag: Free is case Off; case On; end;\n"
        "    record Box: Free is value: Int32; end;\n"
        "    function main(): ExitCode is\n"
        "        var total: Int32 := 0;\n"
        "        let flag: Flag := On();\n"
        "        let box: Box := Box(value => 0);\n"
    ]
    lines += [opening.format(depth=depth) for depth in range(n)]
    lines.append("total := total + 1;\n")
    lines += [closing] * n
    lines.append("        return ExitSuccess();\n    end;\nend module body.\n")
    return "".join(lines)


def program(shape: str, n: int) -> str:
    if shape == "methods-in-one-instance":
        return program_with_many_methods_in_one_instance(n)
    if shape == "instance-per-type":
        return program_with_one_instance_per_type(n)
    if shape == "union-per-type":
        return program_with_one_union_per_type(n)
    if shape == "typeclass-per-type":
        return program_with_one_typeclass_per_type(n)
    if shape in OPENING_AND_CLOSING_OF_NESTED_STATEMENT:
        return program_with_one_statement_nested_in_itself(shape, n)
    lines = [HEADER]
    lines += [f"    record R{i}: Free is n: Int32; end;\n" for i in range(n)]
    if shape == "function-per-type":
        lines += [
            f"    function use{i}(): Unit is let v: Box[Box[R{i}]] := wrap2(R{i}(n => {i})); return nil; end;\n"
            for i in range(n)
        ]
    lines.append("    function main(): ExitCode is\n")
    for i in range(n):
        if shape == "function-per-type":
            lines.append(f"        use{i}();\n")
        else:
            lines.append(f"        let v{i}: Box[Box[R{i}]] := wrap2(R{i}(n => {i}));\n")
        if shape == "if-after-each-variable":
            lines.append(f"        if v{i}.value.value.n = {i} then skip; else skip; end if;\n")
    lines.append("        return ExitSuccess();\n    end;\nend module body.\n")
    return "".join(lines)


if __name__ == "__main__":
    shape, n = sys.argv[1], int(sys.argv[2])
    if shape not in SHAPES:
        sys.exit(f"unknown shape: {shape}; one of {', '.join(SHAPES)}")
    sys.stdout.write(program(shape, n))
