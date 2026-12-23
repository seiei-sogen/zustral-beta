(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Common

(* Types *)

type builtin_type =
  | Unit
  | Bool
  | Nat8
  | Nat16
  | Nat32
  | Nat64
  | Int8
  | Int16
  | Int32
  | Int64
  | ByteSize
  | Index
  | Float32
  | Float64
  | Decimal
  | Static
  | Fn

let type_name (t: builtin_type): string =
  match t with
  | Unit -> "Unit"
  | Bool -> "Bool"
  | Nat8 -> "Nat8"
  | Nat16 -> "Nat16"
  | Nat32 -> "Nat32"
  | Nat64 -> "Nat64"
  | Int8 -> "Int8"
  | Int16 -> "Int16"
  | Int32 -> "Int32"
  | Int64 -> "Int64"
  | ByteSize -> "ByteSize"
  | Index -> "Index"
  | Float32 -> "Float32"
  | Float64 -> "Float64"
  | Decimal -> "Decimal"
  | Static -> "Static"
  | Fn -> "Fn"

(* `type_name` is the table. This list makes it searchable by name. A
   constructor missing from it is a type the parser never recognises. *)
let builtin_types: builtin_type list = [
    Unit; Bool;
    Nat8; Nat16; Nat32; Nat64;
    Int8; Int16; Int32; Int64;
    ByteSize; Index;
    Float32; Float64;
    Decimal;
    Static;
    Fn
  ]

let type_of_name (name: string): builtin_type option =
  List.find_opt (fun t -> String.equal (type_name t) name) builtin_types

let read_ref_name: string = "&"
let write_ref_name: string = "&!"
let span_name: string = "Span"
let span_mut_name: string = "Span!"

(* Modules *)

let pervasive_module: string = "Zustral.Pervasive"
let memory_module: string = "Zustral.Memory"
let decimal_module: string = "Zustral.Decimal"

(* The module the monomorphs of exported functions are generated in, and the
   C unit that holds the wrappers of those functions. *)
let wrappers_module: string = "Zustral.Wrappers"
let wrappers_unit_name: string = "Wrappers"

(* Zustral.Memory *)

let address_name: string = "Address"
let pointer_name: string = "Pointer"

(* Zustral.Decimal *)

let divide_name: string = "divide"
let checked_divide_name: string = "checkedDivide"
let multiply_name: string = "multiply"
let checked_multiply_name: string = "checkedMultiply"
let widen_name: string = "widen"
let exact_name: string = "exact"
let checked_exact_name: string = "checkedExact"
let round_name: string = "round"
let checked_round_name: string = "checkedRound"
let approximate_name: string = "approximate"

let rounded_operation_function_name (operator: decimal_rounded_operator) (failure: decimal_failure): string =
  match (operator, failure) with
  | (DivideAndRound, StopsTheProgram) -> "divideOrStop"
  | (DivideAndRound, GivesNone) -> "divideOrNone"
  | (MultiplyAndRound, StopsTheProgram) -> "multiplyOrStop"
  | (MultiplyAndRound, GivesNone) -> "multiplyOrNone"

let checked_add_name: string = "checkedAdd"
let checked_subtract_name: string = "checkedSubtract"

let checked_sum_function_name (operator: decimal_additive_operator): string =
  match operator with
  | AddDecimals -> "addOrNone"
  | SubtractDecimals -> "subtractOrNone"

let parse_name: string = "parse"
let parse_function_name: string = "parseOrNone"

(* Zustral.Pervasive *)

let option_name: string = "Option"
let abort_name: string = "abort"
let root_capability_name: string = "RootCapability"
let exit_code_name: string = "ExitCode"
let exit_success_name: string = "ExitSuccess"
let exit_failure_name: string = "ExitFailure"
let trapping_arithmetic_name: string = "TrappingArithmetic"
let printable_name: string = "Printable"

let arithmetic_method_name (op: arithmetic_operator): string =
  match op with
  | Add -> "trappingAdd"
  | Subtract -> "trappingSubtract"
  | Multiply -> "trappingMultiply"
  | Divide -> "trappingDivide"

let modular_divide_method_name: string = "modularDivide"
let remainder_method_name: string = "rem"

let pervasive_import_names: string list = [
    option_name;
    "Some";
    "None";
    "Either";
    "Left";
    "Right";
    abort_name;
    "spanLength";
    "spanWriteLength";
    root_capability_name;
    "surrenderRoot";
    exit_code_name;
    exit_success_name;
    exit_failure_name;
    "maximum_nat8";
    "maximum_nat16";
    "maximum_nat32";
    "maximum_nat64";
    "minimum_int8";
    "minimum_int16";
    "minimum_int32";
    "minimum_int64";
    "maximum_int8";
    "maximum_int16";
    "maximum_int32";
    "maximum_int64";
    "minimum_bytesize";
    "maximum_bytesize";
    "minimum_index";
    "maximum_index";
    trapping_arithmetic_name;
    arithmetic_method_name Add;
    arithmetic_method_name Subtract;
    arithmetic_method_name Multiply;
    arithmetic_method_name Divide;
    "ModularArithmetic";
    "modularAdd";
    "modularSubtract";
    "modularMultiply";
    modular_divide_method_name;
    "BitwiseOperations";
    "bitwiseAnd";
    "bitwiseOr";
    "bitwiseXor";
    "bitwiseNot";
    printable_name;
    "print";
    "PrintableSpanElement";
    "printSpan";
    "printLn";
    "argumentCount";
    "nthArgument";
    "ToNat8";
    "toNat8";
    "ToNat16";
    "toNat16";
    "ToNat32";
    "toNat32";
    "ToNat64";
    "toNat64";
    "ToInt8";
    "toInt8";
    "ToInt16";
    "toInt16";
    "ToInt32";
    "toInt32";
    "ToInt64";
    "toInt64";
    "ToIndex";
    "toIndex";
    "ToFloat32";
    "toFloat32";
    "ToFloat64";
    "toFloat64";
    "Remainder";
    remainder_method_name
  ]

(* Pragmas *)

let foreign_import_pragma_name: string = "Foreign_Import"
let foreign_export_pragma_name: string = "Foreign_Export"
let unsafe_module_pragma_name: string = "Unsafe_Module"
let external_name_argument: string = "External_Name"

(* Names the compiler makes up *)

let fake_parameter_name: string = "fake"
