(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Identifier
open Stages.Tast

let call_of_parse ({ precision; scale }: PrecisionAndScaleOfDecimal.t) (text: texpr): qident * texpr list =
  let name: identifier = make_ident BuiltInNames.parse_function_name in
  let int_constant (value: int): texpr = TIntConstant (NumberLiteral.of_value (Z.of_int value)) in
  (make_qident (BuiltIn.decimal_module_name, name, name), [text; int_constant precision; int_constant scale])
