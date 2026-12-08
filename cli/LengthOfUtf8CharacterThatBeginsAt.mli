(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The number of bytes of the UTF-8 character that begins at the index, from
    1 to 4. [None] when no UTF-8 character begins there: the byte is not the
    first byte of one, the bytes after it do not continue it, or the bytes end
    before the character does. The index is from 0 to the length of the bytes. *)
val length_of_utf8_character_that_begins_at : string -> int -> int option
