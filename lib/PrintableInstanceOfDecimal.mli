(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The instance of `Printable` that every Decimal type has (docs/decimal.md,
    section 11.2). No source declares it: an instance cannot have the precision
    and the scale as type parameters, and there are 779 pairs of them.
    {!TypeMatch} finds the instance. *)

open Stages.Tast

(** The call of its method, `print`, with these arguments. As in the instances
    that Pervasive.zum declares, the method is an `@embed` of C.
    `au_decimal_print` is in decimal-runtime/text/print-canonical-text.h. *)
val call_of_print : PrecisionAndScaleOfDecimal.t -> texpr list -> texpr
