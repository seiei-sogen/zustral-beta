(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_core
open Zustral_core.Identifier
open Zustral_core.MonoType
open Zustral_core.Type

let stops (module_of_typeclass: string) (method_name: string) (return_type: mono_ty): bool =
  BuiltInMethodThatStopsProgram.is_built_in_method_that_stops_program
    (make_mod_name module_of_typeclass) (make_ident method_name) return_type

let int32: mono_ty = MonoInteger (Signed, Width32)

let number_types: mono_ty list = [int32; MonoSingleFloat; MonoDoubleFloat]

(* Every other type but a record or a union, whose instances are in the suite
   045-trap-message-shows-file-and-line. *)
let other_types: mono_ty list =
  let decimal: PrecisionAndScaleOfDecimal.t =
    match PrecisionAndScaleOfDecimal.of_integers ~precision:(Z.of_int 7) ~scale:(Z.of_int 2) with
    | Ok decimal -> decimal
    | Error _ -> assert_failure "Decimal[7, 2] is not a type"
  in
  let static: mono_ty = MonoRegionTy Region.static_region in
  [MonoUnit; MonoBoolean; MonoDecimal decimal; static; MonoReadRef (int32, static);
   MonoWriteRef (int32, static); MonoSpan (int32, static); MonoSpanMut (int32, static);
   MonoAddress int32; MonoPointer int32; MonoFnPtr ([], int32)]

let test_only_on_number_types _ =
  List.iter (fun ty -> assert_bool (show_mono_ty ty) (stops "Zustral.Pervasive" "trappingDivide" ty)) number_types;
  List.iter (fun ty -> assert_bool (show_mono_ty ty) (not (stops "Zustral.Pervasive" "trappingDivide" ty))) other_types

(* The sum, the difference and the product of floats are infinite where they
   overflow. *)
let test_of_float_methods_only_division_can_fail _ =
  List.iter (fun name ->
      assert_bool name (not (stops "Zustral.Pervasive" name MonoSingleFloat));
      assert_bool name (not (stops "Zustral.Pervasive" name MonoDoubleFloat)))
    ["trappingAdd"; "trappingSubtract"; "trappingMultiply"]

let test_only_methods_of_pervasive_that_can_fail _ =
  List.iter (fun name -> assert_bool name (stops "Zustral.Pervasive" name int32))
    ["trappingAdd"; "trappingSubtract"; "trappingMultiply"; "trappingDivide"; "modularDivide"; "rem"];
  assert_bool "modularAdd" (not (stops "Zustral.Pervasive" "modularAdd" int32));
  assert_bool "rem of a typeclass of the program" (not (stops "Test" "rem" int32))

let suite =
  "BuiltInMethodThatStopsProgram" >::: [
      "only the instances for number types take the position" >:: test_only_on_number_types;
      "of the methods for floats only the division takes the position" >:: test_of_float_methods_only_division_can_fail;
      "only the methods of Pervasive that can fail take the position" >:: test_only_methods_of_pervasive_that_can_fail
    ]

let _ = run_test_tt_main suite
