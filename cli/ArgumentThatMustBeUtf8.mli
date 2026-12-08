(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The argument of the command line, as it is, when it is UTF-8. An argument
    that is not UTF-8 is refused: the error quotes it with each byte at which
    no UTF-8 character begins in hexadecimal
    ({!WithEachByteThatIsNotUtf8InHexadecimal.with_each_byte_that_is_not_utf8_in_hexadecimal}).
    The errors of the compiler quote the arguments, and they must be UTF-8
    (issue #227). *)
val argument_that_must_be_utf8 : string -> string
