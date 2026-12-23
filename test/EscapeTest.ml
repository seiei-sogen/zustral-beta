(*
   Part of the Zustral project.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_core.Escape

(* A literal can be as long as the memory allows, so no step may use a stack
   frame for each character, or walk the characters before for each one. The
   suites 005 and 038 test each escape sequence. *)
let test_long_literal _ =
  let repeated (text: string) = String.concat "" (List.init 100_000 (fun _ -> text)) in
  let characters = escaped_to_string (escape_string Zustral_core.Error.NoSpan (repeated {|a\nb\\|})) in
  assert_bool "the characters are not those of the literal" (characters = repeated "a\nb\\");
  assert_bool "the C string is not that of the literal"
    (unescape_string (escaped_string_of_value characters) = repeated {|a\nb\\|})

let suite =
  "Escape sequences of string literals" >::: [
      "A literal of 600,000 characters" >:: test_long_literal
    ]

let _ = run_test_tt_main suite
