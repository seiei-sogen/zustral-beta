(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_core.ConcatWithoutCopyingTheLastList

let test_the_lists_are_joined_in_order _ =
  assert_equal [] (concat_without_copying_the_last_list ([]: int list list));
  assert_equal [1; 2; 3; 4] (concat_without_copying_the_last_list [[1]; [2; 3]; []; [4]])

(* What the function is for (#200). `List.concat` gives an equal list, so only
   the identity of the tail tells the two apart. *)
let test_the_result_ends_with_the_last_list_itself _ =
  let last = [3; 4] in
  assert_bool "one list" (concat_without_copying_the_last_list [last] == last);
  assert_bool "three lists" (List.tl (List.tl (concat_without_copying_the_last_list [[1]; [2]; last])) == last)

let suite =
  "ConcatWithoutCopyingTheLastList" >::: [
      "the lists are joined in order" >:: test_the_lists_are_joined_in_order;
      "the result ends with the last list itself" >:: test_the_result_ends_with_the_last_list_itself
    ]

let _ = run_test_tt_main suite
