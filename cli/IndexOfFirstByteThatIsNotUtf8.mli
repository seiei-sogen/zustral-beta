(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The index of the first byte at which no UTF-8 character begins, when the
    bytes are read from the start one character at a time. [None] when the
    bytes are UTF-8 from the first to the last. *)
val index_of_first_byte_that_is_not_utf8 : string -> int option
