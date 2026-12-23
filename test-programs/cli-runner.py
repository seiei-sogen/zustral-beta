#!/usr/bin/env python3
"""Runs the command-line tests in test-programs/cli.

  python3 test-programs/cli-runner.py [--compiler PATH] [--record] [NAME...]

A test is a directory with `args.txt` (the arguments, on one line) and
`expected.txt`. Every other file in the directory is an input. The runner copies
the inputs into an empty directory, runs the compiler there with the arguments,
and compares the exit status, the names of the files the compiler left behind,
stdout and stderr with `expected.txt`. `--record` writes `expected.txt` instead.
A test can also have `unset-environment-variables.txt`, the names of the
environment variables the compiler runs without. `TMPDIR` is the directory, so
a temporary file the compiler leaves is among the files it left behind. With
`stderr-is-the-full-device.txt`, the stderr of the compiler is `/dev/full`,
which it cannot write, and the stderr to compare is empty. The compiler finds
the programs in the directory `programs-at-the-front-of-path`, such as a `cc`,
before the others. What the C compiler prints is not compared. With
`first-line-of-the-c-compiler-stderr-is-compared.txt`, its first line is. With
`stack-limit-in-kilobytes.txt`, the compiler runs with a stack of that size, so
that a short program shows a recursion as deep as the program is long. It then
runs with no environment variable but `TMPDIR`, because they are on the stack.

Some tests fix behaviour that an issue calls a bug. Their names end in the issue
number. The fix for the issue rewrites their `expected.txt`.
"""
import os
import pathlib
import re
import resource
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
TESTS = HERE / "cli"
UNSET_VARIABLES = "unset-environment-variables.txt"
STDERR_IS_THE_FULL_DEVICE = "stderr-is-the-full-device.txt"
PROGRAMS_AT_THE_FRONT_OF_PATH = "programs-at-the-front-of-path"
FIRST_LINE_OF_THE_C_COMPILER_STDERR_IS_COMPARED = "first-line-of-the-c-compiler-stderr-is-compared.txt"
STACK_LIMIT = "stack-limit-in-kilobytes.txt"
NOT_INPUTS = {
    "args.txt",
    "expected.txt",
    "README.md",
    UNSET_VARIABLES,
    STDERR_IS_THE_FULL_DEVICE,
    PROGRAMS_AT_THE_FRONT_OF_PATH,
    FIRST_LINE_OF_THE_C_COMPILER_STDERR_IS_COMPARED,
    STACK_LIMIT,
}


def tests() -> list[pathlib.Path]:
    return sorted(p for p in TESTS.iterdir() if (p / "args.txt").exists())


def arguments(test: pathlib.Path) -> list[str]:
    # A byte of args.txt that is not UTF-8 reaches the compiler as the same byte (issue #227).
    return (test / "args.txt").read_text(errors="surrogateescape").split()


def environment(test: pathlib.Path) -> dict[str, str]:
    if (test / STACK_LIMIT).exists():
        return {}
    unset = test / UNSET_VARIABLES
    names = unset.read_text().split() if unset.exists() else []
    kept = {name: value for name, value in os.environ.items() if name not in names}
    programs = test / PROGRAMS_AT_THE_FRONT_OF_PATH
    return {**kept, "PATH": f"{programs}{os.pathsep}{kept['PATH']}"} if programs.exists() else kept


def limit_the_stack(test: pathlib.Path) -> None:
    limit = test / STACK_LIMIT
    if limit.exists():
        resource.setrlimit(resource.RLIMIT_STACK, (int(limit.read_text()) * 1024, resource.getrlimit(resource.RLIMIT_STACK)[1]))


def scrub(text: str, cwd: str, test: pathlib.Path) -> str:
    text = text.replace(cwd, "$CWD")
    # The compiler names its temporary C file at random.
    text = re.sub(r"[^\s'\"`]*/zustral_[0-9a-f]+\.c", "$TMP.c", text)
    # What the C compiler prints depends on the C compiler.
    compared = r"[^\n]*\n" if (test / FIRST_LINE_OF_THE_C_COMPILER_STDERR_IS_COMPARED).exists() else ""
    return re.sub(rf"(Standard error:\n{compared}).*", r"\1$CC_STDERR\n", text, flags=re.S)


def run(compiler: str, test: pathlib.Path) -> str:
    with tempfile.TemporaryDirectory() as cwd:
        inputs = [f for f in test.iterdir() if f.name not in NOT_INPUTS]
        for f in inputs:
            shutil.copy(f, cwd)
        # A test can ask for a stderr that the compiler cannot write.
        stderr = open("/dev/full", "wb") if (test / STDERR_IS_THE_FULL_DEVICE).exists() else subprocess.PIPE
        done = subprocess.run([compiler, *arguments(test)], cwd=cwd, env={**environment(test), "TMPDIR": cwd}, stdout=subprocess.PIPE, stderr=stderr, timeout=600, preexec_fn=lambda: limit_the_stack(test))
        left = sorted(f.name for f in pathlib.Path(cwd).iterdir() if f.name not in {i.name for i in inputs})
        return (
            f"exit: {done.returncode}\n"
            f"files: {' '.join(left)}\n"
            f"--- stdout\n{scrub(done.stdout.decode(errors='replace'), cwd, test)}"
            f"--- stderr\n{scrub((done.stderr or b'').decode(errors='replace'), cwd, test)}"
        )


def main() -> int:
    args = sys.argv[1:]
    compiler = str((HERE.parent / "zustral").resolve())
    if "--compiler" in args:
        i = args.index("--compiler")
        compiler = str(pathlib.Path(args[i + 1]).resolve())
        del args[i : i + 2]
    record = "--record" in args
    names = [a for a in args if not a.startswith("--")]
    failed = 0
    selected = [t for t in tests() if not names or t.name in names]
    for test in selected:
        actual = run(compiler, test)
        expected_path = test / "expected.txt"
        if record:
            expected_path.write_text(actual)
            print(f"recorded {test.name}")
        elif not expected_path.exists() or expected_path.read_text() != actual:
            failed += 1
            print(f"FAIL {test.name}")
            print("\n".join("    " + line for line in actual.splitlines()[:12]))
        else:
            print(f"PASS {test.name}")
    if not record:
        print(f"{len(selected) - failed} passed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
