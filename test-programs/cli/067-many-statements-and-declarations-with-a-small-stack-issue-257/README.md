Shows that the compiler uses no stack for each statement of a function and for each declaration of a module. A stack of 64 KB is enough for 2,000 statements and 4,000 declarations: a recursion that keeps 16 bytes for each declaration, or 32 bytes for each statement, needs more. With the default 8 MB, a program needs more than ten thousand statements to show the same.

The statements are a `let`, a destructuring `let` and an assignment, in turn: the two that hold the rest of their block, and one that does not. The function is generic, so that its statements also go through the replacement of the type parameters. This Python program wrote `Test.zum`:

```python
statements = ["let v{0}: Int32 := t;", "let {{ x as v{0}: Int32 }} := p;", "t := t + 1;"]
print("module body Test is")
print("record P: Free is x: Int32; end;")
for i in range(4000):
    print(f"constant c{i}: Int32 := 1;")
print("generic [T: Free] function manyStatements(y: T): Unit is")
print("var t: Int32 := 0;\nlet p: P := P(x => 1);")
for i in range(2000):
    print(statements[i % 3].format(i))
print("return nil;\nend;")
print("function main(): ExitCode is\nmanyStatements(1);\nreturn ExitSuccess();\nend;")
print("end module body.")
```
