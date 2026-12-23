(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_core
open Zustral_core.Identifier
open Zustral_core.Common
open Zustral_core.Type
open Zustral_core.Error
open Zustral_core.Stages.AstDB
open Zustral_core.Stages.Tast
module TypeCheckExpr = Zustral_core.TypeCheckExpr

let example: module_name = make_mod_name "Example"

let named (name: string): qident =
  make_qident (example, make_ident name, make_ident name)

let int32: ty = Integer (Signed, Width32)

(* The context of an expression in the body of a function of this module:

       module Example is
           generic [T: Free]
           function make(): T;
       end module.

   with the local variables `x: Int32` and `isZero: Fn[Int32]: Bool`. *)
let ctx: TypeCheckExpr.expr_ctx =
  let (env, mod_id) =
    Env.add_module Env.empty_env {
        name = example;
        body_name_span = Zustral_core.Span.empty_span;
        imported_instances = InstanceIdSet.InstanceIdSet.empty;
        imported_symbols = []
      }
  in
  let t: TypeParameter.type_parameter =
    TypeParameter.make_typaram (make_ident "T", FreeUniverse, named "make", [])
  in
  let (env, _) =
    Env.register NoSpan env (EnvTypes.NewFunction {
        mod_id;
        span = Zustral_core.Span.empty_span;
        vis = VisPublic;
        name = make_ident "make";
        docstring = Docstring "";
        typarams = TypeParameters.typarams_from_list Error.NoSpan [t];
        value_params = [];
        rt = TyVar (TypeParameter.typaram_to_tyvar t);
        impl = BodyNotAttached
      })
  in
  let lexenv: LexEnv.lexenv =
    LexEnv.push_vars NoSpan LexEnv.empty_lexenv [
        (make_ident "x", int32, LexEnv.VarLocal Immutable);
        (make_ident "isZero", FnPtr ([int32], Boolean), LexEnv.VarLocal Immutable)
      ]
  in
  TypeCheckExpr.make_ctx NoSpan example env RegionMap.empty_region_map TypeParameters.empty_typarams lexenv

let three_hundred: NumberLiteral.int_literal = NumberLiteral.of_decimal "300"

let call_make: aexpr = FunctionCall (Span.empty_span, named "make", Positional [])

(* The error the function stops with. *)
let error_of (f: unit -> texpr): error option =
  match f () with
  | _ -> None
  | exception Zustral_error (ZustralError { error; _ }) -> Some error

let test_literal _ =
  let literal: aexpr = IntConstant three_hundred in
  assert_equal (TIntConstant three_hundred) (TypeCheckExpr.infer ctx literal);
  (* A literal that is checked stays a literal: it has to fit the type, and
     nothing records which type it was checked against. *)
  assert_equal (TIntConstant three_hundred) (TypeCheckExpr.check ctx literal (Integer (Unsigned, Width16)));
  assert_equal
    (Some (Type (IntegerDoesNotFit { literal = three_hundred; ty = Integer (Unsigned, Width8) })))
    (error_of (fun () -> TypeCheckExpr.check ctx literal (Integer (Unsigned, Width8))));
  assert_equal
    (Some (Type (TypeMismatch { expected = Boolean; actual = Integer (Signed, Width32) })))
    (error_of (fun () -> TypeCheckExpr.check ctx literal Boolean))

let test_variable _ =
  let x: aexpr = Variable (named "x") in
  assert_equal (TLocalVar (make_ident "x", int32)) (TypeCheckExpr.infer ctx x);
  assert_equal (TLocalVar (make_ident "x", int32)) (TypeCheckExpr.check ctx x int32);
  assert_equal
    (Some (Type (TypeMismatch { expected = Boolean; actual = int32 })))
    (error_of (fun () -> TypeCheckExpr.check ctx x Boolean))

let test_function_pointer_call _ =
  let call: aexpr = FunctionCall (Span.empty_span, named "isZero", Positional [Variable (named "x")]) in
  let expected: texpr = TFptrCall (make_ident "isZero", [int32], [TImplicitCast (TLocalVar (make_ident "x", int32), int32)], Boolean) in
  assert_equal expected (TypeCheckExpr.infer ctx call);
  assert_equal expected (TypeCheckExpr.check ctx call Boolean)

(* Nothing in `make()` says what `T` is. Only the type the call is checked
   against does. *)
let test_call_that_needs_the_expected_type _ =
  assert_equal
    (Some (Type (UnconstrainedGenericFunction (make_ident "make"))))
    (error_of (fun () -> TypeCheckExpr.infer ctx call_make));
  (match TypeCheckExpr.check ctx call_make int32 with
   | TFuncall (_, name, [], rt, _, _) ->
      assert_bool "the callable is make" (equal_qident name (named "make"));
      assert_equal int32 rt
   | _ ->
      assert_failure "not a call of make")

(* The expected type goes no further than the expression it is given to: the
   operand of a comparison is inferred. *)
let test_expected_type_stops_at_operands _ =
  let comparison: aexpr = Comparison (Equal, call_make, Variable (named "x")) in
  assert_equal
    (Some (Type (UnconstrainedGenericFunction (make_ident "make"))))
    (error_of (fun () -> TypeCheckExpr.check ctx comparison Boolean))

(* An annotation gives a literal its type with a cast, which a place that
   expects a type does not. `e : T` and the type of a `let` are the same
   annotation. *)
let test_annotation _ =
  let literal: aexpr = IntConstant three_hundred
  and nat16: ty = Integer (Unsigned, Width16) in
  let nat16_spec: qtypespec =
    let name: identifier = make_ident (BuiltInNames.type_name BuiltInNames.Nat16) in
    Stages.Ast.QTypeSpecifier (make_qident (BuiltIn.pervasive_module_name, name, name), [])
  in
  assert_equal (TCast (TIntConstant three_hundred, nat16)) (TypeCheckExpr.check_annotated ctx literal nat16);
  assert_equal (TCast (TIntConstant three_hundred, nat16)) (TypeCheckExpr.infer ctx (Typecast (literal, nat16_spec)));
  assert_equal
    (Some (Type (IntegerDoesNotFit { literal = three_hundred; ty = Integer (Unsigned, Width8) })))
    (error_of (fun () -> TypeCheckExpr.check_annotated ctx literal (Integer (Unsigned, Width8))));
  (* An expression that is not a literal has to have the type, and stays as it is. *)
  let x: aexpr = Variable (named "x") in
  assert_equal (TLocalVar (make_ident "x", int32)) (TypeCheckExpr.check_annotated ctx x int32);
  assert_equal
    (Some (Type (CastInvalid { target = Boolean; source = int32 })))
    (error_of (fun () -> TypeCheckExpr.check_annotated ctx x Boolean))

(* The type checker reads how a literal was written (issue #38), also under a
   `-`, which the abstraction pass reads into the literal
   (LiteralTyping.negation_of_operand). The passes between the abstraction
   pass and the type checker leave a literal as it is. *)
let checked_literal_of_text (text: string) (ty: ty): texpr =
  let imports: Imports.import_map = Imports.empty_map example SafeModule in
  match AbstractionPass.abs_expr NoSpan imports (ParserInterface.parse_expr text) with
  | Stages.Ast.IntConstant literal -> TypeCheckExpr.check ctx (IntConstant literal) ty
  | Stages.Ast.FloatConstant literal -> TypeCheckExpr.check ctx (FloatConstant literal) ty
  | _ -> assert_failure (text ^ " is not a literal after the abstraction pass")

let test_literal_form_reaches_the_type_checker _ =
  let int64: ty = Integer (Signed, Width64) in
  let check_int (text: string) (written: string) (radix: NumberLiteral.radix) (value: int) =
    match checked_literal_of_text text int64 with
    | TIntConstant literal ->
       assert_equal ~msg:text written literal.written;
       assert_equal ~msg:text radix literal.radix;
       assert_equal ~msg:text ~cmp:Z.equal (Z.of_int value) literal.value
    | _ -> assert_failure (text ^ " is not an integer literal to the type checker")
  in
  check_int "#xFF" "#xFF" Hexadecimal 255;
  check_int "-#xFF" "-#xFF" Hexadecimal (-255);
  check_int "-(-#xFF)" "#xFF" Hexadecimal 255;
  check_int "-#b101" "-#b101" Binary (-5);
  check_int "-#o17" "-#o17" Octal (-15);
  check_int "-'a'" "-'a'" Character (-97);
  check_int "-1'000" "-1'000" Decimal (-1000);
  let check_float (text: string) (written: string) (fraction_digits: int) (has_exponent: bool) =
    match checked_literal_of_text text DoubleFloat with
    | TFloatConstant literal ->
       assert_equal ~msg:text written literal.written;
       assert_equal ~msg:text fraction_digits literal.fraction_digits;
       assert_equal ~msg:text has_exponent literal.has_exponent
    | _ -> assert_failure (text ^ " is not a float literal to the type checker")
  in
  check_float "-1.50" "-1.50" 2 false;
  check_float "-1.5e3" "-1.5e3" 1 true

let suite =
  "TypeCheckExpr" >::: [
      "the form of a literal reaches the type checker" >:: test_literal_form_reaches_the_type_checker;
      "a literal" >:: test_literal;
      "a variable" >:: test_variable;
      "a call through a function pointer" >:: test_function_pointer_call;
      "a call that needs the expected type" >:: test_call_that_needs_the_expected_type;
      "the expected type stops at operands" >:: test_expected_type_stops_at_operands;
      "an annotation" >:: test_annotation
    ]

let _ = run_test_tt_main suite
