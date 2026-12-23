#!/usr/bin/env python3
# Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
# Modified in the Zustral project, a fork of Austral.
# See LICENSE file for details.
#
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""
Take the sources from lib/builtins/ and embed them into an OCaml file.
"""

def read_file_to_string(path: str) -> str:
    with open(path, "r") as stream:
        return stream.read()

pervasive_int: str = read_file_to_string("lib/builtin/Pervasive.zui")
pervasive_body: str = read_file_to_string("lib/builtin/Pervasive.zum")
memory_int: str = read_file_to_string("lib/builtin/Memory.zui")
memory_body: str = read_file_to_string("lib/builtin/Memory.zum")
environment_check_c: str = read_file_to_string("lib/check-that-the-c-compiler-and-target-are-supported.h")
prelude_c: str = read_file_to_string("lib/prelude.c")

# The string of a module source is exactly its file, so that an error in a
# built-in module gives the line of the file (issue #172).
# The generated C starts with the check of the C compiler and the target, before
# every #include, so that its error is the first one (issue #68).
contents: str = f"""
let pervasive_interface_source: string = {{code|{pervasive_int}|code}}

let pervasive_body_source: string = {{code|{pervasive_body}|code}}

let memory_interface_source: string = {{code|{memory_int}|code}}

let memory_body_source: string = {{code|{memory_body}|code}}

let prelude_c: string = {{code|{environment_check_c}
{prelude_c}
|code}}
"""

with open("lib/BuiltInModules.ml", "w") as stream:
    stream.write(contents)
