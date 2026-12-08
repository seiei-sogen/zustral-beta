(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Zustral_core
open Error
open IndexOfFirstByteThatIsNotUtf8
open WithEachByteThatIsNotUtf8InHexadecimal

let argument_that_must_be_utf8 (argument: string): string =
  match index_of_first_byte_that_is_not_utf8 argument with
  | None ->
     argument
  | Some _ ->
     cli_error NoSpan (ArgumentIsNotUtf8 (with_each_byte_that_is_not_utf8_in_hexadecimal argument))
