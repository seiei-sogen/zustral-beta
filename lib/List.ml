(*
   Part of the Zustral project.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The list functions of the standard library, which every module of the
    compiler uses under this name. In OCaml 4.14, the ones below use a stack
    frame for each element, and a program can have any number of declarations.
    Here they use none (issue #257). The results, the exceptions, and the order in
    which [f] is applied are the same. *)

include Stdlib.List

let map f list = rev (rev_map f list)

let mapi f list = rev (snd (fold_left (fun (index, results) element -> (index + 1, f index element :: results)) (0, []) list))

let append first second = rev_append (rev first) second

let concat lists = rev (fold_left (fun reversed list -> rev_append list reversed) [] lists)

let flatten = concat

let fold_right f list initial = fold_left (fun result element -> f element result) initial (rev list)

let combine first second =
  if compare_lengths first second = 0 then
    rev (rev_map2 (fun a b -> (a, b)) first second)
  else
    invalid_arg "List.combine"
