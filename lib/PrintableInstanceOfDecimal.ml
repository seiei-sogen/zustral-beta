(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open Stages.Tast

let call_of_print (precision_and_scale: PrecisionAndScaleOfDecimal.t) (arguments: texpr list): texpr =
  TEmbed (Unit, "au_decimal_print($1, " ^ string_of_int precision_and_scale.scale ^ ")", arguments)
