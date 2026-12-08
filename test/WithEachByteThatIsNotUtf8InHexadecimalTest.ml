(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_cli.WithEachByteThatIsNotUtf8InHexadecimal

(* Bytes and the text expected for them, written out by hand (issue #227). *)
let test_bytes_written_by_hand _ =
  List.iter (fun (bytes, shown) ->
      assert_equal ~msg:(String.escaped bytes) ~printer:(fun text -> text) shown
        (with_each_byte_that_is_not_utf8_in_hexadecimal bytes))
    [
      ("", "");
      ("compile", "compile");
      (* U+58F2 and U+4E0A: UTF-8 stays as it is. *)
      ("\xE5\xA3\xB2\xE4\xB8\x8A.zum", "\xE5\xA3\xB2\xE4\xB8\x8A.zum");
      ("T\xFF\xFE.zum", "T\\xFF\\xFE.zum");
      (* The first two bytes of U+58F2: the character is cut off. *)
      ("\xE5\xA3", "\\xE5\\xA3");
      (* U+0000 in two bytes: longer than it needs to be. *)
      ("\xC0\x80", "\\xC0\\x80");
      (* A backslash, `x` and two digits that the argument itself holds stay as they are. *)
      ("\\xFF", "\\xFF");
    ]

let suite =
  "WithEachByteThatIsNotUtf8InHexadecimal" >::: [
      "bytes written by hand" >:: test_bytes_written_by_hand
    ]

let _ = run_test_tt_main suite
