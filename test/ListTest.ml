(*
   Part of the Zustral project.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_core

(* The result of `traverse`, and the elements in the order in which it gave them
   to the function. *)
let with_elements_in_order_of_application traverse =
  let applied: int list ref = ref [] in
  let result = traverse (fun element -> applied := element :: !applied; element * 10) in
  (result, !applied)

let test_same_as_the_standard_library _ =
  let same ours standard =
    assert_equal (with_elements_in_order_of_application standard) (with_elements_in_order_of_application ours)
  in
  List.iter (fun list ->
      same (fun f -> List.map f list) (fun f -> Stdlib.List.map f list);
      same (fun f -> List.mapi (fun index element -> index - f element) list) (fun f -> Stdlib.List.mapi (fun index element -> index - f element) list);
      same (fun f -> List.fold_right (fun element rest -> f element :: rest) list [0]) (fun f -> Stdlib.List.fold_right (fun element rest -> f element :: rest) list [0]);
      assert_equal (Stdlib.List.append list [4; 5]) (List.append list [4; 5]);
      assert_equal (Stdlib.List.concat [list; []; [4]; list]) (List.concat [list; []; [4]; list]);
      assert_equal (Stdlib.List.combine list list) (List.combine list list))
    [[]; [1]; [1; 2; 3]];
  assert_raises (Invalid_argument "List.combine") (fun () -> List.combine [1; 2] [1])

(* With the functions of OCaml 4.14, this many elements need more than the usual
   8 MB of stack. *)
let test_a_million_elements _ =
  let list: int list = List.init 1_000_000 Fun.id in
  assert_equal list (List.map Fun.id list);
  assert_equal list (List.mapi (fun index _ -> index) list);
  assert_equal list (List.append list []);
  assert_equal list (List.concat (List.map (fun element -> [element]) list));
  assert_equal list (List.fold_right (fun element rest -> element :: rest) list []);
  assert_equal list (List.map fst (List.combine list list))

let suite =
  "The list functions that use no stack" >::: [
      "same as the standard library" >:: test_same_as_the_standard_library;
      "a million elements" >:: test_a_million_elements
    ]

let _ = run_test_tt_main suite
