(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Common
open Stages.AstDB

type t =
  | NoDivision
  | Division
  | ComputedFromLiterals

let rec integer_division_in_operand (operand: aexpr): t =
  match operand with
  | ArithmeticExpression (_, Divide, _, _) ->
     Division
  | IntConstant { radix = NotWritten; _ } ->
     ComputedFromLiterals
  | ArithmeticNegation (_, operand) ->
     integer_division_in_operand operand
  | ArithmeticExpression (_, (Add | Subtract | Multiply), left, right) | IfExpression (_, left, right) ->
     (match integer_division_in_operand left with
      | NoDivision -> integer_division_in_operand right
      | (Division | ComputedFromLiterals) as found -> found)
  | IntConstant { radix = (Decimal | Hexadecimal | Binary | Octal | Character); _ } | FloatConstant _
  | NilConstant | BoolConstant _ | StringConstant _ | Variable _ | Temporary _ | FunctionCall _
  | Comparison _ | Conjunction _ | Disjunction _ | Negation _ | Embed _ | Deref _
  | Typecast _ | SizeOf _ | SlotAccessor _ | PointerSlotAccessor _ | ArrayIndex _ ->
     NoDivision
