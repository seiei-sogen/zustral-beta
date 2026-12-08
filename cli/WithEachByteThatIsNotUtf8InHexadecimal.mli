(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The bytes, with each byte at which no UTF-8 character begins written as
    [\x] and its two hexadecimal digits, in capital letters. The result is
    UTF-8, whatever the bytes are. A UTF-8 character stays as it is, also a
    backslash: the result does not say whether [\xFF] stood for one byte or
    was four characters, so it is for showing the bytes, not for getting them
    back. *)
val with_each_byte_that_is_not_utf8_in_hexadecimal : string -> string
