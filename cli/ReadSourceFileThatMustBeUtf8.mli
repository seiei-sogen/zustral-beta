(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** Read the source file at the given path, as {!Os.read_file_to_string} does.
    A file that is not UTF-8 is refused: the error is a parse error at the
    first byte at which no UTF-8 character begins. The errors of the compiler
    quote the source, and they must be UTF-8 (issue #227). *)
val read_source_file_that_must_be_utf8 : string -> string
