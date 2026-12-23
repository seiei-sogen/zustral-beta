(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type

let digits_of_integer_type (ty: ty): int option =
  match ty with
  | Integer (_, Width8) -> Some 3
  | Integer (_, Width16) -> Some 5
  | Integer (_, Width32) -> Some 10
  | Integer (Signed, (Width64 | WidthByteSize | WidthIndex)) -> Some 19
  | Integer (Unsigned, (Width64 | WidthByteSize | WidthIndex)) -> Some 20
  | Unit | Boolean | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _ | ReadRef _
  | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
     None
