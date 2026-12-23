(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Stages.Tast

let int_constant (value: int): texpr =
  TIntConstant (NumberLiteral.of_value (Z.of_int value))

let string_constant (value: string): texpr =
  TStringConstant (Escape.escaped_string_of_value value)

let arguments_that_say_what_stopped (span: Span.span) (operation: string) (result: Type.ty): texpr list =
  [string_constant (operation ^ " (" ^ Type.type_string result ^ ")"); string_constant (Span.file_and_line span)]
