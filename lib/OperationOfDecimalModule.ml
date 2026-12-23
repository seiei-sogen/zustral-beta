(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Common
open Identifier

let operation_of_name (name: string): decimal_operation option =
  List.assoc_opt name [
      (BuiltInNames.divide_name, DecimalDivision DivideOrStop);
      (BuiltInNames.checked_divide_name, DecimalDivision DivideOrNone);
      (BuiltInNames.widen_name, DecimalConversion Widen);
      (BuiltInNames.exact_name, DecimalConversion (Exact StopsTheProgram));
      (BuiltInNames.checked_exact_name, DecimalConversion (Exact GivesNone));
      (BuiltInNames.round_name, DecimalConversion (Round StopsTheProgram));
      (BuiltInNames.checked_round_name, DecimalConversion (Round GivesNone));
      (BuiltInNames.approximate_name, DecimalConversion Approximate);
      (BuiltInNames.checked_add_name, CheckedSum AddDecimals);
      (BuiltInNames.checked_subtract_name, CheckedSum SubtractDecimals);
      (BuiltInNames.parse_name, ParseDecimal);
    ]

let operation_named (name: qident): decimal_operation option =
  if equal_module_name (source_module_name name) BuiltIn.decimal_module_name then
    operation_of_name (ident_string (original_name name))
  else
    None

let place_decides_type_of_result (operation: decimal_operation): bool =
  match operation with
  | DecimalDivision (DivideOrStop | DivideOrNone) | DecimalConversion (Widen | Exact _ | Round _) | ParseDecimal -> true
  | DecimalConversion Approximate | CheckedSum (AddDecimals | SubtractDecimals) -> false
