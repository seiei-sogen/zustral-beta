(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_core.PrecisionAndScaleOfDecimal

(* Every pair around the bounds of docs/decimal.md, section 1. *)
let test_only_pairs_in_range_are_accepted _ =
  let from_to (first: int) (last: int): int list = List.init (last - first + 1) (fun i -> first + i) in
  List.iter (fun precision ->
      List.iter (fun scale ->
          let expected: (int * int, out_of_range) result =
            if precision < 1 || precision > 38 then
              Error (PrecisionOutOfRange (Z.of_int precision))
            else if scale < 0 || scale > precision then
              Error (ScaleOutOfRange { precision; scale = Z.of_int scale })
            else
              Ok (precision, scale)
          in
          let actual = of_integers ~precision:(Z.of_int precision) ~scale:(Z.of_int scale) in
          assert_equal ~msg:(Printf.sprintf "Decimal[%d, %d]" precision scale)
            expected (Result.map (fun { precision; scale } -> (precision, scale)) actual))
        (from_to (-1) 40))
    (from_to (-1) 40)

let suite =
  "PrecisionAndScaleOfDecimal" >::: [
      "only pairs in range are accepted" >:: test_only_pairs_in_range_are_accepted
    ]

let _ = run_test_tt_main suite
