(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type

let type_in_option (ty: ty): ty option =
  match ty with
  | NamedType (name, _, [value], _) when BuiltIn.is_option_type name ->
     Some value
  | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
  | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
     None
