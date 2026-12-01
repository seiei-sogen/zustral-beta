(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

let rec concat_without_copying_the_last_list (lists: 'a list list): 'a list =
  match lists with
  | [] -> []
  | [last] -> last
  | first :: rest -> first @ concat_without_copying_the_last_list rest
