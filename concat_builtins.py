#!/usr/bin/env python3
# Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
# Modified in the Zustral project, a fork of Austral.
# See LICENSE file for details.
#
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""
Take the sources from lib/builtins/ and embed them into an OCaml file.
"""

import os
import re

def read_file_to_string(path: str) -> str:
    with open(path, "r") as stream:
        return stream.read()

def inline_included_files(path: str, already_inlined: set[str]) -> str:
    """
    The text of a file of the Decimal runtime, with the text of each file it
    includes in the place of the #include, once per file.
    """
    path = os.path.normpath(path)
    if path in already_inlined:
        return ""
    already_inlined.add(path)
    return re.sub(
        r'^#include "(.*)"$',
        lambda include: inline_included_files(os.path.join(os.path.dirname(path), include[1]), already_inlined),
        read_file_to_string(path).replace("#pragma once\n", ""),
        flags=re.MULTILINE,
    )

pervasive_int: str = read_file_to_string("lib/builtin/Pervasive.zui")
pervasive_body: str = read_file_to_string("lib/builtin/Pervasive.zum")
memory_int: str = read_file_to_string("lib/builtin/Memory.zui")
memory_body: str = read_file_to_string("lib/builtin/Memory.zum")
environment_check_c: str = read_file_to_string("lib/check-that-the-c-compiler-and-target-are-supported.h")
prelude_c: str = read_file_to_string("lib/prelude.c")
# The generated C calls no other file of lib/decimal-runtime/ yet.
decimal_runtime_c: str = inline_included_files("lib/decimal-runtime/text/print-canonical-text.h", set())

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
{decimal_runtime_c}
|code}}
"""

with open("lib/BuiltInModules.ml", "w") as stream:
    stream.write(contents)
