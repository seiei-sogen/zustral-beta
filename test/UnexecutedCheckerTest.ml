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
open Zustral_core.Stages.Tast
module A = Zustral_core.Stages.AstDB
module Linked = Zustral_core.Stages.Linked

(* The type checker and the checks around it, given values that the stages
   before them never make: a syntax tree of a shape the lifting and desugaring
   passes do not produce, a typed tree that uses a variable as the type checker
   would not let it, an expression kind in a place no program puts it. *)

open Outcome.Syntax

let get (outcome: 'a Outcome.t): 'a =
  match outcome with
  | Ok v -> v
  | Error (first, rest) ->
     assert_failure (String.concat "\n" (List.map render_error_to_plain (first :: rest)))

(* The one error of a failed result. *)
let the_error (outcome: 'a Outcome.t): error =
  match outcome with
  | Ok _ -> assert_failure "the stage did not fail"
  | Error (ZustralError { error; _ }, []) -> error
  | Error _ -> assert_failure "the stage failed with more than one error"

(* The error a function stops with. *)
let raised (f: unit -> 'a): error =
  match f () with
  | _ -> assert_failure "no error was raised"
  | exception Zustral_error (ZustralError { error; _ }) -> error

(* The stages before the type checker, on a module body. *)
let front (env: Env.env) (code: string): (Env.env * Linked.linked_module) Outcome.t =
  let* cb = ParserInterface.parse_module_body code "Test.zum" in
  let (Cst.ConcreteModuleBody (mn, name_span, kind, doc, imports, decls)) = cb in
  let cb = Cst.ConcreteModuleBody (mn, name_span, kind, doc, BuiltIn.pervasive_imports :: imports, decls) in
  let* combined = CombiningPass.body_as_combined env cb in
  let* returning = ReturnCheck.check_ends_in_return combined in
  let* (env, small) = Env.with_supply env (fun supply -> DesugaringPass.desugar supply returning) in
  ExtractionPass.extract env small

(* The declarations of Zustral.Pervasive, which the module below uses. *)
let pervasive: Env.env Lazy.t =
  lazy (get (
    let* ci = ParserInterface.parse_module_int BuiltInModules.pervasive_interface_source "" in
    let* cb = ParserInterface.parse_module_body BuiltInModules.pervasive_body_source "" in
    let* combined = CombiningPass.combine Env.empty_env ci cb in
    let* returning = ReturnCheck.check_ends_in_return combined in
    let* (env, small) = Env.with_supply Env.empty_env (fun supply -> DesugaringPass.desugar supply returning) in
    let* (env, _) = ExtractionPass.extract env small in
    Ok env))

let test_mod: module_name = make_mod_name "Test"

let q (name: string): qident = make_qident (test_mod, make_ident name, make_ident name)

let i = make_ident

let builtin_spec (t: BuiltInNames.builtin_type): Stages.Ast.qtypespec =
  let name: identifier = make_ident (BuiltInNames.type_name t) in
  Stages.Ast.QTypeSpecifier (make_qident (BuiltIn.pervasive_module_name, name, name), [])

let int32: ty = Integer (Signed, Width32)
let int32_spec: Stages.Ast.qtypespec = builtin_spec BuiltInNames.Int32
let static: ref_region = RefRegion Region.static_region

let source: string = {|
module body Test is
    constant c: Int32 := 0;

    record Box: Free is
        value: Int32;
    end;

    union Shape: Free is
        case Dot;
    end;

    typeclass Describe(T: Free) is
        method describe(value: T): Int32;
    end;

    typeclass Show(T: Type) is
        method show(value: T): Int32;
    end;

    instance Describe(Int32) is
        method describe(value: Int32): Int32 is
            return value;
        end;
    end;

    function f(): Int32 is
        return 0;
    end;
end module body.
|}

type world = {
    env: Env.env;
    linked: Linked.linked_module;
    mod_id: Id.mod_id;
    c_id: Id.constant_id;
    f_id: Id.function_id;
    box_id: Id.record_id;
    shape_id: Id.union_id;
    describe_id: Id.typeclass_id;
    meth_id: Id.ins_meth_id;
    (* A type variable `T: Free` that implements Describe. *)
    tyvar: ty;
  }

let world: world Lazy.t =
  lazy (
    let (env, linked) = get (front (Lazy.force pervasive) source) in
    let (Linked.LinkedModule { decls; mod_id; _ }) = linked in
    let pick f = match List.find_map (fun (_, decl) -> f decl) decls with Some x -> x | None -> assert_failure "missing declaration" in
    let c_id = pick (function Linked.LConstant (id, _, _, _, _, _) -> Some id | _ -> None)
    and f_id = pick (function Linked.LFunction (id, _, _, _, _, _, _, _, _) -> Some id | _ -> None)
    and box_id = pick (function Linked.LRecord (id, _, _, _, _, _, _) -> Some id | _ -> None)
    and shape_id = pick (function Linked.LUnion (id, _, _, _, _, _, _) -> Some id | _ -> None)
    and describe_id = pick (function Linked.LTypeclass (id, _, n, _, _, _) when n = i "Describe" -> Some id | _ -> None)
    and meth_id = pick (function Linked.LInstance (_, _, _, _, _, [Linked.LMethodDef (id, _, _, _, _, _)], _) -> Some id | _ -> None) in
    let tyvar: ty = TyVar (TypeVariable (i "T", FreeUniverse, q "f", [make_sident test_mod (i "Describe")], StandsForItself)) in
    (* Constants of types no constant of a program has. *)
    let constant env name ty =
      fst (Env.register NoSpan env (EnvTypes.NewConstant { mod_id; span = Span.empty_span; vis = VisPublic; name = i name; ty; docstring = Docstring "" }))
    in
    let box: ty = NamedType (q "Box", Id.RecordTypeId box_id, [], FreeUniverse) in
    let env = constant env "generic" tyvar in
    let env = constant env "refref" (ReadRef (ReadRef (box, static), static)) in
    { env; linked; mod_id; c_id; f_id; box_id; shape_id; describe_id; meth_id; tyvar })

let box (): ty =
  let w = Lazy.force world in
  NamedType (q "Box", Id.RecordTypeId w.box_id, [], FreeUniverse)

(* LiteralTyping *)

let one: NumberLiteral.int_literal = NumberLiteral.of_decimal "1"
let half: NumberLiteral.float_literal = NumberLiteral.of_float "0.5"
let decimal_7_2: PrecisionAndScaleOfDecimal.t =
  Result.get_ok (PrecisionAndScaleOfDecimal.of_integers ~precision:(Z.of_int 7) ~scale:(Z.of_int 2))

let every_aexpr: A.aexpr list =
  let x = A.Variable (q "x") in
  [A.NilConstant; A.BoolConstant true; A.IntConstant one; A.FloatConstant half;
   A.StringConstant (Escape.escape_string NoSpan "s"); x; A.Temporary (i "t");
   A.FunctionCall (Span.empty_span, q "f", A.Positional []); A.ArithmeticExpression (Span.empty_span, Add, x, x); A.ArithmeticNegation (Span.empty_span, x);
   A.Comparison (Equal, x, x); A.Conjunction (x, x); A.Disjunction (x, x); A.Negation x;
   A.IfExpression (x, x, x); A.Embed (int32_spec, "1", []); A.Deref x; A.Typecast (x, int32_spec);
   A.SizeOf int32_spec; A.SlotAccessor (x, i "value"); A.PointerSlotAccessor (x, i "value");
   A.ArrayIndex (Span.empty_span, x, x)]

let test_numeric_literal _ =
  List.iter (fun e ->
      let expected = (match e with A.IntConstant _ | A.FloatConstant _ -> true | _ -> false) in
      assert_equal expected (LiteralTyping.is_numeric_literal e))
    every_aexpr

(* The rules of docs/decimal.md, sections 3.3 and 4.3. A program shows the
   answer only through the type that reaches the expression. *)
let test_expression_whose_type_the_place_decides _ =
  let open ExpressionWhoseTypeThePlaceDecides in
  let place_decides_type = place_decides_type (equal_qident (q "divide")) in
  let literal = A.IntConstant one and x = A.Variable (q "x") in
  let negation e = A.ArithmeticNegation (Span.empty_span, e)
  and arithmetic op l r = A.ArithmeticExpression (Span.empty_span, op, l, r) in
  let branches t e = A.IfExpression (x, t, e) in
  List.iter (fun e ->
      let expected = LiteralTyping.is_numeric_literal e in
      assert_equal expected (is_made_of_literals e);
      assert_equal expected (place_decides_type e))
    every_aexpr;
  List.iter (fun (made_of_literals, decided_by_place, e) ->
      assert_equal made_of_literals (is_made_of_literals e);
      assert_equal decided_by_place (place_decides_type e))
    [(true, true, negation (arithmetic Divide literal (A.FloatConstant half)));
     (true, true, arithmetic Multiply literal literal);
     (false, true, arithmetic Subtract literal (branches literal x));
     (false, true, negation (branches x literal));
     (false, true, A.FunctionCall (Span.empty_span, q "divide", A.Positional []));
     (false, false, arithmetic Add literal x);
     (false, false, arithmetic Multiply literal (branches literal literal));
     (false, false, branches x x)];
  let calls_operation_typed_by_place = calls_operation_typed_by_place (equal_qident (q "divide")) in
  let call = A.FunctionCall (Span.empty_span, q "divide", A.Positional []) in
  List.iter (fun e -> assert_equal false (calls_operation_typed_by_place e)) every_aexpr;
  List.iter (fun (expected, e) -> assert_equal expected (calls_operation_typed_by_place e))
    [(true, call);
     (true, negation (branches literal call));
     (true, arithmetic Subtract literal (branches call x));
     (false, arithmetic Multiply call call);
     (false, branches literal literal)]

let test_decimal_is_not_numeric _ =
  assert_equal false (TypeSystem.is_numeric (Decimal decimal_7_2))

(* One expression of each kind the type checker makes. *)
let every_texpr (): texpr list =
  let w = Lazy.force world in
  let x = TLocalVar (i "x", int32) in
  [TNilConstant; TBoolConstant true; TIntConstant one; TFloatConstant half;
   TDecimalConstant (decimal_7_2, Z.of_int 150); TStringConstant (Escape.escape_string NoSpan "s"); TConstVar (w.c_id, int32);
   TParamVar (i "p", int32); x; TFunVar (w.f_id, FnPtr ([], int32), TypeBindings.empty_bindings);
   TTemporary (i "t", int32); TFuncall (w.f_id, q "f", [], int32, TypeBindings.empty_bindings, []);
   TMethodCall (Span.empty_span, w.meth_id, q "describe", TypeParameters.empty_typarams, [x], int32, TypeBindings.empty_bindings, [0]);
   TVarMethodCall { span = Span.empty_span; typeclass_id = w.describe_id; params = [];
                    method_name = q "describe"; args = []; written_order = []; dispatch_ty = w.tyvar; rt = int32;
                    bindings = TypeBindings.empty_bindings };
   TFptrCall (i "fp", [], [], int32); TCast (x, int32); TImplicitCast (x, int32);
   TComparison (Equal, x, x); TConjunction (x, x); TDisjunction (x, x); TNegation x; TArithmeticNegation (Span.empty_span, x);
   TDecimalAdditive (Span.empty_span, AddDecimals, decimal_7_2, x, x); TDecimalProduct (decimal_7_2, x, x);
   TIfExpression (x, x, x); TRecordConstructor (box (), [(i "value", x)]);
   TUnionConstructor { union_id = w.shape_id; type_name = q "Shape"; tyargs = []; universe = FreeUniverse;
                       case_name = i "Dot"; args = [] };
   TSlotAccessor (x, i "value", int32); TPointerSlotAccessor (x, i "value", int32);
   TArrayIndex (Span.empty_span, x, x, int32, static, ReadBorrow); TSpanIndex (Span.empty_span, x, x, int32, static, ReadBorrow);
   TEmbed (int32, "1", []); TDeref (x, int32); TSizeOf int32]

let int_literals: texpr list =
  [TIntConstant one; TImplicitCast (TIntConstant one, int32)]

let float_literals: texpr list =
  [TFloatConstant half; TImplicitCast (TFloatConstant half, DoubleFloat)]

let annotated_literals: texpr list =
  [TCast (TIntConstant one, int32); TCast (TFloatConstant half, DoubleFloat)]

(* In a place that expects a number type, a literal of that kind is typed by
   the place, also under a cast the type checker added, and nothing else is.
   An annotated literal has the type of its annotation, which has to be the
   type of the place, as for any other value (issue #163). *)
let test_literal_matches _ =
  List.iter (fun e ->
      assert_equal (List.mem e int_literals) (LiteralTyping.literal_matches NoSpan int32 e);
      assert_equal (List.mem e float_literals) (LiteralTyping.literal_matches NoSpan DoubleFloat e))
    (every_texpr () @ int_literals @ float_literals @ annotated_literals)

(* An annotation types a bare literal only. *)
let test_annotation_types_literal _ =
  List.iter (fun e ->
      assert_equal (e = TIntConstant one) (LiteralTyping.annotation_types_literal NoSpan int32 e);
      assert_equal (e = TFloatConstant half) (LiteralTyping.annotation_types_literal NoSpan SingleFloat e))
    (every_texpr () @ int_literals @ float_literals @ annotated_literals)

(* The signed widths of sizes and indices: the type parser makes both
   unsigned, the bounds are there all the same. A byte size is a `size_t`,
   so its bounds are those of an index (issue #144). *)
let test_signed_size_widths _ =
  let fits ty n = LiteralTyping.literal_matches NoSpan ty (TIntConstant (NumberLiteral.of_decimal n)) in
  let does_not_fit ty n =
    let literal = NumberLiteral.of_decimal n in
    assert_equal (Type (IntegerDoesNotFit { literal; ty }))
      (raised (fun () -> LiteralTyping.literal_matches NoSpan ty (TIntConstant literal)))
  in
  let byte = Integer (Signed, WidthByteSize) and index = Integer (Signed, WidthIndex) in
  assert_bool "-2^63 is a signed byte size" (fits byte "-9223372036854775808");
  does_not_fit byte "9223372036854775808";
  assert_bool "2^63-1 is a signed index" (fits index "9223372036854775807");
  does_not_fit index "9223372036854775808"

(* CstUtil *)

let test_pragma_arguments _ =
  let check name pragma =
    List.iter (fun args ->
        assert_equal (Declaration (PragmaArgumentError pragma))
          (raised (fun () -> CstUtil.make_pragma (i name) args)))
      [Cst.ConcretePositionalArgs []; Cst.ConcreteNamedArgs [];
       Cst.ConcreteNamedArgs [(i BuiltInNames.external_name_argument, Cst.CNilConstant Span.empty_span)]]
  in
  check BuiltInNames.foreign_import_pragma_name ForeignImport;
  check BuiltInNames.foreign_export_pragma_name ForeignExport

(* LexEnv *)

let test_undeclared_temporary _ =
  assert_equal (Internal "Temporary variable does not exist in lexenv: t")
    (raised (fun () -> LexEnv.get_temporary_type NoSpan LexEnv.empty_lexenv (i "t")))

(* LinearityCheck *)

let sp: Span.span = Span.empty_span

let linear: ty = TyVar (TypeVariable (i "L", LinearUniverse, q "f", [], StandsForItself))

let check_linearity (params: value_parameter list) (body: tstmt): unit Outcome.t =
  let w = Lazy.force world in
  Outcome.map ignore
    (LinearityCheck.check_module_linearity
       (TypedModule (test_mod, [TFunction (w.f_id, VisPublic, i "f", TypeParameters.empty_typarams, params, int32, body, Docstring "")])))

(* A `let` of the name of a parameter: the type checker rejects it. *)
let test_name_declared_twice _ =
  assert_equal (Internal "An entry exists in the state table with this name: x")
    (the_error (check_linearity [ValueParameter (i "x", int32)] (TLet (sp, Immutable, i "x", int32, TSkip sp))))

(* An assignment to a variable that no statement declared: the type checker
   finds a variable by the name the program wrote, as this pass does. Before
   issue #163, an assignment to the nickname of an imported name reached this. *)
let test_name_not_declared _ =
  assert_equal (Internal "variable `y` not in state table. Table contents: \n\nEntries:\nx\tLinearityCheck.Unconsumed")
    (the_error (check_linearity [ValueParameter (i "x", int32)] (TAssignVar (sp, q "y", TNilConstant))))

(* The dump lists the variable changed last first. *)
let test_dump_of_two_variables _ =
  assert_equal (Internal "variable `z` not in state table. Table contents: \n\nEntries:\ny\tLinearityCheck.Unconsumed\nx\tLinearityCheck.Unconsumed")
    (the_error (check_linearity [ValueParameter (i "x", int32); ValueParameter (i "y", int32)] (TAssignVar (sp, q "z", TNilConstant))))

(* An expression that uses a variable no statement added to the table: the
   statement that declares a variable adds it. Before issue #247, the check
   skipped such a variable, and a `for` loop's variable, which was not added
   (issue #191), stopped the check only where it was borrowed. *)
let test_expression_uses_variable_missing_from_state_table _ =
  assert_equal (Internal "variable `y` not in state table. Table contents: \n\nEntries:\nx\tLinearityCheck.Unconsumed")
    (the_error (check_linearity [ValueParameter (i "x", int32)] (TDiscarding (sp, TLocalVar (i "y", int32)))))

let t: identifier = i "t"
let let_t: tstmt = TLetTmp (t, linear, TNilConstant)
let use_t: tstmt = TDiscarding (sp, TTemporary (t, linear))
let assign_t: tstmt = TAssignTmp (t, TNilConstant)

let borrow_t (mode: borrow_stmt_kind) (body: tstmt): tstmt =
  TBorrow { span = sp; original = t; rename = i "r"; region = i "R"; orig_type = linear;
            ref_type = ReadRef (linear, static); body; mode; origin = AnonymousBorrow }

let rec block (stmts: tstmt list): tstmt =
  match stmts with
  | [s] -> s
  | s :: rest -> TBlock (sp, s, block rest)
  | [] -> TSkip sp

(* Assigning a linear temporary that holds a value, also a borrowed one, loses
   that value. Assigning one that was consumed gives it a value to consume
   again. The type checker makes an AssignTmp only for the condition of a
   `while`, which is a Bool. *)
let test_assign_temporary _ =
  let unconsumed = Linearity (AssignToUnconsumed t) in
  assert_equal unconsumed (the_error (check_linearity [] (block [let_t; assign_t])));
  assert_equal unconsumed (the_error (check_linearity [] (block [let_t; borrow_t Read assign_t])));
  assert_equal unconsumed (the_error (check_linearity [] (block [let_t; borrow_t Write assign_t])));
  assert_equal (Ok ()) (check_linearity [] (block [let_t; use_t; assign_t; use_t]));
  assert_equal (Linearity (AlreadyConsumed t)) (the_error (check_linearity [] (block [let_t; use_t; use_t])));
  (* The statement that declares a temporary adds it to the table. *)
  assert_equal (Internal "variable `elsewhere` not in state table. Table contents: \n\nEntries:\n")
    (the_error (check_linearity [] (TAssignTmp (i "elsewhere", TNilConstant))))

(* A case statement without a when clause leaves the table as it was. The type
   checker makes none, because a union has a case (#163). *)
let test_case_without_when_clauses _ =
  let w = Lazy.force world in
  let case_without_whens: tstmt = TCase (sp, TNilConstant, w.shape_id, [], [], CasePlain) in
  assert_equal (Ok ()) (check_linearity [] (block [let_t; case_without_whens; use_t]))

(* TypeCheckExpr *)

let ctx_with (vars: (string * ty) list): TypeCheckExpr.expr_ctx =
  let w = Lazy.force world in
  let lexenv = LexEnv.push_vars NoSpan LexEnv.empty_lexenv
                 (List.map (fun (n, ty) -> (i n, ty, LexEnv.VarLocal Immutable)) vars) in
  TypeCheckExpr.make_ctx NoSpan test_mod w.env RegionMap.empty_region_map TypeParameters.empty_typarams lexenv

let ctx (): TypeCheckExpr.expr_ctx = ctx_with [("x", int32); ("t", int32); ("b", Boolean)]

let var (n: string): A.aexpr = A.Variable (q n)

(* Expressions an expected type does not reach are checked as they are
   inferred. A Temporary and a PointerSlotAccessor never stand where a type is
   expected in a program. *)
let test_checked_as_inferred _ =
  let ctx = ctx () in
  List.iter (fun (e, ty) -> assert_equal (TypeCheckExpr.infer ctx e) (TypeCheckExpr.check ctx e ty))
    [(A.Temporary t, int32); (A.Comparison (Equal, var "x", var "x"), Boolean);
     (A.Conjunction (var "b", var "b"), Boolean); (A.Disjunction (var "b", var "b"), Boolean);
     (A.Negation (var "b"), Boolean)];
  List.iter (fun e -> assert_equal (raised (fun () -> TypeCheckExpr.infer ctx e)) (raised (fun () -> TypeCheckExpr.check ctx e int32)))
    [A.PointerSlotAccessor (var "x", i "value"); A.ArrayIndex (Span.empty_span, var "x", A.IntConstant one)]

(* An expression in a branch next to a Decimal and `*` keeps its own type, or
   its own error, when it is no literal (docs/decimal.md, section 3.2). The
   literal in the other branch is a Decimal[1, 0], so the branches never agree. *)
let test_branch_next_to_a_decimal_and_multiply _ =
  let ctx = ctx_with [("price", Decimal decimal_7_2); ("x", int32); ("b", Boolean)] in
  let product_with_branch (branch: A.aexpr): A.aexpr =
    A.ArithmeticExpression (Span.empty_span, Multiply, var "price", A.IfExpression (var "b", branch, A.IntConstant one))
  in
  List.iter (fun e ->
      let expected: error =
        match TypeCheckExpr.infer ctx e with
        | value -> Type (IfInequal { lhs = TastUtil.get_type NoSpan value; rhs = TestUtil.decimal 1 0 })
        | exception Zustral_error (ZustralError { error; _ }) -> error
      in
      assert_equal expected (raised (fun () -> TypeCheckExpr.infer ctx (product_with_branch e))))
    (List.filter (fun e -> not (LiteralTyping.is_numeric_literal e)) every_aexpr)

let non_references (): ty list =
  [Unit; Boolean; int32; SingleFloat; DoubleFloat; TestUtil.decimal 7 2; box (); RegionTy Region.static_region;
   Span (int32, static); SpanMut (int32, static); linear; Address int32; Pointer int32; FnPtr ([], int32)]

(* `->` on an expression that is not a reference. A program's path starts with
   a borrow, which is one. *)
let test_pointer_slot_of_non_reference _ =
  List.iter (fun ty ->
      assert_equal (Generic (RefTransformNeedsRef ty))
        (raised (fun () -> TypeCheckExpr.infer (ctx_with [("v", ty)]) (A.PointerSlotAccessor (var "v", i "value")))))
    (non_references ())

(* A typeclass whose parameter is a region, which a program cannot declare. *)
let with_region_typeclass (env: Env.env): Env.env =
  let w = Lazy.force world in
  let r: TypeParameter.type_parameter = TypeParameter.make_typaram (i "R", RegionUniverse, q "Regional", []) in
  let (env, typeclass_id) =
    Env.register NoSpan env (EnvTypes.NewTypeClass {
        mod_id = w.mod_id; span = sp; vis = VisPublic; name = i "Regional"; docstring = Docstring ""; param = r }) in
  let (env, _) =
    Env.register NoSpan env (EnvTypes.NewTypeClassMethod {
        mod_id = w.mod_id; typeclass_definition_span = sp; vis = VisPublic; typeclass_id; name = i "regional"; docstring = Docstring "";
        typarams = TypeParameters.empty_typarams;
        value_params = [ValueParameter (i "value", TyVar (TypeParameter.typaram_to_tyvar r))]; rt = int32 }) in
  env

(* A method called with an argument of a type no instance can be for. *)
let test_method_of_no_instance _ =
  let w = Lazy.force world in
  let call (env: Env.env) (meth: string) (ty: ty): error =
    let lexenv = LexEnv.push_var NoSpan LexEnv.empty_lexenv (i "v") ty (LexEnv.VarLocal Immutable) in
    let ctx = TypeCheckExpr.make_ctx NoSpan test_mod env RegionMap.empty_region_map TypeParameters.empty_typarams lexenv in
    raised (fun () -> TypeCheckExpr.infer ctx (A.FunctionCall (Span.empty_span, q meth, A.Positional [var "v"])))
  in
  let no_instance typeclass ty = Type (NoSuitableInstance { typeclass = i typeclass; ty }) in
  List.iter (fun ty -> assert_equal (no_instance "Describe" ty) (call w.env "describe" ty))
    [ReadRef (int32, static); Span (int32, static); Address int32];
  List.iter (fun ty -> assert_equal (no_instance "Show" ty) (call w.env "show" ty))
    [WriteRef (int32, static); SpanMut (int32, static)];
  let region = RegionTy Region.static_region in
  assert_equal (no_instance "Regional" region) (call (with_region_typeclass w.env) "regional" region)

(* TypingPass *)

let typing ?(env: Env.env option) ?(pragmas: pragma list = []) (params: value_parameter list) (body: A.astmt): typed_decl Outcome.t =
  let w = Lazy.force world in
  let env = Option.value env ~default:w.env in
  let (Linked.LinkedModule m) = w.linked in
  let linked = Linked.LinkedModule { m with decls = [(sp, Linked.LFunction (w.f_id, VisPublic, i "f", TypeParameters.empty_typarams, params, int32, body, Docstring "", pragmas))] } in
  let* (_, TypedModule (_, decls)) = Env.with_supply env (fun supply -> TypingPass.augment_module env supply linked) in
  match decls with
  | [d] -> Ok d
  | _ -> assert_failure "not one declaration"

let params: value_parameter list = [ValueParameter (i "x", int32); ValueParameter (i "b", Boolean)]

let values: A.aexpr list = List.filter (function A.Temporary _ -> false | _ -> true) every_aexpr

(* A block is checked in order, unless its second statement assigns a
   temporary: then the assignment, which gives the temporary its type, is
   checked first. No other statement makes the order change, also not an
   assignment of a value that is not a temporary, which the lifting pass
   never leaves. *)
let test_block_order _ =
  let first = A.ADiscarding (sp, var "nowhere") in
  let expected = the_error (typing params first) in
  let seconds: A.astmt list =
    [A.ASkip sp; A.ALet (sp, Immutable, i "y", int32_spec, A.ASkip sp); A.ADestructure (sp, Immutable, [], var "x", A.ASkip sp);
     A.AInitialAssign (q "y", int32_spec, A.IntConstant one); A.AIf (sp, var "b", A.ASkip sp, A.ASkip sp);
     A.AWhen (sp, var "b", A.ASkip sp); A.ACase (sp, var "b", []); A.AWhile (sp, var "b", A.ASkip sp);
     A.AFor { span = sp; name = i "k"; initial = var "x"; final = var "x"; body = A.ASkip sp };
     A.ABlock (sp, A.ASkip sp, A.ASkip sp); A.ADiscarding (sp, var "x"); A.AReturn (sp, var "x");
     A.LetTmp (t, var "x"); A.AssignTmp (t, var "x")]
    @ List.map (fun v -> A.AAssign (sp, var "x", v)) values
    @ List.map (fun v -> A.AAssignVar (sp, q "x", v)) values
  in
  List.iter (fun second -> assert_equal expected (the_error (typing params (A.ABlock (sp, first, second))))) seconds

let body_of (decl: typed_decl): tstmt =
  match decl with
  | TFunction (_, _, _, _, _, _, body, _) -> body
  | _ -> assert_failure "not a function"

(* The statements the lifting pass puts before others, and an assignment through
   a reference, each at the end of a block, where no test program has them. A
   stage does with it what it does with the statement alone. *)
let test_statement_at_the_end_of_a_block _ =
  let module LC = Stages.AstLC in
  let module DP = Stages.AstDP in
  List.iter (fun last ->
      assert_equal (DP.ABlock (sp, DP.ASkip sp, DesugarPaths.transform_stmt last))
        (DesugarPaths.transform_stmt (LC.ABlock (sp, LC.ASkip sp, last))))
    [LC.AInitialAssign (q "x", int32_spec, LC.NilConstant); LC.LetTmp (t, LC.NilConstant);
     LC.LetLoopBound (t, InitialLoopBound, LC.NilConstant); LC.AssignTmp (t, LC.NilConstant)];
  List.iter (fun last ->
      let desugar stmt = get (Env.with_supply (Lazy.force world).env (fun supply -> Ok (DesugarBorrows.transform_stmt supply stmt))) in
      let (env, alone) = desugar last in
      assert_equal (env, A.ABlock (sp, A.ASkip sp, alone)) (desugar (DP.ABlock (sp, DP.ASkip sp, last))))
    [DP.AInitialAssign (q "x", int32_spec, DP.NilConstant); DP.LetTmp (t, DP.NilConstant);
     DP.LetLoopBound (t, InitialLoopBound, DP.NilConstant); DP.AssignTmp (t, DP.NilConstant)];
  List.iter (fun last ->
      match typing params last, typing params (A.ABlock (sp, A.ASkip sp, last)) with
      | Ok alone, Ok in_block ->
         assert_equal (TBlock (sp, TSkip sp, body_of alone)) (body_of in_block)
      | alone, in_block ->
         assert_equal (the_error alone) (the_error in_block))
    [A.AAssign (sp, var "x", var "x"); A.AInitialAssign (q "x", int32_spec, A.IntConstant one); A.LetTmp (t, var "x");
     A.LetLoopBound (t, InitialLoopBound, var "x"); A.AssignTmp (t, var "x")];
  List.iter (fun last ->
      let in_block: tstmt = block [TSkip sp; last] in
      assert_equal in_block (EvaluationOrderOfStatement.fix_evaluation_order_of_statement in_block);
      assert_equal in_block (TypeReplace.replace_tyvars_stmt TypeBindings.empty_bindings in_block);
      assert_equal (Ok ()) (check_linearity [ValueParameter (i "x", int32)] in_block))
    [TAssign (sp, TNilConstant, TNilConstant); TInitialAssign (q "x", TNilConstant)]

(* The value of an assignment that is not a temporary is typed where it
   stands, as it is when it is discarded, and has to have the type of the
   variable. The `let` assigns its initial value first: before that, nothing
   can name the variable. *)
let test_assigned_value_in_place _ =
  let initial: A.astmt = A.AInitialAssign (q "y", int32_spec, A.IntConstant one) in
  let in_let (s: A.astmt): A.astmt = A.ALet (sp, Mutable, i "y", int32_spec, A.ABlock (sp, initial, s)) in
  List.iter (fun v ->
      let assigned = typing params (in_let (A.AAssignVar (sp, q "y", v))) in
      match typing params (in_let (A.ADiscarding (sp, v))) with
      | Error _ as discarded ->
         assert_equal (the_error discarded) (the_error assigned)
      | Ok discarded ->
         (match body_of discarded with
          | TLet (_, _, _, _, TBlock (_, _, TDiscarding (_, v'))) ->
             (match assigned with
              | Ok decl ->
                 (match body_of decl with
                  | TLet (_, _, _, _, TBlock (_, _, TAssignVar (_, name, v''))) ->
                     assert_equal (i "y") (original_name name);
                     assert_equal v' v''
                  | _ -> assert_failure "not an assignment")
              | Error _ ->
                 assert_bool "only a value of another type is not assigned"
                   (TastUtil.get_type NoSpan v' <> int32))
          | _ -> assert_failure "not a discarding statement"))
    values

let all_types (): ty list =
  [Unit; Boolean; int32; SingleFloat; DoubleFloat; TestUtil.decimal 7 2; box (); RegionTy Region.static_region; ReadRef (int32, static);
   Span (int32, static); SpanMut (int32, static); linear; Address int32; Pointer int32; FnPtr ([], int32)]

(* The digits of an integer type are those of its value furthest from zero, so
   that a Decimal with as many holds every value (docs/decimal.md, section
   9.2). The type parser makes no signed byte size or index. *)
let test_digits_of_integer_type _ =
  let digits = DigitsOfIntegerType.digits_of_integer_type in
  List.iter (fun (signedness, width, furthest_from_zero) ->
      assert_equal (Some (String.length furthest_from_zero)) (digits (Integer (signedness, width))))
    [(Unsigned, Width8, "255"); (Signed, Width8, "128");
     (Unsigned, Width16, "65535"); (Signed, Width16, "32768");
     (Unsigned, Width32, "4294967295"); (Signed, Width32, "2147483648");
     (Unsigned, Width64, "18446744073709551615"); (Signed, Width64, "9223372036854775808");
     (Unsigned, WidthByteSize, "18446744073709551615"); (Signed, WidthByteSize, "9223372036854775808");
     (Unsigned, WidthIndex, "18446744073709551615"); (Signed, WidthIndex, "9223372036854775808")];
  List.iter (fun ty -> assert_equal None (digits ty))
    (WriteRef (int32, static) :: List.filter (fun ty -> ty <> int32) (all_types ()))

(* An assignment whose lvalue is not a write reference. The lvalue of a
   program's assignment is a path, which is a reference. *)
let test_assign_through_non_reference _ =
  List.iter (fun ty ->
      assert_equal (Generic (AssignToNonMutableReference ty))
        (the_error (typing [ValueParameter (i "p", ty)] (A.AAssign (sp, var "p", A.IntConstant one)))))
    (all_types ())

(* A `case` on a value whose type names a declaration that is not a union. *)
let test_case_on_non_union _ =
  let w = Lazy.force world in
  List.iter (fun name ->
      let ty = NamedType (q name, Id.RecordTypeId w.box_id, [], FreeUniverse) in
      assert_equal (Type (CaseNonUnion ty))
        (the_error (typing [ValueParameter (i "p", ty)] (A.ACase (sp, var "p", [])))))
    ["nowhere"; "c"; "Box"; "Dot"; "f"; "Describe"; "describe"]

(* A function whose body the environment holds already, which it does only
   after the type checker has run. *)
let test_function_with_stored_body _ =
  let w = Lazy.force world in
  let env = Env.store_function_body w.env w.f_id (TReturn (sp, TIntConstant one)) in
  assert_equal (TReturn (sp, TIntConstant one)) (body_of (get (typing ~env [] (A.AReturn (sp, A.IntConstant one)))))

(* Pragmas that did not make the function foreign. *)
let test_invalid_pragmas _ =
  List.iter (fun pragmas ->
      assert_equal (Declaration FunInvalidPragmas)
        (the_error (typing ~pragmas [] (A.AReturn (sp, A.IntConstant one)))))
    [[ForeignImportPragma "g"]; [UnsafeModulePragma]; [ForeignExportPragma "g"; UnsafeModulePragma]]

let typing_constant (ty: ty) (value: A.aexpr): typed_decl Outcome.t =
  let w = Lazy.force world in
  let (Linked.LinkedModule m) = w.linked in
  let id = match List.find_map (function (_, Linked.LConstant (id, _, _, _, _, _)) -> Some id | _ -> None) m.decls with
    | Some id -> id
    | None -> assert_failure "no constant" in
  let linked = Linked.LinkedModule { m with decls = [(sp, Linked.LConstant (id, VisPublic, i "c", ty, value, Docstring ""))] } in
  let* (_, TypedModule (_, decls)) = Env.with_supply w.env (fun supply -> TypingPass.augment_module w.env supply linked) in
  match decls with
  | [d] -> Ok d
  | _ -> assert_failure "not one declaration"

(* The value of a constant made from constants of types no program's constant
   has: a method call whose dispatch type is a type variable is not constant,
   a slot through a reference to a reference is. *)
let test_constant_values _ =
  assert_equal (Type ExpressionNotConstant)
    (the_error (typing_constant int32 (A.FunctionCall (Span.empty_span, q "describe", A.Positional [var "generic"]))));
  let slot = A.PointerSlotAccessor (var "refref", i "value") in
  let typed = TypeCheckExpr.infer (ctx ()) slot in
  match get (typing_constant (TastUtil.get_type NoSpan typed) slot) with
  | TConstant (_, _, _, _, value, _) -> assert_equal typed value
  | _ -> assert_failure "not a constant"

(* The value of a constant is type-checked with an empty lexical environment,
   so no program gives the predicate a parameter, a local variable, a temporary
   or a call through a function pointer, and an implicit cast is made only
   inside a call. The predicate answers for every expression all the same. *)
let test_constant_expression_of_every_expression _ =
  let int32: ty = Integer (Signed, Width32) and x: identifier = i "x" in
  assert_equal false (TastUtil.is_constant_expression (TParamVar (x, int32)));
  assert_equal false (TastUtil.is_constant_expression (TLocalVar (x, int32)));
  assert_equal false (TastUtil.is_constant_expression (TTemporary (x, int32)));
  assert_equal false (TastUtil.is_constant_expression (TFptrCall (x, [], [], int32)));
  assert_equal true (TastUtil.is_constant_expression (TImplicitCast (TNilConstant, int32)));
  assert_equal true (TastUtil.is_constant_expression (TCast (TNilConstant, int32)))

(* The rules of docs/decimal.md, sections 4.3 and 5.3, for every type and every
   expression that is not the one they look for. *)
let test_rounded_operation_on_decimals _ =
  let open RoundedOperationOnDecimals in
  let divide = i "divide" in
  List.iter (fun ty ->
      assert_equal (match ty with Decimal d -> Some d | _ -> None) (result_at_place StopsTheProgram ty);
      assert_equal None (result_at_place GivesNone ty);
      let scale () = scale_of_operand NoSpan divide (TLocalVar (i "x", ty)) in
      match ty with
      | Decimal { scale = s; _ } -> assert_equal s (scale ())
      | Integer _ -> assert_equal 0 (scale ())
      | _ -> assert_equal (Type (OperandNotDecimalOrInteger { operation = divide; ty })) (raised scale))
    (WriteRef (int32, static) :: all_types ());
  List.iter (fun e -> assert_equal false (is_literal_zero e)) every_aexpr;
  assert_equal true (is_literal_zero (A.IntConstant (NumberLiteral.of_decimal "0")))

(* The rules of docs/decimal.md, sections 4.1 and 9.1, for every type of the
   place and every type of the operand. *)
let test_rounding_of_every_type _ =
  let open ConversionOfDecimals in
  let round = i "round" in
  let to_type ty = conversion_at_place (Round StopsTheProgram) (Some ty) in
  let to_decimal = Option.get (to_type (Decimal decimal_7_2)) in
  List.iter (fun ty ->
      assert_equal (match ty with Decimal _ | Integer _ -> true | _ -> false) (Option.is_some (to_type ty));
      let converted () =
        convert NoSpan Span.empty_span round (fun _ _ -> TNilConstant) to_decimal ~operand:(TLocalVar (i "x", ty)) ~mode:[] in
      match ty with
      | Decimal _ | Integer _ | DoubleFloat -> assert_equal TNilConstant (converted ())
      | _ -> assert_equal (Type (OperandNotRoundable { operation = round; ty })) (raised converted))
    (WriteRef (int32, static) :: all_types ())

(* The rule of docs/decimal.md, section 9.2, from its definition: a type is
   widened to an integer type that holds every value of it. *)
let test_widening_to_every_integer_type _ =
  let open ConversionOfDecimals in
  let widen = i "widen" in
  let accepts (source: ty) (target: ty): bool =
    let widened () =
      convert NoSpan Span.empty_span widen (fun _ _ -> TNilConstant) (Option.get (conversion_at_place Widen (Some target))) ~operand:(TLocalVar (i "x", source)) ~mode:[] in
    match widened () with
    | TNilConstant -> true
    | _ -> assert_failure "another expression"
    | exception Error.Zustral_error _ -> false
  in
  let widen_every_type_to (signedness: signedness) (width: integer_width): unit =
    let target = Integer (signedness, width) in
    let (least, greatest) = Option.get (LiteralTyping.range_of_integer_type target) in
    for precision = 1 to PrecisionAndScaleOfDecimal.largest_precision do
      for scale = 0 to precision do
        let source = Decimal (Result.get_ok (PrecisionAndScaleOfDecimal.of_integers ~precision:(Z.of_int precision) ~scale:(Z.of_int scale))) in
        let greatest_of_source = Z.pred (Z.pow (Z.of_int 10) precision) in
        let holds = scale = 0 && Z.leq greatest_of_source greatest && Z.leq least (Z.neg greatest_of_source) in
        assert_equal ~msg:(type_string source ^ " to " ^ type_string target) ~printer:string_of_bool holds (accepts source target)
      done
    done;
    assert_equal false (accepts int32 target)
  in
  List.iter (fun width -> widen_every_type_to Signed width; widen_every_type_to Unsigned width)
    [Width8; Width16; Width32; Width64; WidthByteSize; WidthIndex]

let test_operations_whose_result_the_place_decides _ =
  List.iter (fun (expected, operation) ->
      assert_equal expected (OperationOfDecimalModule.place_decides_type_of_result operation))
    [(true, RoundedOperation (DivideAndRound, StopsTheProgram)); (true, RoundedOperation (DivideAndRound, GivesNone));
     (true, RoundedOperation (MultiplyAndRound, StopsTheProgram)); (true, RoundedOperation (MultiplyAndRound, GivesNone)); (true, DecimalConversion Widen);
     (true, DecimalConversion (Exact StopsTheProgram)); (true, DecimalConversion (Exact GivesNone));
     (true, DecimalConversion (Round StopsTheProgram)); (true, DecimalConversion (Round GivesNone));
     (true, ParseDecimal); (false, DecimalConversion Approximate);
     (false, CheckedSum AddDecimals); (false, CheckedSum SubtractDecimals)]

let test_integer_division_in_operand _ =
  let open IntegerDivisionInOperand in
  let x = A.Variable (q "x") in
  let arithmetic op l r = A.ArithmeticExpression (Span.empty_span, op, l, r) in
  let quotient = arithmetic Divide x x and literal n = A.IntConstant n in
  List.iter (fun e -> assert_equal NoDivision (integer_division_in_operand e))
    (List.map literal
       NumberLiteral.[of_decimal "1"; of_hexadecimal "#x1"; of_binary "#b1"; of_octal "#o1"; of_character "'a'" 97]
     @ every_aexpr);
  List.iter (fun (found, e) -> assert_equal found (integer_division_in_operand e))
    [(Division, quotient);
     (Division, A.ArithmeticNegation (Span.empty_span, quotient));
     (Division, arithmetic Add x quotient);
     (Division, arithmetic Subtract quotient x);
     (Division, arithmetic Multiply x (A.IfExpression (x, x, quotient)));
     (NoDivision, A.IfExpression (quotient, x, x));
     (ComputedFromLiterals, arithmetic Multiply x (literal (NumberLiteral.of_value (Z.of_int 3))));
     (ComputedFromLiterals, arithmetic Add (literal (NumberLiteral.of_value (Z.of_int 3))) x)]

let suite =
  "Unexecuted checker lines" >::: [
      "is_numeric_literal of every expression" >:: test_numeric_literal;
      "the place decides the type of an expression made of literals" >:: test_expression_whose_type_the_place_decides;
      "the division and the rounded product of Decimals, with every type and every expression" >:: test_rounded_operation_on_decimals;
      "the rounding of every type" >:: test_rounding_of_every_type;
      "widening to every integer type" >:: test_widening_to_every_integer_type;
      "the operations whose result the place decides" >:: test_operations_whose_result_the_place_decides;
      "the integer division in every operand" >:: test_integer_division_in_operand;
      "the arithmetic methods do not take a Decimal" >:: test_decimal_is_not_numeric;
      "literal_matches of every expression" >:: test_literal_matches;
      "annotation_types_literal of every expression" >:: test_annotation_types_literal;
      "signed size widths" >:: test_signed_size_widths;
      "pragma arguments" >:: test_pragma_arguments;
      "an undeclared temporary" >:: test_undeclared_temporary;
      "a name declared twice" >:: test_name_declared_twice;
      "a name not declared" >:: test_name_not_declared;
      "the dump of the state table lists the variable changed last first" >:: test_dump_of_two_variables;
      "an expression that uses a variable missing from the state table" >:: test_expression_uses_variable_missing_from_state_table;
      "assigning a temporary" >:: test_assign_temporary;
      "a case without when clauses" >:: test_case_without_when_clauses;
      "checked as inferred" >:: test_checked_as_inferred;
      "a branch next to a Decimal and `*`" >:: test_branch_next_to_a_decimal_and_multiply;
      "a pointer slot of a non-reference" >:: test_pointer_slot_of_non_reference;
      "a method of no instance" >:: test_method_of_no_instance;
      "the order of a block" >:: test_block_order;
      "a statement at the end of a block" >:: test_statement_at_the_end_of_a_block;
      "an assigned value in place" >:: test_assigned_value_in_place;
      "the digits of every type" >:: test_digits_of_integer_type;
      "an assignment through a non-reference" >:: test_assign_through_non_reference;
      "a case on a non-union" >:: test_case_on_non_union;
      "a function with a stored body" >:: test_function_with_stored_body;
      "invalid pragmas" >:: test_invalid_pragmas;
      "constant values" >:: test_constant_values;
      "is_constant_expression of every expression" >:: test_constant_expression_of_every_expression
    ]

let _ = run_test_tt_main suite
