(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The lists joined in order, as `List.concat` joins them, but the result ends
    with the last list itself, not with a copy of it. `List.concat` copies
    every list, the last one included. The block of a `let` ends with the block
    of the statements after it, so copying the last list would copy the lines
    of the rest of the function once for each `let` before them (#200). *)
val concat_without_copying_the_last_list : 'a list list -> 'a list
