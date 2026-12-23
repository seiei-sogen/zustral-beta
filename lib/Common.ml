(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
(** Simple types used throughout the codebase. *)

(** The four arithmetic operators. *)
type arithmetic_operator =
  | Add
  | Subtract
  | Multiply
  | Divide

(** The operators that take two values of one Decimal type and give a value of
    that type, or stop the program when it does not fit. *)
type decimal_additive_operator =
  | AddDecimals
  | SubtractDecimals

(** What an operation on Decimals does when it fails. *)
type decimal_failure =
  | StopsTheProgram
  | GivesNone

(** The operators that take two operands and a rounding mode, and round the
    exact result once: `divide` and `multiply`. `checkedDivide` and
    `checkedMultiply` are the forms that give `None`. *)
type decimal_rounded_operator =
  | DivideAndRound
  | MultiplyAndRound

(** The conversions of Decimals. `checkedExact` and `checkedRound` are the
    forms that give `None`. *)
type decimal_conversion =
  | Widen
  | Exact of decimal_failure
  | Round of decimal_failure
  | Approximate

(** The operations of the module Zustral.Decimal, which the type checker gives
    their types. *)
type decimal_operation =
  | RoundedOperation of decimal_rounded_operator * decimal_failure
  | DecimalConversion of decimal_conversion
  | CheckedSum of decimal_additive_operator
  | ParseDecimal

(** The comparison operators. *)
type comparison_operator =
  | Equal
  | NotEqual
  | LessThan
  | LessThanOrEqual
  | GreaterThan
  | GreaterThanOrEqual

(** The type of documentation strings. *)
type docstring = Docstring of string

(** The type of declaration pragmas. *)
type pragma =
  | ForeignImportPragma of string
  | ForeignExportPragma of string
  | UnsafeModulePragma

(** Whether a variable is immutable or mutable. *)
type mutability =
  | Immutable
  | Mutable

(** Whether a reference is a read reference or a write reference. *)
type borrowing_mode =
  | ReadBorrow
  | WriteBorrow

(** Whether a borrow statement is borrowing as read, write, or reborrow. *)
type borrow_stmt_kind =
  | Read
  | Write
  | Reborrow

(** Which of the two bounds of a `for` loop: the first value of the loop
    variable, or the last. *)
type loop_bound =
  | InitialLoopBound
  | FinalLoopBound

(** Whether a module is safe or unsafe. *)
type module_kind =
  | SafeModule
  | UnsafeModule

(** The visibility of a type: public, opaque, or private. *)
type type_vis =
  | TypeVisPublic
  | TypeVisOpaque
  | TypeVisPrivate

(** The visibility of another declaration: public or private. *)
type vis =
  | VisPublic
  | VisPrivate
