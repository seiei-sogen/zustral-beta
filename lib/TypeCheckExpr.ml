(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
 *)
open Identifier
open IdentifierMap
open Common
open BuiltIn
open Id
open Env
open EnvTypes
open EnvExtras
open Region
open RegionMap
open Type
open TypeSystem
open TypeParser
open Stages.AstDB
open Stages.Tast
open TastUtil
open TypeParameter
open TypeParameters
open TypeVarSet
open LexEnv
open TypeBindings
open TypeMatch
open SignatureTypeAtUse
open SignatureOfCallable
open TypesOfParametersFixedByPlaceOfCall
open ArgumentsOfCallTypedByItsPlace
open DefinitionOfTypeIsVisibleInModule
open ExpressionWhoseTypeThePlaceDecides
open ArithmeticOnDecimals
open DecimalConstantWhereNoTypeReaches
open OperationOfDecimalModule
open RoundedOperationOnDecimals
open ConversionOfDecimals
open IntegerDivisionInOperand
open TypeInOption
open ParseOfDecimal
open CheckedSumOfDecimals
open Error
open Util

(* Expression Context *)

type expr_ctx =
  ExpressionContext of {
      module_name: module_name;
      (** The name of the module being type-checked. *)
      env: env;
      (** The environment. *)
      rm: region_map;
      (** The region map, mapping the names of regions defined in
          borrow statements to region objects. *)
      typarams: typarams;
      (** Type parameters of the function or method containing this expression. *)
      lexenv: lexenv;
      (** The lexical environment. *)
      place: place;
      (** Where an error in the expression is reported. *)
      constants_not_yet_defined: identifier list;
      (** In the value of a constant, that constant and the constants after it
          in the module, which the value cannot name (#142). Empty elsewhere. *)
    }

let make_ctx (place: place) (module_name: module_name) (env: env) (rm: region_map) (typarams: typarams) (lexenv: lexenv): expr_ctx =
  ExpressionContext { module_name; env; rm; typarams; lexenv; place; constants_not_yet_defined = [] }

let make_constant_value_ctx (module_name: module_name) (env: env) (place: place) (constants_not_yet_defined: identifier list): expr_ctx =
  ExpressionContext {
      module_name;
      env;
      rm = empty_region_map;
      typarams = empty_typarams;
      lexenv = empty_lexenv;
      place;
      constants_not_yet_defined;
    }

(* Whether the constant is one that the expression cannot name. *)
let is_constant_not_yet_defined (ctx: expr_ctx) (constant: qident): bool =
  let (ExpressionContext { module_name; constants_not_yet_defined; _ }) = ctx in
  (equal_module_name (source_module_name constant) module_name)
  && (List.exists (equal_identifier (original_name constant)) constants_not_yet_defined)

let ctx_module_name (ctx: expr_ctx): module_name =
  let (ExpressionContext { module_name; _ }) = ctx in
  module_name

let ctx_env (ctx: expr_ctx): env =
  let (ExpressionContext { env; _ }) = ctx in
  env

let ctx_region_map (ctx: expr_ctx): region_map =
  let (ExpressionContext { rm; _ }) = ctx in
  rm

let ctx_typarams (ctx: expr_ctx): typarams =
  let (ExpressionContext { typarams; _ }) = ctx in
  typarams

let ctx_lexenv (ctx: expr_ctx): lexenv =
  let (ExpressionContext { lexenv; _ }) = ctx in
  lexenv

let ctx_place (ctx: expr_ctx): place =
  let (ExpressionContext { place; _ }) = ctx in
  place

(* Utilities *)

(** Wrapper around match_type_with_value. *)
let match_type_with_value_ctx (ctx: expr_ctx) (expected: ty) (value: texpr): type_bindings =
  let env: env = ctx_env ctx
  and module_name: module_name = ctx_module_name ctx in
  match_type_with_value (env, module_name, ctx_place ctx) expected value

(** Wrapper around expect_value_of_type. *)
let expect_value_of_type_ctx (ctx: expr_ctx) (expected: ty) (value: texpr): unit =
  expect_value_of_type (ctx_env ctx, ctx_module_name ctx, ctx_place ctx) expected value

(** Wrapper around match_typarams_ctx. *)
let match_typarams_ctx (ctx: expr_ctx) (typarams: typarams) (type_args: ty list): type_bindings =
  match_typarams (ctx_env ctx, ctx_module_name ctx, ctx_place ctx) typarams type_args

(** Is this expression of boolean type? *)
let is_bool (place: place) (e: texpr): bool =
  match get_type place e with
  | Boolean -> true
  | Unit | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _ | ReadRef _
  | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ -> false

(* Since the extraction pass has already happened, we can simplify the call to
   `parse_type` by passing no local type signatures. *)
let parse_typespec (ctx: expr_ctx) (ty: qtypespec): ty =
  parse_type (ctx_place ctx) (ctx_env ctx) IdentifierMap.empty (ctx_region_map ctx) (ctx_typarams ctx) ty

let get_record_definition (place: place) (env: env) (id: type_decl_id) (ty: ty): (module_name * type_vis * typarams * typed_slot list) =
  match id with
  | RecordTypeId id ->
     let { mod_id; vis; typarams; slots; _ }: record_decl = get_record env id in
     (module_name_from_id place env mod_id, vis, typarams, slots)
  | UnionTypeId _ ->
     type_error place (PathNotRecord ty)

(* The type bound to a type parameter. *)
let bound_type (place: place) (bindings: type_bindings) (tp: type_parameter): ty =
  match get_binding bindings tp with
  | Some ty ->
     ty
  | None ->
     generic_error place (NoBindingForParameter (typaram_name tp))

let get_slot_with_name (place: place) type_name slots slot_name =
  match List.find_opt (fun (TypedSlot (n, _)) -> n = slot_name) slots with
  | Some s -> s
  | None ->
     type_error place (NoSuchSlot { type_name = original_name type_name; slot_name })

(* Check that every type parameter is bound. The universe of the type bound to
   it is compatible with its own: the bindings are keyed by the parameter with
   its universe, and `try_add_binding` checked the type against that. *)
and check_bindings (place: place) (typarams: typarams) (bindings: type_bindings): unit =
  let _ = List.map (bound_type place bindings) (typarams_as_list typarams) in
  ()


(* Argument List Checking *)

(* Each parameter with its argument, or None when there are not as many
   arguments as parameters. *)
let rec pair_arguments (params: value_parameter list) (args: texpr list): (value_parameter * texpr) list option =
  match (params, args) with
  | ((first_param::rest_params), (first_arg::rest_args)) ->
     Option.map (fun rest -> (first_param, first_arg) :: rest) (pair_arguments rest_params rest_args)
  | ([], []) ->
     Some []
  | ((_::_), []) | ([], (_::_)) ->
     None

(* Given a list of type parameters, and a list of arguments, check that the
   lists have the same length and each argument satisfies each corresponding
   parameter. Return the resulting set of type bindings. *)
let rec check_argument_list (ctx: expr_ctx) (name: identifier) (params: value_parameter list) (args: texpr list): type_bindings =
  match pair_arguments params args with
  | Some pairs ->
     List.fold_left
       (fun bindings (param, arg) -> merge_bindings (ctx_place ctx) bindings (match_parameter ctx param arg))
       empty_bindings
       pairs
  | None ->
     type_error (ctx_place ctx) (CallWrongArity { name; expected = List.length params; actual = List.length args })

and match_parameter (ctx: expr_ctx) (param: value_parameter) (arg: texpr): type_bindings =
  let (ValueParameter (_, ty)) = param in
  match_type_with_value_ctx ctx ty arg

let make_substs (place: place) (bindings: type_bindings) (typarams: typarams): type_bindings =
  let f (tp: type_parameter): (type_parameter * ty) option =
    match typaram_universe tp with
    | RegionUniverse ->
       Some (tp, RegionTy static_region)
    | FreeUniverse | LinearUniverse | TypeUniverse ->
       Option.map (fun (ty: ty) -> (tp, ty)) (get_binding bindings tp)
  in
  bindings_from_list place (List.filter_map f (typarams_as_list typarams))

(* Types From the Place of an Expression *)

(* A generic function used as a value, and a call whose return type has a type
   variable that none of its parameters mentions, have type variables that the
   expression does not fix. Only the place the expression is in can fix them. A
   function of this type gives their bindings. Its arguments are the name to
   report and the type that has the variables. `infer` passes
   `no_expected_type` and `check` passes `expected_type`. *)
type context_bindings = identifier -> ty -> type_bindings

(* The place says nothing about the type. *)
let no_expected_type (place: place) (name: identifier) (_: ty): type_bindings =
  type_error place (UnconstrainedGenericFunction name)

(* The place expects the type `expected`: the bindings are the ones that make
   the type of the expression that type. *)
let expected_type (ctx: expr_ctx) (expected: ty) (_: identifier) (generic_ty: ty): type_bindings =
  match_type_of_expression (ctx_env ctx, ctx_module_name ctx, ctx_place ctx) generic_ty expected

(* Type Checking: Function Calls *)

(* The parameters of a function pointer, whose type does not keep their names:
   each has a name that only tells it from the others. *)
let parameters_of_function_pointer (paramtys: ty list): value_parameter list =
  List.mapi (fun index paramty -> ValueParameter (make_ident (BuiltInNames.fake_parameter_name ^ string_of_int index), paramty)) paramtys

(* The callable that the environment has under the name. It is an error to name
   the constructor of a record whose slots the module cannot see. This is before
   the checks of the arguments, whose errors tell what the slots are. *)
let callable_that_module_can_use (ctx: expr_ctx) (name: qident): callable option =
  let place: place = ctx_place ctx and env: env = ctx_env ctx in
  let callable: callable option = get_callable place env (qident_to_sident name) in
  (match callable with
   | Some (RecordConstructor (id, _, _, _)) ->
      let { mod_id; vis; _ }: record_decl = get_record env id in
      if not (definition_of_type_is_visible_in_module vis (module_name_from_id place env mod_id) (ctx_module_name ctx)) then
        type_error place (ConstructorNotPublic (original_name name))
   | Some (UnionConstructor _ | FunctionCallable _ | MethodCallable _) | None ->
      ());
  callable

(* The parameters and the return type of what a call of the name calls, or None
   when it calls nothing, which `augment_call` reports. A variable hides a
   callable of its name. *)
let signature_of_called (ctx: expr_ctx) (name: qident): (value_parameter list * ty) option =
  match get_var (ctx_lexenv ctx) (local_name name) with
  | Some (FnPtr (paramtys, rt), _) ->
     Some (parameters_of_function_pointer paramtys, rt)
  | Some ((Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
          | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _), _) ->
     None
  | None ->
     Option.map (signature_of_callable_at_use (ctx_place ctx) (ctx_env ctx) name) (callable_that_module_can_use ctx name)

(* The operation of Zustral.Decimal that a call of the name does. A variable
   hides it, as it hides a function. *)
let decimal_operation_called (ctx: expr_ctx) (name: qident): decimal_operation option =
  match get_var (ctx_lexenv ctx) (local_name name) with
  | Some _ -> None
  | None -> operation_named name

let place_decides_type_of_call (ctx: expr_ctx) (name: qident): bool =
  Option.fold ~none:false ~some:place_decides_type_of_result (decimal_operation_called ctx name)

let place_decides_type (ctx: expr_ctx) (expr: aexpr): bool =
  ExpressionWhoseTypeThePlaceDecides.place_decides_type (place_decides_type_of_call ctx) expr

let calls_operation_typed_by_place (ctx: expr_ctx) (expr: aexpr): bool =
  ExpressionWhoseTypeThePlaceDecides.calls_operation_typed_by_place (place_decides_type_of_call ctx) expr

let rec augment_call (ctx: expr_ctx) (span: Span.span) (name: qident) (args: typed_arglist) (from_context: context_bindings): texpr =
  (* First, check if the callable name is a variable. *)
  match get_var (ctx_lexenv ctx) (local_name name) with
  | Some (ty, _) ->
     augment_fptr_call ctx (local_name name) ty args
  | None ->
     augment_call_of_declaration ctx span name args from_context

(* A call of the callable that the environment has under the name, whatever
   variable has that name. *)
and augment_call_of_declaration (ctx: expr_ctx) (span: Span.span) (name: qident) (args: typed_arglist) (from_context: context_bindings): texpr =
  match callable_that_module_can_use ctx name with
  | Some callable ->
     augment_callable ctx span name callable from_context args
  | None ->
     generic_error (ctx_place ctx) (UnknownName { kind = CallableName; name = original_name name })

and augment_fptr_call (ctx: expr_ctx) (name: identifier) (fn_ptr_ty: ty) (args: typed_arglist): texpr =
  (* Because function pointers don't preserve value parameter names, we can't
     accept named argument lists. *)
  let args: texpr list =
    match args with
    | TPositionalArglist args -> args
    | TNamedArglist _ ->
       type_error (ctx_place ctx) FunPointerNamedArgs
  in
  (* We extract the parameter types and return type from the function pointer
     type. *)
  let (paramtys, rt): (ty list * ty) =
    match fn_ptr_ty with
    | FnPtr (paramtys, rt) -> (paramtys, rt)
    | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
    | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ ->
       type_error (ctx_place ctx) (CallNonCallable fn_ptr_ty)
  in
  (* Then, we synthesize a parameter list from the function pointer type. The
     parameter names are fake, but this is so we can reuse the arity-checking,
     value parameter list-checking infrastructure we use elsewhere. *)
  let params: value_parameter list = parameters_of_function_pointer paramtys in
  (* Check synthetic parameter list against argument list. A function pointer
     has no type parameters of its own: a type variable in its type is a type
     parameter of the declaration being checked, which stands for itself, so
     the arguments bind nothing. *)
  let bindings = check_argument_list ctx name params args in
  (* The call has the return type of the pointer's type, wherever the call is:
     the place binds nothing either. *)
  let arguments = cast_arguments bindings params args in
  TFptrCall (name, paramtys, arguments, rt)

and augment_callable (ctx: expr_ctx) (span: Span.span) (name: qident) (callable: callable) (from_context: context_bindings) (args: typed_arglist) =
  (* The call uses the signature of the callable: the arguments and the place
     of the call bind its type parameters. *)
  let (params, rt) = signature_of_callable_at_use (ctx_place ctx) (ctx_env ctx) name callable in
  match callable with
  | FunctionCallable (id, typarams, _, _) ->
     augment_function_call ctx id name typarams params rt from_context args
  | RecordConstructor (_, typarams, _, _) ->
     augment_record_constructor ctx name typarams params rt from_context args
  | UnionConstructor { union_id; type_params; case = TypedCase (case_name, _); _ } ->
     let type_name: qident = name_of_union (ctx_place ctx) (ctx_env ctx) union_id in
     augment_union_constructor ctx union_id type_name case_name type_params params rt from_context args
  | MethodCallable { typeclass_id; _ } ->
     let { param; _ }: typeclass_decl = get_typeclass (ctx_place ctx) (ctx_env ctx) typeclass_id in
     augment_method_call ctx span typeclass_id param name params rt from_context args

and augment_function_call (ctx: expr_ctx) (id: function_id) name typarams params rt (from_context: context_bindings) args =
  (* For simplicity, and to reduce duplication of code, we convert the argument
     list to a positional list. *)
  let param_names = List.map (fun (ValueParameter (n, _)) -> n) params in
  let arguments: texpr list = arglist_to_positional (ctx_place ctx) (args, param_names) in
  (* Check the list of params against the list of arguments *)
  let bindings = check_argument_list ctx (original_name name) params arguments in
  (* Use the bindings to get the effective return type *)
  let (bindings', rt'') = handle_return_type_polymorphism (ctx_place ctx) (local_name name) params rt from_context bindings in
  (* Check: the set of bindings equals the set of type parameters *)
  let bindings'' = merge_bindings (ctx_place ctx) bindings bindings' in
  check_bindings (ctx_place ctx) typarams bindings'';
  let arguments' = cast_arguments bindings'' params arguments in
  let substs = make_substs (ctx_place ctx) bindings'' typarams in
  TFuncall (id, name, arguments', rt'', substs, written_order_of_arguments (args, param_names))

and augment_record_constructor (ctx: expr_ctx) (name: qident) (typarams: typarams) (params: value_parameter list) (rt: ty) (from_context: context_bindings) (args: typed_arglist) =
  (* Check: the argument list must be named *)
  let args' = (match args with
               | TPositionalArglist l ->
                  if l = [] then
                    []
                  else
                    type_error (ctx_place ctx) (ConstructorNotNamed RecordAggregate)
               | TNamedArglist a ->
                  a) in
  (* Check: the set of slots matches the set of param names *)
  let slot_names: identifier list = List.map (fun (ValueParameter (name, _)) -> name) params in
  let argument_names: identifier list = List.map (fun (n, _) -> n) args' in
  if not (ident_set_eq slot_names argument_names) then
    type_error (ctx_place ctx) (ConstructorWrongArgs RecordAggregate)
  else
    (* Convert args to positional *)
    let arguments = arglist_to_positional (ctx_place ctx) (args, slot_names) in
    (* Check the list of params against the list of arguments *)
    let bindings = check_argument_list ctx (original_name name) params arguments in
    (* Use the bindings to get the effective return type *)
    let (bindings', rt'') = handle_return_type_polymorphism (ctx_place ctx) (local_name name) params rt from_context bindings in
    (* Check: the set of bindings equals the set of type parameters *)
    check_bindings (ctx_place ctx) typarams (merge_bindings (ctx_place ctx) bindings bindings');
    (* The universe of rt'' is compatible with the declared one: it is that
       one, or, when that is `Type`, `Free`, `Linear` or `Type`
       (`replaced_universe`). The values are in the order the constructor
       wrote them, which is the order they are evaluated in (#53). *)
    TRecordConstructor (rt'', args')

and augment_union_constructor (ctx: expr_ctx) (union_id: union_id) (type_name: qident) (case_name: identifier) (typarams: typarams) (params: value_parameter list) (rt: ty) (from_context: context_bindings) (args: typed_arglist) =
  let args' = (match args with
               | TPositionalArglist l ->
                  if l = [] then
                    []
                  else
                    type_error (ctx_place ctx) (ConstructorNotNamed UnionAggregate)
               | TNamedArglist a ->
                  a) in
  (* Check: the set of slots matches the set of param names *)
  let slot_names: identifier list = List.map (fun (ValueParameter (name, _)) -> name) params in
  let argument_names: identifier list = List.map (fun (n, _) -> n) args' in
  if not (ident_set_eq slot_names argument_names) then
    type_error (ctx_place ctx) (ConstructorWrongArgs UnionAggregate)
  else
    (* Convert args to positional *)
    let arguments = arglist_to_positional (ctx_place ctx) (args, slot_names) in
    (* Check the list of params against the list of arguments *)
    let bindings = check_argument_list ctx case_name params arguments in
    (* Use the bindings to get the effective return type *)
    let (bindings', rt'') = handle_return_type_polymorphism (ctx_place ctx) case_name params rt from_context bindings in
    (* Check: the set of bindings equals the set of type parameters *)
    let bindings'' = merge_bindings (ctx_place ctx) bindings bindings' in
    check_bindings (ctx_place ctx) typarams bindings'';
    (* The arguments of rt'': the type parameters of the union with their
       bindings in their place. The universe of rt'' is not the declared one
       when that is `Type`: the replacement computed it again from the
       arguments. *)
    let tyargs = List.map (bound_type (ctx_place ctx) bindings'') (typarams_as_list typarams) in
    (* As for a record, this universe is compatible with the declared one, and
       the values are in the order the constructor wrote them. *)
    TUnionConstructor {
        union_id;
        type_name;
        tyargs;
        universe = type_universe rt'';
        case_name;
        args = args';
      }

and augment_method_call (ctx: expr_ctx) (span: Span.span) (typeclass_id: typeclass_id) (typaram: type_parameter) (callable_name: qident) (params: value_parameter list) (rt: ty) (from_context: context_bindings) (args: typed_arglist): texpr =
  (* At this point, we know the method's name and the typeclass it belongs
     to. We pull the parameter list from the typeclass, and compare that against
     the argument list. *)
  (* For simplicity, and to reduce duplication of code, we convert the argument
     list to a positional list. *)
  let param_names = List.map (fun (ValueParameter (n, _)) -> n) params in
  let arguments: texpr list = arglist_to_positional (ctx_place ctx) (args, param_names) in
  (* Check the list of params against the list of arguments *)
  let bindings = check_argument_list ctx (original_name callable_name) params arguments in
  (* Use the bindings to get the effective return type *)
  let (bindings', rt'') = handle_return_type_polymorphism (ctx_place ctx) (local_name callable_name) params rt from_context bindings in
  let bindings'' = merge_bindings (ctx_place ctx) bindings bindings' in
  let written_order: written_argument_order = written_order_of_arguments (args, param_names) in
  let dispatch_ty: ty = bound_type (ctx_place ctx) bindings'' typaram in
  let call_that_monomorphization_resolves: texpr =
    TVarMethodCall {
        span;
        typeclass_id = typeclass_id;
        params = params;
        method_name = callable_name;
        args = arguments;
        written_order = written_order;
        dispatch_ty = dispatch_ty;
        rt = rt'';
        bindings = bindings'';
      }
  in
     (* Is the dispatch type a type variable? *)
     (match dispatch_ty with
      | TyVar (TypeVariable (typaram, _, _, constraints, _)) ->
         (* If so, check if the constraints say that it implements the typeclass. *)
         let tc_name: sident = get_decl_sident_or_die (ctx_place ctx) (ctx_env ctx) typeclass_id in
         if List.exists (fun c -> equal_sident tc_name c) constraints then
           (* If it's a tyvar that implements the typeclass, we have to
              proceed differently. Essentially we can't go on with instance
              resolution, because we don't have a type to resolve an
              instance for. So we have to freeze the process. *)
           call_that_monomorphization_resolves
         else
           (* If it doesn't, that's an error *)
           type_error (ctx_place ctx) (UnconstrainedTypeParameter { typeclass = sident_name tc_name; typaram })
      | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _
      | RegionTy _ | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | Address _
      | Pointer _ | FnPtr _ ->
         (* If it's not a type variable, continue normal instance resolution. *)
         (match get_instance (ctx_place ctx) (ctx_env ctx) (ctx_module_name ctx) dispatch_ty typeclass_id with
          | Some (DeclaredInstance (instance, instance_bindings)) ->
             let params' = List.map (fun (ValueParameter (n, t)) -> ValueParameter (n, replace_variables instance_bindings t)) params in
             let arguments' = cast_arguments instance_bindings params' arguments in
             let { typarams; _ }: instance_decl = instance in
             let meth_id: ins_meth_id = get_method_of_instance (ctx_place ctx) (ctx_env ctx) instance (original_name callable_name) in
             let substs = make_substs (ctx_place ctx) instance_bindings typarams in
             TMethodCall (span, meth_id, callable_name, typarams, arguments', rt'', substs, written_order)
          | Some (PrintableInstanceOfDecimal _) ->
             (* It has no method to name here. Monomorphization makes the call. *)
             call_that_monomorphization_resolves
          | None ->
             let tc_name: sident = get_decl_sident_or_die (ctx_place ctx) (ctx_env ctx) typeclass_id in
             type_error (ctx_place ctx) (NoSuitableInstance { typeclass = sident_name tc_name; ty = dispatch_ty })))

and cast_arguments (bindings: type_bindings) (params: value_parameter list) (arguments: texpr list): texpr list =
  let f (ValueParameter (_, expected)) value =
    let expected' = replace_variables bindings expected in
    match expected' with
    | Integer _ ->
       (* Cast integer types *)
       TImplicitCast (value, expected')
    | Unit | Boolean | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _ | ReadRef _
    | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
       value
  in
  List.map2 f params arguments

(* The type of a call, from the declared return type of what is called and the
   bindings its arguments gave. A type parameter that no parameter mentions
   has no binding yet: the place of the call gives it one (`from_context`). *)
and handle_return_type_polymorphism (place: place) (name: identifier) (params: value_parameter list) (declared_rt: ty) (from_context: context_bindings) (bindings: type_bindings): (type_bindings * ty) =
  if is_return_type_polymorphic params declared_rt then
    (* The place says what the whole declared type is, so it binds every type
       parameter of that type, also those the arguments bound. *)
    let bindings_of_place: type_bindings = from_context name declared_rt in
    let _ = List.iter (check_place_agrees_with_arguments place bindings) (bindings_list bindings_of_place) in
    let all_bindings: type_bindings = merge_bindings place bindings bindings_of_place in
    (* The bindings replace the type parameters of the declared type once. The
       types they put in are not searched again: one of them can name a type
       parameter of the declaration being checked, and where a function calls
       itself, that is a type parameter that has a binding. *)
    (all_bindings, replace_variables all_bindings declared_rt)
  else
    (empty_bindings, replace_variables bindings declared_rt)

(* A type parameter that an argument bound has the type the argument gave it,
   and the place of the call has to expect that type. If the place could give
   it another one, a value of a type parameter of the declaration being
   checked would pass as a value of any type the place asks for (#151). *)
and check_place_agrees_with_arguments (place: place) (bindings_of_arguments: type_bindings) ((parameter, expected): type_parameter * ty): unit =
  match get_binding bindings_of_arguments parameter with
  | Some actual ->
     if equal_ty expected actual then
       ()
     else
       type_error place (TypeMismatch { expected; actual })
  | None ->
     ()

(* Given a function's parameter list and return type, check if the return type
   of a function is polymorphic. *)
and is_return_type_polymorphic (params: value_parameter list) (rt: ty): bool =
  (* Find the set of type variables in the return type. *)
  let rt_type_vars: TypeVarSet.t = type_variables rt in
  (* Find the set of type variables in each of the parameters. *)
  let param_type_vars: TypeVarSet.t list = List.map (fun (ValueParameter (_, ty)) -> type_variables ty) params in
  (* Union the type variables of the parameters into one set of all type
     variables in the parameter list. *)
  let param_type_vars: TypeVarSet.t = List.fold_left TypeVarSet.union TypeVarSet.empty param_type_vars in
  (* Find the set of type variables that are in the return type set but not in
     the parameter set. *)
  let vars_not_params: TypeVarSet.t =
    let param_ty_vars: type_var list = TypeVarSet.elements param_type_vars
    in
    let var_name_in_typarams (n: identifier): bool =
      List.exists (fun (TypeVariable (n', _, _, _, _)) -> equal_identifier n n') param_ty_vars
    in
    TypeVarSet.of_list (List.filter (fun (TypeVariable (n, _, _, _, _)) -> not (var_name_in_typarams n)) (TypeVarSet.elements rt_type_vars))
  in
  (TypeVarSet.cardinal vars_not_params) > 0

(* Type Checking: Interface *)

let rec infer (ctx: expr_ctx) (expr: aexpr): texpr =
  let value: texpr = infer_before_place_types_literal ctx expr in
  (* No type reaches the expression: an integer literal has its default
     type. *)
  LiteralTyping.check_int_literal_fits_default_type (ctx_place ctx) value;
  value

(* `expr` in a place that can still give an integer literal its type: where a
   type is expected, an argument, a lone literal operand. The literal is
   returned without a check of its value. The caller compares the result with
   the type of the place, with `match_type_with_value`, `expect_value_of_type`
   or `LiteralTyping.annotation_types_literal`. Those check the literal against
   the type of the place when that is an integer type. When it is not,
   `match_type_with_value` checks the literal against its default type, which
   is what it binds a type parameter to, and after the other two the literal
   is reported as a value of another type. Every other caller uses `infer`. *)
and infer_before_place_types_literal (ctx: expr_ctx) (expr: aexpr): texpr =
  (* Dispatch on the AST *)
  match expr with
  | NilConstant ->
     TNilConstant
  | BoolConstant b ->
     TBoolConstant b
  | IntConstant i ->
     TIntConstant i
  | FloatConstant f ->
     TFloatConstant f
  | StringConstant s ->
     TStringConstant s
  | Variable name ->
     augment_variable ctx name (no_expected_type (ctx_place ctx))
  | Temporary name ->
     augment_temporary ctx name
  | FunctionCall (span, name, args) ->
     (match decimal_operation_called ctx name with
      | Some operation ->
         augment_decimal_operation ctx span name operation args None
      | None ->
         let arglist: typed_arglist = augment_arglist ctx name args in
         augment_call ctx span name arglist (no_expected_type (ctx_place ctx)))
  | ArithmeticExpression (span, op, lhs, rhs) ->
     augment_arithmetic ctx span op lhs rhs (infer_operands_of_arithmetic ctx op lhs rhs) (no_expected_type (ctx_place ctx))
  | ArithmeticNegation (span, operand) ->
     augment_arithmetic_negation ctx span (infer ctx operand)
  | Comparison (op, lhs, rhs) ->
     augment_comparison ctx op lhs rhs
  | Conjunction (lhs, rhs) ->
     augment_conjunction ctx lhs rhs
  | Disjunction (lhs, rhs) ->
     augment_disjunction ctx lhs rhs
  | Negation e ->
     augment_negation ctx e
  | IfExpression (condition, then_branch, else_branch) ->
     augment_if_expr ctx condition then_branch else_branch (infer ctx)
  | Embed (ty, expr, args) ->
     TEmbed (
         parse_typespec ctx ty,
         expr,
         List.map (fun e -> infer ctx e) args
       )
  | Deref expr ->
     augment_deref ctx expr
  | Typecast (expr, ty) ->
     check_annotated ctx expr (parse_typespec ctx ty)
  | SizeOf ty ->
     TSizeOf (parse_typespec ctx ty)
  | SlotAccessor (expr, slot_name) ->
     augment_slot_access ctx expr slot_name
  | PointerSlotAccessor (expr, slot_name) ->
     augment_pointer_slot_access ctx expr slot_name
  | ArrayIndex (span, expr, index) ->
     augment_array_index ctx span expr index

and check (ctx: expr_ctx) (expr: aexpr) (expected: ty): texpr =
  let value: texpr = infer_with_expected ctx expr expected in
  let _ = expect_value_of_type_ctx ctx expected value in
  value

(* `expr` in a place that expects the type `expected`, before the two types are
   compared. The expected type reaches a variable, a call and an arithmetic
   expression, where it fixes the type variables that the expression does not,
   the arguments of a call, through the type variables of its signature (#55),
   and the two branches of an `if` expression (#35). A number literal where a
   Decimal type is expected becomes a constant of that type here. A Decimal type
   also reaches the operand of a negation, and both operands of a sum or a
   difference when neither decides its type (docs/decimal.md, section 4.3). Any
   type reaches the operand of a negation that calls an operation of
   Zustral.Decimal which takes its type from its place.
   Every other expression is inferred as if nothing were expected, and so are
   the operands of any other arithmetic expression, and the condition of the
   `if` expression. *)
and infer_with_expected (ctx: expr_ctx) (expr: aexpr) (expected: ty): texpr =
  match expr with
  | Variable name ->
     augment_variable ctx name (expected_type ctx expected)
  | FunctionCall (span, name, args) ->
     (match decimal_operation_called ctx name with
      | Some operation ->
         augment_decimal_operation ctx span name operation args (Some expected)
      | None ->
         let arglist: typed_arglist = augment_arglist_with_expected ctx name args expected in
         augment_call ctx span name arglist (expected_type ctx expected))
  | ArithmeticExpression (span, op, lhs, rhs) ->
     let operands: texpr * texpr =
       if Option.is_some (precision_and_scale_of_type expected) && place_decides_type ctx expr && not (is_made_of_literals expr) then
         let lhs' = infer_with_expected ctx lhs expected in
         (lhs', infer_with_expected ctx rhs expected)
       else
         infer_operands_of_arithmetic ctx op lhs rhs
     in
     augment_arithmetic ctx span op lhs rhs operands (expected_type ctx expected)
  | ArithmeticNegation (span, operand) when Option.is_some (precision_and_scale_of_type expected) || calls_operation_typed_by_place ctx operand ->
     augment_arithmetic_negation ctx span (infer_with_expected ctx operand expected)
  | IfExpression (condition, then_branch, else_branch) ->
     augment_if_expr ctx condition then_branch else_branch (fun branch -> infer_branch_with_expected ctx branch expected)
  | IntConstant literal ->
     (match precision_and_scale_of_type expected with
      | Some precision_and_scale -> DecimalConstantOfLiteral.constant_of_literal (ctx_place ctx) precision_and_scale (IntLiteral literal)
      | None -> TIntConstant literal)
  | FloatConstant literal ->
     (match precision_and_scale_of_type expected with
      | Some precision_and_scale -> DecimalConstantOfLiteral.constant_of_literal (ctx_place ctx) precision_and_scale (FloatLiteral literal)
      | None -> TFloatConstant literal)
  | NilConstant | BoolConstant _ | StringConstant _
  | Temporary _ | Comparison _ | Conjunction _ | Disjunction _ | Negation _
  | ArithmeticNegation _ | Embed _ | Deref _ | Typecast _ | SizeOf _
  | SlotAccessor _ | PointerSlotAccessor _ | ArrayIndex _ ->
     infer_before_place_types_literal ctx expr

(* A branch of an `if` expression that the type `expected` reaches. A literal
   that the rules for literals accept takes the type, under a cast the type
   checker adds, so that both branches and the `if` expression have it. Any
   other branch keeps its own type, which the place compares with the expected
   one, and a literal there has its default type. *)
and infer_branch_with_expected (ctx: expr_ctx) (branch: aexpr) (expected: ty): texpr =
  let value: texpr = infer_with_expected ctx branch expected in
  if LiteralTyping.literal_matches (ctx_place ctx) expected value then
    TImplicitCast (value, expected)
  else
    (LiteralTyping.check_int_literal_fits_default_type (ctx_place ctx) value;
     value)

(* An operand of a comparison or of an arithmetic expression. A lone literal
   takes the type of the other operand: the caller matches it against that
   type. Two literals, and any other operand, stand where no type reaches. *)
and infer_operand (ctx: expr_ctx) (operand: aexpr) (other_operand: aexpr): texpr =
  if LiteralTyping.is_numeric_literal operand && not (LiteralTyping.is_numeric_literal other_operand) then
    infer_before_place_types_literal ctx operand
  else
    infer ctx operand

(* An argument of an operation on Decimals that gives it no type
   (docs/decimal.md, section 3.2): an operand of `*` next to a Decimal, and an
   argument of `divide` or `multiply`. The literals in it are Decimals or errors, by the rule
   of DecimalConstantWhereNoTypeReaches, and never integers or floats. What is
   no literal keeps its own type, for the operation to check. *)
and infer_argument_without_type_of_place (ctx: expr_ctx) (argument: aexpr): texpr =
  match argument with
  | IntConstant literal ->
     constant_where_no_type_reaches (ctx_place ctx) (IntLiteral literal)
  | FloatConstant literal ->
     constant_where_no_type_reaches (ctx_place ctx) (FloatLiteral literal)
  | ArithmeticExpression _ when is_made_of_literals argument ->
     type_error (ctx_place ctx) LiteralExpressionWithoutDecimalType
  | ArithmeticNegation (span, operand) ->
     augment_arithmetic_negation ctx span (infer_argument_without_type_of_place ctx operand)
  | IfExpression (condition, then_branch, else_branch) ->
     augment_if_expr ctx condition then_branch else_branch (infer_argument_without_type_of_place ctx)
  | ArithmeticExpression _ | NilConstant | BoolConstant _ | StringConstant _ | Variable _
  | Temporary _ | FunctionCall _ | Comparison _ | Conjunction _ | Disjunction _ | Negation _
  | Embed _ | Deref _ | Typecast _ | SizeOf _ | SlotAccessor _ | PointerSlotAccessor _
  | ArrayIndex _ ->
     infer ctx argument

(* The two operands of a comparison, a sum, a difference or a product. When one
   of them does not decide its type and the other is a Decimal,
   `infer_next_to_decimal` types it with the type of the other, so the other is
   typed first. So it does next to any other type when the operand calls an
   operation that takes its type from its place, as in `count + exact(x)`. *)
and infer_operands (ctx: expr_ctx) (infer_next_to_decimal: aexpr -> ty -> texpr) (lhs: aexpr) (rhs: aexpr): texpr * texpr =
  let infer_next_to (operand: aexpr) (other: aexpr) (typed_other: texpr): texpr =
    let other_ty: ty = get_type (ctx_place ctx) typed_other in
    if Option.is_some (precision_and_scale_of_type other_ty) || calls_operation_typed_by_place ctx operand then
      infer_next_to_decimal operand other_ty
    else
      infer_operand ctx operand other
  in
  if place_decides_type ctx lhs && not (place_decides_type ctx rhs) then
    let rhs' = infer_operand ctx rhs lhs in
    (infer_next_to lhs rhs rhs', rhs')
  else
    let lhs' = infer_operand ctx lhs rhs in
    if place_decides_type ctx rhs && not (place_decides_type ctx lhs) then
      (lhs', infer_next_to rhs lhs lhs')
    else
      (lhs', infer_operand ctx rhs lhs)

and infer_operands_of_arithmetic (ctx: expr_ctx) (op: arithmetic_operator) (lhs: aexpr) (rhs: aexpr): texpr * texpr =
  match op with
  | Add | Subtract ->
     (* The type of the Decimal goes into the other operand (docs/decimal.md, section 4.3). *)
     infer_operands ctx (infer_with_expected ctx) lhs rhs
  | Multiply ->
     infer_operands ctx (fun operand _ -> infer_argument_without_type_of_place ctx operand) lhs rhs
  | Divide ->
     let lhs' = infer_operand ctx lhs rhs in
     (lhs', infer_operand ctx rhs lhs)

(* Type Checking: Internals *)

and augment_variable (ctx: expr_ctx) (name: qident) (from_context: context_bindings): texpr =
  let env = ctx_env ctx in
  (* A variable hides a function the module imports under its name, as it
     does in a call (augment_call). A variable cannot have the name of a
     declaration of the module (check_var_doesnt_collide_with_decl). *)
  let declaration: decl option =
    match get_var (ctx_lexenv ctx) (local_name name) with
    | Some _ -> None
    | None -> get_decl_by_name (ctx_place ctx) env (qident_to_sident name)
  in
  match (declaration, operation_named name) with
  | (Some (Function _), Some operation) ->
     type_error (ctx_place ctx) (DecimalOperationAsValue { name = original_name name; operation })
  | (Some (Function { id; typarams; value_params; rt; _ }), None) ->
     let arg_tys: ty list = List.map (fun (ValueParameter (_, ty)) -> ty) value_params in
     let fn_ty: ty = FnPtr (arg_tys, rt) in
     if (typarams_size typarams > 0) then
       (* Function is generic, the place it is used in fixes its type
          parameters. *)
       let bindings: type_bindings = from_context (original_name name) (signature_type_at_use fn_ty) in
       let rt: ty = replace_variables bindings rt
       and arg_tys: ty list = List.map (replace_variables bindings) arg_tys in
       let effective_fn_ty: ty = FnPtr (arg_tys, rt) in
       TFunVar (id, effective_fn_ty, bindings)
     else
       (* Function is concrete. *)
       TFunVar (id, fn_ty, empty_bindings)
  | ((None | Some (Constant _ | Record _ | Union _ | UnionCase _ | TypeClass _
      | TypeClassMethod _)), _) ->
     (match get_variable (ctx_place ctx) (ctx_env ctx) (ctx_lexenv ctx) name with
      | Some (ty, src) ->
         (match src with
          | VarConstant id ->
             if is_constant_not_yet_defined ctx name then
               declaration_error (ctx_place ctx) (ConstantNotYetDefined (original_name name))
             else
               TConstVar (id, ty)
          | VarLexical VarParam ->
             TParamVar ((local_name name), ty)
          | VarLexical (VarLocal _) ->
             TLocalVar ((local_name name), ty))
      | None ->
         generic_error (ctx_place ctx) (UnknownName { kind = VariableName; name = original_name name }))

and augment_temporary (ctx: expr_ctx) (name: identifier): texpr =
  TTemporary (name, get_temporary_type (ctx_place ctx) (ctx_lexenv ctx) name)

and augment_comparison ctx op lhs rhs =
  let (lhs', rhs') = infer_operands ctx (infer_with_expected ctx) lhs rhs in
  let operand_type: ty =
    (* Two types of the body being checked: a type variable stands for itself
       (TypeMatch.expect_same_type), and no literal has its type. *)
    match (LiteralTyping.is_numeric_literal lhs, LiteralTyping.is_numeric_literal rhs) with
    | (true, false) ->
       (* A lone literal on the left takes the type of the right operand. *)
       let ty: ty = get_type (ctx_place ctx) rhs' in
       expect_value_of_type_ctx ctx ty lhs';
       ty
    | (false, true) | (false, false) | (true, true) ->
       let ty: ty = get_type (ctx_place ctx) lhs' in
       expect_value_of_type_ctx ctx ty rhs';
       ty
  in
  if is_comparable operand_type then
    TComparison (op, lhs', rhs')
  else
    type_error (ctx_place ctx) (ComparisonOperandNotComparable operand_type)

and augment_conjunction ctx lhs rhs =
  let lhs': texpr = infer ctx lhs
  and rhs': texpr = infer ctx rhs in
  if ((is_bool (ctx_place ctx) lhs') && (is_bool (ctx_place ctx) rhs')) then
    TConjunction (lhs', rhs')
  else
    type_error (ctx_place ctx) (LogicalOperandsNotBoolean (ConjunctionOperands (get_type (ctx_place ctx) lhs', get_type (ctx_place ctx) rhs')))

and augment_disjunction ctx lhs rhs =
  let lhs': texpr = infer ctx lhs
  and rhs': texpr = infer ctx rhs in
  if ((is_bool (ctx_place ctx) lhs') && (is_bool (ctx_place ctx) rhs')) then
    TDisjunction (lhs', rhs')
  else
    type_error (ctx_place ctx) (LogicalOperandsNotBoolean (DisjunctionOperands (get_type (ctx_place ctx) lhs', get_type (ctx_place ctx) rhs')))

and augment_negation ctx e =
  let e' = infer ctx e in
  if is_bool (ctx_place ctx) e' then
    TNegation e'
  else
    type_error (ctx_place ctx) (LogicalOperandsNotBoolean (NegationOperand (get_type (ctx_place ctx) e')))

(* `-x` negates in the type of `x`. A literal operand was negated before type
   checking (LiteralTyping.negation_of_operand). *)
and augment_arithmetic_negation (ctx: expr_ctx) (span: Span.span) (operand: texpr): texpr =
  let ty: ty = get_type (ctx_place ctx) operand in
  let trapping_arithmetic: sident =
    make_sident pervasive_module_name (make_ident BuiltInNames.trapping_arithmetic_name)
  in
  (* A type parameter of the declaration being checked, with the constraint
     the arithmetic operators need. Each instance has to give it a negatable
     type (Monomorphize). *)
  let is_parameter_with_trapping_arithmetic (typaram: type_parameter): bool =
    equal_ty ty (TyVar (typaram_to_tyvar typaram))
    && List.exists (equal_sident trapping_arithmetic) (typaram_constraints typaram)
  in
  if Option.is_some (NegatableType.of_type ty)
     || List.exists is_parameter_with_trapping_arithmetic (typarams_as_list (ctx_typarams ctx)) then
    TArithmeticNegation (span, operand)
  else
    type_error (ctx_place ctx) (ArithmeticNegationOperandNotSigned ty)

(* `type_branch` types each branch: `infer` where no type reaches the `if`
   expression, `infer_branch_with_expected` where one does. *)
and augment_if_expr (ctx: expr_ctx) (condition: aexpr) (then_branch: aexpr) (else_branch: aexpr) (type_branch: aexpr -> texpr): texpr =
  let condition' = infer ctx condition
  and then_branch' = type_branch then_branch
  and else_branch' = type_branch else_branch in
  if is_bool (ctx_place ctx) condition' then
    if equal_ty (get_type (ctx_place ctx) then_branch') (get_type (ctx_place ctx) else_branch') then
      TIfExpression (condition', then_branch', else_branch')
    else
      type_error (ctx_place ctx) (IfInequal { lhs = get_type (ctx_place ctx) then_branch'; rhs = get_type (ctx_place ctx) else_branch' })
  else
    type_error (ctx_place ctx) (ConditionNotBoolean { condition = IfExpressionCondition; ty = get_type (ctx_place ctx) condition' })

and augment_deref (ctx: expr_ctx) (expr: aexpr): texpr =
  (* The type of the expression being dereferenced must be either a read-only
     reference or a write reference. *)
  let expr' = infer ctx expr in
  let ty = get_type (ctx_place ctx) expr' in
  (match ty with
   | ReadRef (ty', _) ->
      (match type_universe ty' with
       | FreeUniverse ->
          TDeref (expr', ty')
       | LinearUniverse | TypeUniverse | RegionUniverse ->
          linearity_error (ctx_place ctx) (DereferenceNonFree ty'))
   | WriteRef (ty', _) ->
      (match type_universe ty' with
       | FreeUniverse ->
          TDeref (expr', ty')
       | LinearUniverse | TypeUniverse | RegionUniverse ->
          linearity_error (ctx_place ctx) (DereferenceNonFree ty'))
   | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
   | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
      type_error (ctx_place ctx) (DereferenceNonReference ty))

and augment_slot_access (ctx: expr_ctx) (expr: aexpr) (slot_name: identifier): texpr =
  (* The type of the expression is a reference. *)
  let expr: texpr = infer ctx expr in
  let ty, region, mode =
    match (get_type (ctx_place ctx) expr) with
    | ReadRef (ty, reg) ->
       (ty, reg, ReadBorrow)
    | WriteRef (ty, reg) ->
       (ty, reg, WriteBorrow)
    | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
    | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
       generic_error (ctx_place ctx) (RefTransformNeedsRef (get_type (ctx_place ctx) expr))
  in
  (* The pointed-to type is a record. *)
  let (type_name, type_id, type_args): qident * type_decl_id * ty list = begin
      match ty with
      | NamedType (name, id, args, _) ->
         (name, id, args)
      | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | RegionTy _ | ReadRef _
      | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
         type_error (ctx_place ctx) (CantAccessSlotNotRecord { slot_name; ty })
    end
  in
  let (source_module, vis, typarams, slots) = get_record_definition (ctx_place ctx) (ctx_env ctx) type_id ty in
  (* We can access that record. *)
  let _ =
    if definition_of_type_is_visible_in_module vis source_module (ctx_module_name ctx) then
      ()
    else
      type_error (ctx_place ctx) (PathNotPublic { type_name = original_name type_name; slot_name })
  in
  (* Get the slot with the given name. *)
  let (TypedSlot (_, slot_ty)) = get_slot_with_name (ctx_place ctx) type_name slots slot_name in
  (* Make the slot type. *)
  let bindings: type_bindings = match_typarams_ctx ctx typarams type_args in
  let slot_ty: ty = replace_variables bindings slot_ty in
  (* The result ty is a reference to the type of the slot. *)
  let ty: ty =
    match mode with
    | ReadBorrow -> ReadRef (slot_ty, region)
    | WriteBorrow -> WriteRef (slot_ty, region)
  in
  (* Return *)
  TSlotAccessor (expr, slot_name, ty)

and augment_pointer_slot_access (ctx: expr_ctx) (expr: aexpr) (slot_name: identifier): texpr =
  (* The type of the expression is a reference... *)
  let expr: texpr = infer ctx expr in
  let ty1: ty = get_type (ctx_place ctx) expr in
  let ty2, region =
    match ty1 with
    | ReadRef (ty2, reg) ->
       (ty2, reg)
    | WriteRef (ty2, reg) ->
       (ty2, reg)
    | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
    | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
       generic_error (ctx_place ctx) (RefTransformNeedsRef (get_type (ctx_place ctx) expr))
  in
  (* ... to a reference... *)
  let (ty3, mode): ty * borrowing_mode =
    match ty2 with
    | ReadRef (ty3, _) ->
       (ty3, ReadBorrow)
    | WriteRef (ty3, _) ->
       (ty3, WriteBorrow)
    | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
    | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
       type_error (ctx_place ctx) (PointerAccessNotReference ty2)
  in
  (* ... to a record. *)
  let (type_name, type_id, type_args): qident * type_decl_id * ty list = begin
      match ty3 with
      | NamedType (name, id, args, _) ->
         (name, id, args)
      | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | RegionTy _ | ReadRef _
      | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
         type_error (ctx_place ctx) (CantAccessSlotNotRecord { slot_name; ty = ty3 })
    end
  in
  let (source_module, vis, typarams, slots) = get_record_definition (ctx_place ctx) (ctx_env ctx) type_id ty3 in
  (* We can access that record. *)
  let _ =
    if definition_of_type_is_visible_in_module vis source_module (ctx_module_name ctx) then
      ()
    else
      type_error (ctx_place ctx) (PathNotPublic { type_name = original_name type_name; slot_name })
  in
  (* Get the slot with the given name. *)
  let (TypedSlot (_, slot_ty)) = get_slot_with_name (ctx_place ctx) type_name slots slot_name in
  (* Make the slot type. *)
  let bindings: type_bindings = match_typarams_ctx ctx typarams type_args in
  let slot_ty: ty = replace_variables bindings slot_ty in
  (* The result ty is a reference to the type of the slot. *)
  let ty: ty =
    match mode with
    | ReadBorrow -> ReadRef (slot_ty, region)
    | WriteBorrow -> WriteRef (slot_ty, region)
  in
  (* Return *)
  TPointerSlotAccessor (expr, slot_name, ty)

and augment_array_index (ctx: expr_ctx) (span: Span.span) (expr: aexpr) (index_expr: aexpr): texpr =
  (* Augment the expression and the index expression. *)
  let expr: texpr = infer ctx expr
  and index_expr: texpr = infer_index ctx index_expr in
  expect_value_of_type_ctx ctx index_type index_expr;
  (* The type of the expression is a read reference, or a span. *)
  match (get_type (ctx_place ctx) expr) with
  | ReadRef (ty, reg) -> begin
      let elem_ty: ty =
        match ty with
        | Span (ty, _) ->
           ty
        | SpanMut (ty, _) ->
           ty
        | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _
        | RegionTy _ | ReadRef _ | WriteRef _ | TyVar _ | Address _ | Pointer _
        | FnPtr _ ->
           type_error (ctx_place ctx) (CantIndexNotSpan ty)
      in
      TArrayIndex (span, expr, index_expr, elem_ty, reg, ReadBorrow)
    end
  | WriteRef (ty, reg) -> begin
      match ty with
      | Span (elem_ty, _) ->
         (* The write reference is to the variable that holds the span. The
            span is read-only, so its elements are. *)
         TArrayIndex (span, expr, index_expr, elem_ty, reg, ReadBorrow)
      | SpanMut (elem_ty, _) ->
         TArrayIndex (span, expr, index_expr, elem_ty, reg, WriteBorrow)
      | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _
      | RegionTy _ | ReadRef _ | WriteRef _ | TyVar _ | Address _ | Pointer _
      | FnPtr _ ->
         type_error (ctx_place ctx) (CantIndexNotSpan ty)
    end
  | Span (ty, reg) ->
     TSpanIndex (span, expr, index_expr, ty, reg, ReadBorrow)
  | SpanMut (ty, reg) ->
     TSpanIndex (span, expr, index_expr, ty, reg, WriteBorrow)
  | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
  | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
     type_error (ctx_place ctx) (ArrayIndexNotReference (get_type (ctx_place ctx) expr))


(* A value in a place that takes an Index: the index of an array, or a bound of
   a `for` loop. The caller compares the types. The place is not one of those
   that give their type to an operation of Zustral.Decimal (docs/decimal.md,
   section 4.2). *)
and infer_index (ctx: expr_ctx) (value: aexpr): texpr =
  if calls_operation_typed_by_place ctx value then
    infer ctx value
  else
    infer_with_expected ctx value index_type

and check_annotated (ctx: expr_ctx) (expr: aexpr) (target_type: ty): texpr =
  (* A type annotation has three uses:

     1. Clarifying the type of integer and floating point literals.

     2. Converting write references to read references.

     3. Clarifying the type of return type polymorphic functions.

   *)
  (* By giving target_type as the expected type we're doing point 3. *)
  let expr' = infer_with_expected ctx expr target_type in
  (* For 1: if the expression is an int literal and the target type is an
     int type, do the conversion. Similarly, if the expression is a float
     constant and the target type is a float, do the conversion. *)
  if LiteralTyping.annotation_types_literal (ctx_place ctx) target_type expr' then
    TCast (expr', target_type)
  else
    (* Otherwise, if the expression has a mutable reference type and the
       target type is a reference to the same underlying type and underlying
       region, a read reference is a conversion of the expression, which does
       point 2, and a mutable reference is the expression itself (#133). *)
    (match (get_type (ctx_place ctx) expr') with
     | WriteRef (underlying_ty, region) ->
        let to_same_reference (underlying_ty': ty) (region': ref_region) (converted: texpr): texpr =
          match (equal_ty underlying_ty underlying_ty', equal_ty (ty_of_ref_region region) (ty_of_ref_region region')) with
          | (true, true) ->
             converted
          | (false, true) ->
             type_error (ctx_place ctx) (CastDifferentReferences DifferentUnderlyingType)
          | (true, false) ->
             type_error (ctx_place ctx) (CastDifferentReferences DifferentUnderlyingRegion)
          | (false, false) ->
             type_error (ctx_place ctx) (CastDifferentReferences DifferentTypeAndRegion)
        in
        (match target_type with
         | ReadRef (underlying_ty', region') ->
            to_same_reference underlying_ty' region' (TCast (expr', target_type))
         | WriteRef (underlying_ty', region') ->
            to_same_reference underlying_ty' region' expr'
         | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _
         | RegionTy _ | Span _ | SpanMut _ | TyVar _ | Address _
         | Pointer _ | FnPtr _ ->
            type_error (ctx_place ctx) CastWriteRefToNonRef)
     | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _
     | RegionTy _ | ReadRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _
     | FnPtr _ ->
        (match try_match_type (ctx_env ctx, ctx_module_name ctx, ctx_place ctx) target_type (get_type (ctx_place ctx) expr') with
         | Ok _ ->
            (* The two types are of the body being checked, where a type
               variable stands for itself: the match binds nothing
               (TypeMatch.expect_same_type). *)
            expr'
         | Error _ ->
            type_error (ctx_place ctx) (CastInvalid { target = target_type; source = get_type (ctx_place ctx) expr' })))

(* The arguments of a call where nothing says what type the call has. A list
   that does not have one argument for each parameter is typed as if no type
   reached it: the caller reports it. *)
and augment_arglist (ctx: expr_ctx) (name: qident) (args: abstract_arglist): typed_arglist =
  let typed_by_parameters: typed_arglist option =
    Option.bind (signature_of_called ctx name) (fun (params, _) ->
        arguments_of_call_typed_by_its_place (fun parameter arg -> Some (infer_argument_with_declared_type ctx params parameter arg)) params args)
  in
  match (typed_by_parameters, args) with
  | (Some arglist, _) ->
     arglist
  | (None, Positional args) ->
     TPositionalArglist (List.map (fun a -> infer_before_place_types_literal ctx a) args)
  | (None, Named pairs) ->
     TNamedArglist (List.map (fun (n, v) -> (n, infer_before_place_types_literal ctx v)) pairs)

(* The arguments of a call in a place that expects the type `expected`. The
   type reaches an argument through the type variables of the signature that it
   fixes (#55). When an argument has another type than the place gives it, the
   arguments decide, as they do where no type reaches: they are typed again
   without the types of the place. A place that expects a read reference
   accepts such a call, when the call gives a write reference. Every other
   place reports the type that the call has. *)
and augment_arglist_with_expected (ctx: expr_ctx) (name: qident) (args: abstract_arglist) (expected: ty): typed_arglist =
  let typed_by_place: typed_arglist option =
    Option.bind (signature_of_called ctx name) (fun (params, declared_rt) ->
        let fixed: (identifier * ty) list = types_of_parameters_fixed_by_place_of_call (ctx_env ctx, ctx_module_name ctx, ctx_place ctx) params ~declared_rt ~expected in
        let infer_argument (parameter: identifier) (arg: aexpr): texpr option =
          match List.find_opt (fun (n, _) -> equal_identifier n parameter) fixed with
          | Some (_, ty) -> infer_argument_with_expected ctx arg ty
          | None -> Some (infer_argument_with_declared_type ctx params parameter arg)
        in
        arguments_of_call_typed_by_its_place infer_argument params args)
  in
  match typed_by_place with
  | Some arglist -> arglist
  | None -> augment_arglist ctx name args

(* A call of an operation of Zustral.Decimal. `expected` is the type that
   reaches the call. *)
and augment_decimal_operation (ctx: expr_ctx) (span: Span.span) (name: qident) (operation: decimal_operation) (args: abstract_arglist) (expected: ty option): texpr =
  match operation with
  | RoundedOperation (operator, failure) ->
     augment_rounded_operation ctx span name operator failure args expected
  | DecimalConversion conversion ->
     augment_conversion ctx span name conversion args expected
  | CheckedSum operator ->
     augment_checked_sum ctx span name operator args expected
  | ParseDecimal ->
     augment_parse ctx span name args expected

(* A call of an operation that divides or multiplies Decimals and rounds, which
   becomes a call of the function that does it. `expected` is the type that
   reaches the call. No type reaches the two operands (docs/decimal.md, section
   4.3), and the type that the operation declares for the rounding mode reaches
   that. *)
and augment_rounded_operation (ctx: expr_ctx) (span: Span.span) (name: qident) (operator: decimal_rounded_operator) (failure: decimal_failure) (args: abstract_arglist) (expected: ty option): texpr =
  let place: place = ctx_place ctx and operation: identifier = original_name name in
  let params: ty list = types_of_parameters_of_called ctx name in
  let result_in_expected: (PrecisionAndScaleOfDecimal.t * ty) option =
    Option.bind expected (fun ty -> Option.map (fun result -> (result, ty)) (result_at_place failure ty))
  in
  match (params, args, result_in_expected) with
  | ([_; _; type_of_mode], Positional [left; right; mode], Some (result, expected)) ->
     let left: texpr * int = infer_operand_of_rounded_operation ctx operation left in
     let right: texpr * int =
       if operator = DivideAndRound && is_literal_zero right then
         type_error place DivisorIsZero
       else
         infer_operand_of_rounded_operation ctx operation right
     in
     let mode: texpr = infer_with_expected ctx mode type_of_mode in
     let (function_name, arguments): qident * texpr list = call_of_rounded_operation span operator failure result ~left ~right ~mode in
     augment_call_of_declaration ctx span function_name (TPositionalArglist arguments) (expected_type ctx expected)
  | (_, Positional [_; _; _], _) ->
     type_error place (ResultTypeNotFromPlace { name = operation; operation = RoundedOperation (operator, failure); expected })
  | (_, Positional args, _) ->
     type_error place (CallWrongArity { name = operation; expected = List.length params; actual = List.length args })
  | (_, Named _, _) ->
     type_error place (DecimalOperationNamedArgs operation)

(* An operand of a division or of a rounded product, with its scale. *)
and infer_operand_of_rounded_operation (ctx: expr_ctx) (operation: identifier) (operand: aexpr): texpr * int =
  let value: texpr = infer_argument_without_type_of_place ctx operand in
  let scale: int = scale_of_operand (ctx_place ctx) operation value in
  check_no_integer_division ctx operation operand;
  (value, scale)

(* A call of a conversion, which becomes calls of the functions that do it.
   `expected` is the type that reaches the call. No type reaches the operand, as
   in a division. *)
and augment_conversion (ctx: expr_ctx) (span: Span.span) (name: qident) (conversion: decimal_conversion) (args: abstract_arglist) (expected: ty option): texpr =
  let place: place = ctx_place ctx and operation: identifier = original_name name in
  let params: ty list = types_of_parameters_of_called ctx name in
  match (args, conversion_at_place conversion expected) with
  | (Positional (operand :: mode as args), Some conversion) when List.compare_lengths args params = 0 ->
     let value: texpr = infer_argument_without_type_of_place ctx operand in
     (* A `/` of floats keeps the fraction. *)
     if not (equal_ty (get_type place value) DoubleFloat) then
       check_no_integer_division ctx operation operand;
     let mode: texpr list = List.map2 (infer_with_expected ctx) mode (List.tl params) in
     let call (function_name: string) (arguments: texpr list): texpr =
       let from_context: context_bindings = Option.fold ~none:(no_expected_type place) ~some:(expected_type ctx) expected in
       augment_call_of_declaration ctx span (function_of_decimal_module function_name) (TPositionalArglist arguments) from_context
     in
     convert place span operation call conversion ~operand:value ~mode
  | (Positional args, None) when List.compare_lengths args params = 0 ->
     type_error place (ResultTypeNotFromPlace { name = operation; operation = DecimalConversion conversion; expected })
  | (Positional args, _) ->
     type_error place (CallWrongArity { name = operation; expected = List.length params; actual = List.length args })
  | (Named _, _) ->
     type_error place (DecimalOperationNamedArgs operation)

and types_of_parameters_of_called (ctx: expr_ctx) (name: qident): ty list =
  List.map (fun (ValueParameter (_, ty)) -> ty) (Option.fold ~none:[] ~some:fst (signature_of_called ctx name))

(* Section 5.3 of docs/decimal.md. *)
and check_no_integer_division (ctx: expr_ctx) (operation: identifier) (operand: aexpr): unit =
  match integer_division_in_operand operand with
  | NoDivision -> ()
  | Division -> type_error (ctx_place ctx) (IntegerDivisionInDecimalOperand operation)
  | ComputedFromLiterals -> type_error (ctx_place ctx) (ComputedIntegerInDecimalOperand operation)

(* A call of `checkedAdd` or `checkedSubtract`, which becomes a call of the
   function that does it. A type reaches the operands by the rule of `+`, and
   the type of the place is the one in the `Option` (docs/decimal.md, section
   4.3). It has to reach only when neither operand decides its type: the
   operands give the type of the result. *)
and augment_checked_sum (ctx: expr_ctx) (span: Span.span) (name: qident) (operator: decimal_additive_operator) (args: abstract_arglist) (expected: ty option): texpr =
  let place: place = ctx_place ctx and operation: identifier = original_name name in
  let decimal_of_place: ty option =
    Option.map (fun precision_and_scale -> Decimal precision_and_scale)
      (Option.bind (Option.bind expected type_in_option) precision_and_scale_of_type)
  in
  match args with
  | Positional [left; right] ->
     let (left, right): texpr * texpr =
       match (place_decides_type ctx left && place_decides_type ctx right, decimal_of_place) with
       | (true, Some decimal) ->
          let left = infer_with_expected ctx left decimal in
          (left, infer_with_expected ctx right decimal)
       | (true, None) ->
          type_error place (ResultTypeNotFromPlace { name = operation; operation = CheckedSum operator; expected })
       | (false, _) ->
          infer_operands ctx (infer_with_expected ctx) left right
     in
     let (function_name, arguments): qident * texpr list = call_of_checked_sum place operation operator left right in
     augment_call_of_declaration ctx span function_name (TPositionalArglist arguments) (no_expected_type place)
  | Positional args ->
     type_error place (CallWrongArity { name = operation; expected = 2; actual = List.length args })
  | Named _ ->
     type_error place (DecimalOperationNamedArgs operation)

(* A call of `parse`, which becomes a call of the function that reads the text.
   That function declares the type of the text. *)
and augment_parse (ctx: expr_ctx) (span: Span.span) (name: qident) (args: abstract_arglist) (expected: ty option): texpr =
  let place: place = ctx_place ctx and name: identifier = original_name name in
  let parsed_in_expected: (PrecisionAndScaleOfDecimal.t * ty) option =
    Option.bind expected (fun ty -> Option.map (fun parsed -> (parsed, ty)) (Option.bind (type_in_option ty) precision_and_scale_of_type))
  in
  match (args, parsed_in_expected) with
  | (Positional [text], Some (parsed, expected)) ->
     let (function_name, arguments): qident * texpr list = call_of_parse parsed (infer ctx text) in
     augment_call_of_declaration ctx span function_name (TPositionalArglist arguments) (expected_type ctx expected)
  | (Positional [_], None) ->
     type_error place (ResultTypeNotFromPlace { name; operation = ParseDecimal; expected })
  | (Positional args, _) ->
     type_error place (CallWrongArity { name; expected = 1; actual = List.length args })
  | (Named _, _) ->
     type_error place (DecimalOperationNamedArgs name)

(* An argument whose type the place of the call does not say. The type that its
   parameter is declared with reaches it, when that type has no type variables
   (#75). The caller compares the two types. *)
and infer_argument_with_declared_type (ctx: expr_ctx) (params: value_parameter list) (parameter: identifier) (arg: aexpr): texpr =
  let is_declared_without_type_variables (ValueParameter (name, ty): value_parameter): bool =
    equal_identifier name parameter && TypeVarSet.is_empty (type_variables ty)
  in
  match List.find_opt is_declared_without_type_variables params with
  | Some (ValueParameter (_, ty)) -> infer_with_expected ctx arg ty
  | None -> infer_before_place_types_literal ctx arg

(* An argument whose parameter the place of the call gives the type `expected`,
   or None when it does not have that type. A literal that the rules for
   literals accept takes the type, as in a branch of an `if` expression. *)
and infer_argument_with_expected (ctx: expr_ctx) (arg: aexpr) (expected: ty): texpr option =
  let value: texpr = infer_with_expected ctx arg expected in
  if equal_ty expected (get_type (ctx_place ctx) value) then
    Some value
  else if LiteralTyping.literal_matches (ctx_place ctx) expected value then
    Some (TImplicitCast (value, expected))
  else
    None

(* The operands are given twice: as written, which says whether one is a lone
   literal, and with their types. *)
and augment_arithmetic (ctx: expr_ctx) (span: Span.span) (op: arithmetic_operator) (lhs: aexpr) (rhs: aexpr) ((lhs', rhs'): texpr * texpr) (from_context: context_bindings): texpr =
  match arithmetic_on_decimals (ctx_place ctx) span op lhs' rhs' with
  | Some arithmetic ->
     arithmetic
  | None ->
     augment_arithmetic_as_method_call ctx span op lhs rhs (lhs', rhs') from_context

and augment_arithmetic_as_method_call (ctx: expr_ctx) (span: Span.span) (op: arithmetic_operator) (lhs: aexpr) (rhs: aexpr) ((lhs', rhs'): texpr * texpr) (from_context: context_bindings): texpr =
  (* Get the types. *)
  let lhs_ty = get_type (ctx_place ctx) lhs'
  and rhs_ty = get_type (ctx_place ctx) rhs'
  in
  (* A lone literal takes the type of the other operand, and has to fit it like
     the initial value of a `let`. Otherwise the left operand decides. The
     other operand's type is of the body being checked: a type variable stands
     for itself, and no literal has its type. *)
  let operand_ty =
    match (LiteralTyping.is_numeric_literal lhs, LiteralTyping.is_numeric_literal rhs) with
    | (true, false) ->
       expect_value_of_type_ctx ctx rhs_ty lhs';
       rhs_ty
    | (false, true) ->
       expect_value_of_type_ctx ctx lhs_ty rhs';
       lhs_ty
    | _ ->
       lhs_ty
  in
  let augment_arithmetic_call _ =
    (* Because method calls don't implement the lenient type checking
       rules for arithmetic, we have to cast the arguments to their
       expected types, so that constants are allowed to be used as
       arguments. This means we have to transform a `ty` into a type
       specifier. *)
    let op_name = BuiltInNames.arithmetic_method_name op in
    let op_qname = make_qident (pervasive_module_name, make_ident op_name, make_ident op_name) in
    let args: typed_arglist = TPositionalArglist [
                                  TImplicitCast (lhs', operand_ty);
                                  TImplicitCast (rhs', operand_ty);
                                ]
    in
    (* The operator names the method of Pervasive, not a local variable of
       the method's name (#138). *)
    augment_call_of_declaration ctx span op_qname args from_context
  in
  (* Are the types the same? *)
  if equal_ty lhs_ty rhs_ty then
    (* If the types are the same type, check it is a numeric type. *)
    if (is_numeric lhs_ty) then
      augment_arithmetic_call ()
    else
      type_error (ctx_place ctx) (ArithmeticNotNumeric lhs_ty)
  else
    (* If the types are different, check if at least one operator is a constant.*)
    if (LiteralTyping.is_numeric_literal lhs) <> (LiteralTyping.is_numeric_literal rhs) then
      (* A lone literal was checked when choosing `operand_ty`. Two literals of
         different types are an integer and a float, and neither decides. *)
      augment_arithmetic_call ()
    else
      type_error (ctx_place ctx) (ArithmeticIncompatibleTypes { lhs = lhs_ty; rhs = rhs_ty })
