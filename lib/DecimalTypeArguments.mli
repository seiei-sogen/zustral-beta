(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Stages.Ast
open Error

(** The precision and the scale that the type arguments of a Decimal type
    write, or an error: there are not two arguments, one is not an integer
    literal in plain decimal digits, or one is out of its range
    (docs/decimal.md, sections 1 and 14). *)
val precision_and_scale_of_type_arguments : place -> qtype_argument list -> PrecisionAndScaleOfDecimal.t
