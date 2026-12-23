(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The operations `divide`, `multiply`, `checkedDivide` and `checkedMultiply`
    of Zustral.Decimal (docs/decimal.md, sections 4.1, 5.2 and 5.3). *)

open Common
open Identifier
open Stages.Tast

(** The precision and the scale of the result, where the place of the call
    expects the type. [None] when the operation does not give a value of that
    type. *)
val result_at_place : decimal_failure -> Type.ty -> PrecisionAndScaleOfDecimal.t option

(** Whether the divisor is the literal 0, however it is written. A literal with
    a type annotation is no literal (section 3.1). *)
val is_literal_zero : Stages.AstDB.aexpr -> bool

(** The scale of the operand: that of its Decimal type, or 0 for an integer
    type. A value of any other type is a type error at the place. The name is
    that of the operation. *)
val scale_of_operand : Error.place -> identifier -> texpr -> int

(** The function in the body of Zustral.Decimal that does the operation, and its
    arguments: the two operands, each with its scale, and the rounding mode.
    The span is that of the call, for the message that stops the program. *)
val call_of_rounded_operation : Span.span -> decimal_rounded_operator -> decimal_failure -> PrecisionAndScaleOfDecimal.t -> left:(texpr * int) -> right:(texpr * int) -> mode:texpr -> qident * texpr list
