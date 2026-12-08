(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Zustral_core
open Error
open IndexOfFirstByteThatIsNotUtf8

let read_source_file_that_must_be_utf8 (path: string): string =
  let text: string = Os.read_file_to_string path in
  match index_of_first_byte_that_is_not_utf8 text with
  | None ->
     text
  | Some index ->
     (* As the lexer counts: a line ends at its line feed, and a column is a
        count of bytes from the start of the line. *)
     let lines_up_to_the_byte: string list = String.split_on_char '\n' (String.sub text 0 index) in
     let line: int = List.length lines_up_to_the_byte in
     let column: int = String.length (List.nth lines_up_to_the_byte (line - 1)) in
     let span_of_the_byte: Span.span =
       Span { filename = path; startp = Position { line; column }; endp = Position { line; column = column + 1 } }
     in
     parse_error (AtSpan span_of_the_byte) ParseErrors.SourceFileIsNotUtf8
