(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

{
open Lexing
open Error
open Parser

(* The pieces of a string literal, last piece first. *)
let literal_text (pieces: string list): string =
  String.concat "" (List.rev pieces)
}

(* Helper regexes *)

let digit = ['0'-'9']
let alpha = ['a'-'z' 'A'-'Z']
let alphanum = (alpha|digit)
let whitespace = [' ' '\t']+
let hex_digit = ['0'-'9' 'a'-'f' 'A'-'F']
let bin_digit = ['0'-'1']
let oct_digit = ['0'-'7']

let ascii_char = ['a'-'z' 'A'-'Z' '0'-'9' ' ' '!' '"' '#' '$' '%' '&' ''' ')' '(' '*' '+' ',' '-' '.' '/' ':' ';' '<' '=' '>' '?' '@' '`' '~' ']' '[' '^' '_' '{' '|' '}']

let newline = "\r\n" | '\n'

let exponent = 'e' | 'E'
let sign = '+' | '-'
let period = '.'

(* Without the newline after it: the rule of `newline` counts the line. A
   comment that ends the file has no newline to count (issue #199). *)
let comment = "--" [^ '\r' '\n']*

(* A character of more than one byte in UTF-8 begins with a byte from C2 to
   F4 and goes on with bytes from 80 to BF. The command line refuses a source
   file that is not UTF-8 before the lexer reads it (issue #227), so in its
   text these two sets take such a character whole, and no more than it. *)
let first_byte_of_utf8_character_of_many_bytes = ['\xC2'-'\xF4']
let utf8_continuation_byte = ['\x80'-'\xBF']

(* Token regexes *)

let identifier = (alpha) ('_'|alphanum)*
(* The digit separator `'` stands only between two digits. *)
let dec_digits = digit+ ('\'' digit+)*
(* A sign before a number is an operator (issue #48): the parser reads it. *)
let dec_constant = dec_digits
let hex_constant = '#' 'x' hex_digit+ ('\'' hex_digit+)*
let bin_constant = '#' 'b' bin_digit+ ('\'' bin_digit+)*
let oct_constant = '#' 'o' oct_digit+ ('\'' oct_digit+)*
let float_constant = dec_digits period dec_digits? (exponent sign? dec_digits)?

(* Rules *)

rule token = parse
  (* Comments *)
  | comment { token lexbuf }
  (* Brackets *)
  | "(" { LPAREN }
  | ")" { RPAREN }
  | "[" { LBRACKET }
  | "]" { RBRACKET }
  | "{" { LCURLY }
  | "}" { RCURLY }
  (* Arithmetic operators *)
  | "+" { PLUS }
  | "-" { MINUS }
  | "*" { MUL }
  | "/" { DIV }
  (* Comparison operators *)
  | "=" { EQ }
  | "/=" { NEQ }
  | "<=" { LTE }
  | "<" { LT }
  | ">=" { GTE }
  | ">" { GT }
  (* Logical operators *)
  | "and" { AND }
  | "or" { OR }
  | "not" { NOT }
  (* Borrowing *)
  | "&!" { BORROW_WRITE }
  | "&(" { REF_TRANSFORM }
  | "&" { BORROW_READ }
  | "Span" { SPAN_READ }
  | "Span!" { SPAN_WRITE }
  | "&~" { REBORROW }
  (* Keywords *)
  | "module" { MODULE }
  | "is" { IS }
  | "body" { BODY }
  | "import" { IMPORT }
  | "as" { AS }
  | "end" { END }
  | "constant" { CONSTANT }
  | "type" { TYPE }
  | "function" { FUNCTION }
  | "generic" { GENERIC }
  | "record" { RECORD }
  | "union" { UNION }
  | "case" { CASE }
  | "of" { OF }
  | "when" { WHEN }
  | "typeclass" { TYPECLASS }
  | "instance" { INSTANCE }
  | "method" { METHOD }
  | "if" { IF }
  | "else" whitespace+ "if" { ELSE_IF }
  | "then" { THEN }
  | "else" { ELSE }
  | "let" { LET }
  | "var" { VAR }
  | "while" { WHILE }
  | "for" { FOR }
  | "do" { DO }
  | "from" { FROM }
  | "to" { TO }
  | "borrow" { BORROW }
  | "return" { RETURN }
  | "skip" { SKIP }
  | "Free" { UNIVERSE_FREE }
  | "Linear" { UNIVERSE_LINEAR }
  | "Type" { UNIVERSE_TYPE }
  | "Region" { UNIVERSE_REGION }
  | "pragma" { PRAGMA }
  | "sizeof" { SIZEOF }
  (* Symbols *)
  | ";" { SEMI }
  | "," { COMMA }
  | "." { PERIOD }
  | ":" { COLON }
  | "->" { HYPHEN_RIGHT }
  | "=>" { RIGHT_ARROW }
  | ":=" { ASSIGN }
  | "!" { DEREF }
  (* Strings and docstrings. The rule that reads the rest of the string moves
     the start of the token to its last lexeme, the closing quote, so the start
     is put back: the span of a string constant begins at its opening quote. *)
  | "\"\"\"" { let start = lexbuf.lex_start_p in let token = read_triple_string start [] lexbuf in lexbuf.lex_start_p <- start; token }
  | '"' { let start = lexbuf.lex_start_p in let token = read_string start [] lexbuf in lexbuf.lex_start_p <- start; token }
  (* Identifiers and constants *)
  | "nil" { NIL }
  | "true" { TRUE }
  | "false" { FALSE }
  | float_constant { FLOAT_CONSTANT (Lexing.lexeme lexbuf) }
  | dec_constant { DEC_CONSTANT (Lexing.lexeme lexbuf) }
  | hex_constant { HEX_CONSTANT (Lexing.lexeme lexbuf) }
  | bin_constant { BIN_CONSTANT (Lexing.lexeme lexbuf) }
  | oct_constant { OCT_CONSTANT (Lexing.lexeme lexbuf) }
  (* A character constant is its code. `'''` is the quote character. *)
  | '\'' (ascii_char as c) '\'' { CHAR_CONSTANT (Lexing.lexeme lexbuf, Char.code c) }
  | "'\\n'" { CHAR_CONSTANT (Lexing.lexeme lexbuf, 10) }
  | "'\\r'" { CHAR_CONSTANT (Lexing.lexeme lexbuf, 13) }
  | "'\\t'" { CHAR_CONSTANT (Lexing.lexeme lexbuf, 9) }
  | "'\\\\'" { CHAR_CONSTANT (Lexing.lexeme lexbuf, 92) }
  | identifier { IDENTIFIER (Lexing.lexeme lexbuf) }
  (* Specials *)
  | "@embed" { EMBED }
  (* etc. *)
  | whitespace { token lexbuf }
  | newline { new_line lexbuf; token lexbuf }
  | eof { EOF }
  (* The error quotes a character of more than one byte whole. Quoted by its
     first byte alone, the error would not be UTF-8 (issue #227). *)
  | first_byte_of_utf8_character_of_many_bytes utf8_continuation_byte* | _ {
    parse_error (AtSpan (Span.from_lexbuf lexbuf)) (InvalidCharacter (Lexing.lexeme lexbuf))
  }

(* `pieces` holds the text of the literal read so far, last piece first.
   Each literal starts from the empty list, so nothing is left over from the
   literal before it or from a file that ended inside one. *)
(* `opening_quote` is where the literal starts. A literal that the file ends
   inside is reported from there: the cause is the quote that nothing closes,
   not the end of the file (issue #172). *)
and read_string opening_quote pieces = parse
  | '"' { STRING_CONSTANT (literal_text pieces) }
  | '\\' '"' { read_string opening_quote ("\"" :: pieces) lexbuf }
  | '\\' '\\' { read_string opening_quote ("\\\\" :: pieces) lexbuf }
  | '\n' { new_line lexbuf; read_string opening_quote ("\n" :: pieces) lexbuf }
  | [^ '"'] { read_string opening_quote (Lexing.lexeme lexbuf :: pieces) lexbuf }
  | eof { lexbuf.lex_start_p <- opening_quote; parse_error (AtSpan (Span.from_lexbuf lexbuf)) StringEof }
  | _ { parse_error (AtSpan (Span.from_lexbuf lexbuf)) (StringInvalidCharacter (Lexing.lexeme lexbuf)) }

and read_triple_string opening_quote pieces = parse
  | "\"\"\"" { TRIPLE_STRING_CONSTANT (literal_text pieces) }
  | '\n' { new_line lexbuf; read_triple_string opening_quote ("\n" :: pieces) lexbuf }
  | '\\' "\"\"\"" { read_triple_string opening_quote ("\"\"\"" :: pieces) lexbuf }
  | '\\' '\\' { read_triple_string opening_quote ("\\\\" :: pieces) lexbuf }
  | eof { lexbuf.lex_start_p <- opening_quote; parse_error (AtSpan (Span.from_lexbuf lexbuf)) TripleStringEof }
  | _ { read_triple_string opening_quote (Lexing.lexeme lexbuf :: pieces) lexbuf }
