(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Type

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

let head_of_type (ty: ty): head_of_type =
  match ty with
  | Unit -> HeadUnit
  | Boolean -> HeadBoolean
  | Integer (signedness, width) -> HeadInteger (signedness, width)
  | SingleFloat -> HeadSingleFloat
  | DoubleFloat -> HeadDoubleFloat
  | Decimal precision_and_scale -> HeadDecimal precision_and_scale
  | NamedType (name, _, _, _) -> HeadNamedType (qident_to_sident name)
  | RegionTy _ -> HeadRegionTy
  | ReadRef _ -> HeadReadRef
  | WriteRef _ -> HeadWriteRef
  | Span _ -> HeadSpan
  | SpanMut _ -> HeadSpanMut
  | TyVar _ -> HeadTyVar
  | Address _ -> HeadAddress
  | Pointer _ -> HeadPointer
  | FnPtr (args, _) -> HeadFnPtr (List.length args)
