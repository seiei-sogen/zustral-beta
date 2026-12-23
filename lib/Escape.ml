(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Util
open Error

type escaped_string = EscapedString of string

let rec escape_string (place: place) s =
  EscapedString (string_implode (List.rev (escape_list place [] (string_explode s))))

(* `escaped` holds the characters before the list, from the last to the first. *)
and escape_list place escaped lst =
  match lst with
  | ('\\' :: 'n' :: rest) -> escape_list place ('\n' :: escaped) rest
  | ('\\' :: 'r' :: rest) -> escape_list place ('\r' :: escaped) rest
  | ('\\' :: 't' :: rest) -> escape_list place ('\t' :: escaped) rest
  | ('\\' :: '\'' :: rest) -> escape_list place ('\'' :: escaped) rest
  | ('\\' :: '"' :: rest) -> escape_list place ('"' :: escaped) rest
  | ('\\' :: '\\' :: rest) -> escape_list place ('\\' :: escaped) rest
  | ('\\' :: ' ' :: rest) -> consume_whitespace place escaped (' ' :: rest)
  | ('\\' :: '\n' :: rest) -> consume_whitespace place escaped (' ' :: rest)
  | ('\\' :: '\r' :: rest) -> consume_whitespace place escaped (' ' :: rest)
  | ('\\' :: '\t' :: rest) -> consume_whitespace place escaped (' ' :: rest)
  | ('\\' :: after_backslash) ->
     generic_error place (UnknownEscapeSequence (first_utf8_character_of_bytes after_backslash))
  | (head :: rest) -> escape_list place (head :: escaped) rest
  | [] -> escaped

(* The first character of the bytes: its first byte and the UTF-8 continuation
   bytes after it. Empty when the backslash ends the string. *)
and first_utf8_character_of_bytes (bytes: char list): string =
  let is_utf8_continuation_byte (byte: char): bool = Char.code byte land 0xC0 = 0x80 in
  let rec leading_continuation_bytes (rest: char list): char list =
    match rest with
    | byte :: rest when is_utf8_continuation_byte byte -> byte :: leading_continuation_bytes rest
    | _ -> []
  in
  match bytes with
  | first_byte :: rest -> string_implode (first_byte :: leading_continuation_bytes rest)
  | [] -> ""

and consume_whitespace place escaped lst =
  match lst with
  | (' '  :: rest) -> consume_whitespace place escaped rest
  | ('\n' :: rest) -> consume_whitespace place escaped rest
  | ('\r' :: rest) -> consume_whitespace place escaped rest
  | ('\t' :: rest) -> consume_whitespace place escaped rest
  | ('\\' :: rest) -> escape_list place escaped rest
  | _ -> generic_error place BadWhitespaceEscape

let escaped_string_of_value (value: string): escaped_string =
  EscapedString value

let escaped_to_string (EscapedString s) =
  s

let rec unescape_string (EscapedString s) =
  String.of_seq (Seq.flat_map (fun c -> String.to_seq (unescape_char c)) (String.to_seq s))

and unescape_char = function
  | '\n' -> "\\n"
  | '\r' -> "\\r"
  | '\t' -> "\\t"
  | '\'' -> "\\\'"
  | '\\' -> "\\\\"
  | '"' -> "\\\""
  | c -> String.make 1 c
