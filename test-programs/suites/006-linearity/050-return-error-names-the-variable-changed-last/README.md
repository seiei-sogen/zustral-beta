Test that, when several linear variables are not consumed at a `return` statement, the error names the one whose state changed last, here by a borrow, and not the one declared last.
