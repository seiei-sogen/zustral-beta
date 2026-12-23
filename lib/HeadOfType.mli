(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Type

(** What is outermost in a type, without the types under it. A record or a
    union is told by its module and the name it is declared with, not by a name
    an import gives it. A function pointer is told by its number of parameters,
    and a Decimal type by its precision and scale.

    {!TypeMatch} never matches two types of different heads, unless the first
    is a type variable. The argument of an instance is not a type variable
    ({!TypeClasses.check_instance_argument_has_right_shape}), so the instances
    for a type are among those whose argument has the head of the type. *)
type head_of_type =
  | HeadUnit
  | HeadBoolean
  | HeadInteger of signedness * integer_width
  | HeadSingleFloat
  | HeadDoubleFloat
  | HeadDecimal of PrecisionAndScaleOfDecimal.t
  | HeadNamedType of sident
  | HeadRegionTy
  | HeadReadRef
  | HeadWriteRef
  | HeadSpan
  | HeadSpanMut
  | HeadTyVar
  | HeadAddress
  | HeadPointer
  | HeadFnPtr of int

val head_of_type : ty -> head_of_type
