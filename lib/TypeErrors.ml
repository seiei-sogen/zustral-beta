(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
(** The type errors, and their wording. *)
open Identifier
open Type
open TypeParameter
open ErrorText

(** Where a condition is. *)
type condition =
  | IfExpressionCondition
  | IfStatementCondition
  | WhileStatementCondition

(** The kinds of type whose values are built with a constructor. *)
type aggregate =
  | RecordAggregate
  | UnionAggregate

let aggregate_word (aggregate: aggregate): string =
  match aggregate with
  | RecordAggregate -> "record"
  | UnionAggregate -> "union"

(** The operands of a logical operator, under the operator: negation has one,
    conjunction and disjunction have two. *)
type logical_operands =
  | NegationOperand of ty
  | ConjunctionOperands of ty * ty
  | DisjunctionOperands of ty * ty

(** How the reference a cast asks for differs from the reference it is given. *)
type reference_difference =
  | DifferentUnderlyingType
  | DifferentUnderlyingRegion
  | DifferentTypeAndRegion

(** The two arguments of a Decimal type. *)
type decimal_type_argument =
  | PrecisionArgument
  | ScaleArgument

let decimal_type_argument_word (argument: decimal_type_argument): string =
  match argument with
  | PrecisionArgument -> "precision"
  | ScaleArgument -> "scale"

(** What declares a type parameter, as an error names it. An instance has no
    name of its own, so it is named by its typeclass and its argument (#175). *)
type type_parameter_owner =
  | DeclarationNamed of identifier
  | InstanceOfTypeclass of { typeclass: identifier; argument: ty }

let wording_of_type_parameter_owner (owner: type_parameter_owner): err_text =
  match owner with
  | DeclarationNamed name ->
     [Text " of "; Code (ident_string name)]
  | InstanceOfTypeclass { typeclass; argument } ->
     [Text " of the instance of the typeclass "; Code (ident_string typeclass); Text " for "; Type argument]

type t =
  | ArithmeticIncompatibleTypes of { lhs: ty; rhs: ty }
  | ArithmeticNotNumeric of ty
  | DecimalDividedWithOperator of ty
  | ProductPrecisionAboveLargest of { lhs: ty; rhs: ty; precision: int }
  | DecimalMultipliedByInteger of { decimal: PrecisionAndScaleOfDecimal.t; integer: ty; digits: int }
  (** [digits]: of the least Decimal type that holds every value of the integer
      type. *)
  | ComparisonOperandNotComparable of ty
  | ArithmeticNegationOperandNotSigned of ty
  | ArithmeticNegationTypeArgumentNotSigned of ty
  | CannotBorrowImmutableVarMutably of identifier
  | CannotBorrowParamMutably of { name: identifier; ty: ty }
  | CannotBorrowConstant of identifier
  | CallNonCallable of ty
  | CallWrongArity of { name: identifier; expected: int; actual: int }
  | CallArgumentNameUnknown of { name: identifier; parameters: identifier list }
  | CallArgumentNameRepeated of identifier
  | CaseNonExhaustive
  | CaseNonPublic
  | CaseNonUnion of ty
  | CaseNotImportedUnderThatName of { union_type: ty; case_name: identifier }
  | CaseWrongSlots of { binding_names: identifier list; slot_names: identifier list }
  | CastDifferentReferences of reference_difference
  | CastInvalid of { target: ty; source: ty }
  | CastWriteRefToNonRef
  | ConditionNotBoolean of { condition: condition; ty: ty }
  | ConstructorNotNamed of aggregate
  | ConstructorNotPublic of identifier
  | ConstructorWrongArgs of aggregate
  | DereferenceNonReference of ty
  | DestructureNonRecord of ty
  | DestructureNotPublic of ty
  | DestructureWrongSlots of ty
  | DiscardLinear of universe
  | ExpressionNotConstant
  | ForBoundNotIndex of { bound: Common.loop_bound; ty: ty }
  | FunPointerNamedArgs
  | IfInequal of { lhs: ty; rhs: ty }
  | LogicalOperandsNotBoolean of logical_operands
  | NoSuchSlot of { type_name: identifier; slot_name: identifier }
  | NoSuitableInstance of { typeclass: identifier; ty: ty }
  | PathNotPublic of { type_name: identifier; slot_name: identifier }
  | PathNotRecord of ty
  | SlotWrongType of { name: identifier; expected: ty; actual: ty }
  | UnconstrainedGenericFunction of identifier
  | UnconstrainedTypeParameter of { typeclass: identifier; typaram: identifier }
  | CantAccessSlotNotRecord of { slot_name: identifier; ty: ty }
  | CantIndexNotSpan of ty
  | ExportDisallowedType of ty
  | ImportDisallowedType of { function_name: identifier; parameter: identifier option; ty: ty }
  (** [parameter] is [None] for the return type. *)
  | TyparamRedefinition of { param: type_parameter; was: ty; redef: ty }
  | TyparamBindingWrongUniverse of { param: type_parameter; ty: ty; expected: universe; actual: universe }
  | InstanceArgumentWrongUniverse of { ty: ty; expected: universe; actual: universe }
  | TypeMismatch of { expected: ty; actual: ty }
  | UnsatisfiedConstraint of { tyvar: type_var; ty: ty; typeclass: sident }
  | ConstraintNotTypeclass of { tyvar: type_var; owner: type_parameter_owner; typeclass: sident }
  | ConstraintUnknownTypeclass of { tyvar: type_var; owner: type_parameter_owner; typeclass: sident }
  | ConstraintOnRegionParameter of { tyvar: type_var; owner: type_parameter_owner; typeclass: sident }
  | TypeArgumentWrongUniverse of { param: type_parameter; expected: universe; actual: universe }
  | UnresolvedType of identifier
  | IntegerDoesNotFit of { literal: NumberLiteral.int_literal; ty: ty }
  | DivisorIsZero
  | PointerAccessNotReference of ty
  | ArrayIndexNotReference of ty
  | CaseNotUnionOrReference of ty
  | ReferenceRegionNotARegion of ty
  | IntegerLiteralGivenToTypeOtherThanDecimal of { typename: identifier; literal: NumberLiteral.int_literal }
  | DecimalTypeArgumentNotPlainIntegerLiteral of decimal_type_argument
  | DecimalTypeArgumentOutOfRange of PrecisionAndScaleOfDecimal.out_of_range
  | LiteralNotExactInDecimal of { literal: NumberLiteral.t; precision_and_scale: PrecisionAndScaleOfDecimal.t }
  | LiteralFormNotDecimal of { literal: NumberLiteral.t; ty: ty }
  | LiteralWithoutDecimalType of NumberLiteral.t
  | LiteralExpressionWithoutDecimalType
  | ComputedIntegerNotDecimal of ty
  (** The value of an expression of integer literals where a Decimal type is
      expected. *)
  | ResultTypeNotFromPlace of { name: identifier; operation: Common.decimal_operation; expected: ty option }
  (** [expected] is [None] where no type reaches the call. *)
  | OperandNotDecimalOrInteger of { operation: identifier; ty: ty }
  | IntegerDivisionInDecimalOperand of identifier
  | ComputedIntegerInDecimalOperand of identifier
  | OperandNotRoundable of { operation: identifier; ty: ty }
  | OperandNotDecimal of { operation: identifier; ty: ty }
  | WidenedTypeTooNarrow of { operation: identifier; source: ty; integer_digits: int; fraction_digits: int; target: PrecisionAndScaleOfDecimal.t }
  (** The digits are the most that a value of [source] has before and after the
      decimal point. *)
  | IntegerTypeDoesNotHoldDecimal of { operation: identifier; source: ty; target: ty; widest: PrecisionAndScaleOfDecimal.t option }
  (** [widest] is the widest Decimal type of which [target] holds every value. *)
  | ConversionWithoutDecimal of { operation: identifier; source: ty; target: ty }
  | OperandOfCheckedSumNotDecimal of { operation: identifier; ty: ty }
  | DecimalOperationNamedArgs of identifier
  | DecimalOperationAsValue of { name: identifier; operation: Common.decimal_operation }

(* Names in code, separated by commas. *)
let code_list (names: string list): err_text =
  List.concat (List.mapi (fun i name -> if i = 0 then [Code name] else [Text ", "; Code name]) names)

let render (error: t): err_text =
  match error with
  | ArithmeticIncompatibleTypes { lhs; rhs } ->
     [
       Text "Both operands to an arithmetic expression must be compatible types. The LHS has type ";
       Type lhs;
       Text " but the RHS has type ";
       Type rhs;
       Text "."
     ]
  | ArithmeticNotNumeric ty ->
     [
       Text "Both operands of an arithmetic operator must be numeric types, but ";
       Type ty;
       Text " is not."
     ]
  | DecimalDividedWithOperator ty ->
     [
       Text "The operator ";
       Code "/";
       Text " does not divide a value of the type ";
       Type ty;
       Text ": the result has to be rounded, and the operator does not say how. Use ";
       Code "divide";
       Text ", which takes a rounding mode."
     ]
  | ProductPrecisionAboveLargest { lhs; rhs; precision } ->
     [
       Text "The product of a ";
       Type lhs;
       Text " and a ";
       Type rhs;
       Text " has a precision of ";
       Code (string_of_int precision);
       Text ", but a ";
       Code BuiltInNames.(type_name Decimal);
       Text " has at most ";
       Code (string_of_int PrecisionAndScaleOfDecimal.largest_precision);
       Text ". Multiply with ";
       Code (BuiltInNames.multiply_name ^ "(a, b, mode)");
       Text ", which rounds the product to the type of its place, or convert one of the two to a type with a lower precision first."
     ]
  | DecimalMultipliedByInteger { decimal; integer; digits } ->
     let largest: text_elem = Code (string_of_int PrecisionAndScaleOfDecimal.largest_precision) in
     let digits_that_fit: int = PrecisionAndScaleOfDecimal.largest_precision - decimal.precision in
     let converted (operation: string) (digits: int): text_elem =
       Code ("(" ^ operation ^ "(x) : Decimal[" ^ string_of_int digits ^ ", 0])")
     in
     [
       Text "A ";
       Type (Decimal decimal);
       Text " cannot be multiplied by a value of the integer type ";
       Type integer;
       Text ". Convert it to a ";
       Code BuiltInNames.(type_name Decimal);
       Text " first"
     ]
     @ (if digits <= digits_that_fit then
          [Text ", as in "; converted BuiltInNames.widen_name digits; Text ", a type that holds every "; Type integer; Text "."]
        else if digits_that_fit > 0 then
          [
            Text ", as in ";
            converted BuiltInNames.exact_name digits_that_fit;
            Text ". With a type that holds every ";
            Type integer;
            Text ", the precision of the product would be above ";
            largest;
            Text "."
          ]
        else
          [
            Text ", and the ";
            Type (Decimal decimal);
            Text " to a type with a lower precision: the precision of the product can be at most ";
            largest;
            Text "."
          ])
  | ComparisonOperandNotComparable ty ->
     [
       Text "Values of the type ";
       Type ty;
       Text " cannot be compared.";
       Break;
       Text "Only values of ";
       Code "Unit";
       Text ", ";
       Code "Bool";
       Text ", an integer type, a float type, a Decimal type, ";
       Code "Address";
       Text ", ";
       Code "Pointer";
       Text ", or a function pointer type can be compared."
     ]
  | ArithmeticNegationOperandNotSigned ty ->
     [
       Text "Only a value of a signed integer type, of a float type, of a Decimal type, or of a type parameter with the constraint ";
       Code BuiltInNames.trapping_arithmetic_name;
       Text " can be negated, but this value has the type ";
       Type ty;
       Text "."
     ]
  | ArithmeticNegationTypeArgumentNotSigned ty ->
     [
       Text "A generic function negates a value of a type parameter, and the type given for that parameter is ";
       Type ty;
       Text ". Only a value of a signed integer type or of a float type can be negated."
     ]
  | CannotBorrowImmutableVarMutably name ->
     [
       Text "Cannot borrow the variable ";
       Code (ident_string name);
       Text " mutably because the variable is immutable."
     ]
  | CannotBorrowParamMutably { name; ty } ->
     [
       Text "Cannot borrow the variable ";
       Code (ident_string name);
       Text " mutably because it is a function parameter, and therefore immutable.";
       Text "\nYou can move it to a mutable local variable: ";
       Code ("var mut_" ^ (ident_string name) ^ ": " ^ (type_string ty) ^ " := " ^ (ident_string name) ^ ";");
     ]
  | CannotBorrowConstant name ->
     [
       Text "Cannot borrow the constant ";
       Code (ident_string name);
       Text ": only a variable can be borrowed."
     ]
  | CallNonCallable ty ->
     [
       Text "The type ";
       Type ty;
       Text " is neither a function, method or function pointer, and cannot be called."
     ]
  | CallWrongArity { name; expected; actual } ->
     [
       Text "The callable ";
       Code (ident_string name);
       Text " expects ";
       Text (string_of_int expected);
       Text " argument";
       Text (if expected = 1 then " " else "s ");
       Text "but ";
       Text (string_of_int actual);
       Text (if actual = 1 then " was " else " were ");
       Text "given."
     ]
  | CallArgumentNameUnknown { name; parameters } ->
     [
       Text "There is no parameter named ";
       Code (ident_string name);
       Text ". The parameters are ";
     ]
     @ code_list (List.map ident_string parameters)
     @ [
       Text "."
     ]
  | CallArgumentNameRepeated name ->
     [
       Text "The argument ";
       Code (ident_string name);
       Text " is given more than once."
     ]
  | CaseNonExhaustive ->
     [
       Text "Non-exhaustive case statement."
     ]
  | CaseNonPublic ->
     [
       Text "Union must be public or from the same module to be used in a case statement."
     ]
  | CaseNonUnion ty ->
     [
       Text "The case expression has type ";
       Type ty;
       Text " which is not a union type."
     ]
  | CaseNotImportedUnderThatName { union_type; case_name } ->
     [
       Text "The union ";
       Type union_type;
       Text " has a case named ";
       Code (ident_string case_name);
       Text ", but the module does not import that case under that name. A ";
       Code "when";
       Text " names a case by the name the module imports it under."
     ]
  | CaseWrongSlots { binding_names; slot_names } ->
     [
       Text "The set of slots (";
       Code (String.concat ", " (List.map ident_string binding_names));
       Text ") in the case statement doesn't match the set of slots in the union definition (";
       Code (String.concat ", " (List.map ident_string slot_names));
       Text ")."
     ]
  | CastDifferentReferences difference ->
     (match difference with
      | DifferentUnderlyingType -> [
          Text "Cannot cast a reference to one with a different underlying type."
        ]
      | DifferentUnderlyingRegion -> [
          Text "Cannot cast a reference to one with a different underlying region."
        ]
      | DifferentTypeAndRegion -> [
          Text "Cannot cast a reference to one with a different underlying type and region."
        ])
  | CastInvalid { target; source } ->
     [
       Text "Cannot cast to ";
       Type target;
       Text " from ";
       Type source
     ]
  | CastWriteRefToNonRef ->
     [
       Text "Write references can only be casted to a read reference."
     ]
  | ConditionNotBoolean { condition; ty } ->
     let (kind, form) = match condition with
       | IfExpressionCondition -> ("if", "expression")
       | IfStatementCondition -> ("if", "statement")
       | WhileStatementCondition -> ("while", "statement")
     in
     [
       Text "The condition in ";
       Code kind;
       Text "-";
       Text form;
       Text "s should be a boolean type, but is ";
       Type ty
     ]
  | ConstructorNotNamed aggregate ->
     [
       Text "Arguments to ";
       Text (aggregate_word aggregate);
       Text " constructor must be named."
     ]
  | ConstructorNotPublic type_name ->
     [
       Text "The type ";
       Code (ident_string type_name);
       Text " is not a public record and so cannot be constructed."
     ]
  | ConstructorWrongArgs aggregate ->
     [
       Text "Arguments to ";
       Text (aggregate_word aggregate);
       Text " constructor have the wrong names."
     ]
  | DereferenceNonReference ty ->
     [
       Text "Only references can be dereferenced, but ";
       Type ty;
       Text " is not."
     ]
  | DestructureNonRecord ty ->
     [
       Text "The type ";
       Type ty;
       Text " cannot be destructured because it is not a record."
     ]
  | DestructureNotPublic ty ->
     [
       Text "The type ";
       Type ty;
       Text " is not a public record and so cannot be destructured."
     ]
  | DestructureWrongSlots ty ->
     [
       Text "The set of slots mentioned differs from the set of slots in ";
       Type ty;
     ]
  | DiscardLinear universe ->
     [
       Text "Cannot discard a value in the ";
       Code (universe_string universe);
       Text " universe."
     ]
  | ExpressionNotConstant ->
     [
       Text "The expression is not a valid constant expression."
     ]
  | ForBoundNotIndex { bound; ty } ->
     let word = match bound with
       | Common.InitialLoopBound -> "initial"
       | Common.FinalLoopBound -> "final"
     in
     [
       Text "The ";
       Text word;
       Text " bound of a ";
       Code "for";
       Text " loop has the type ";
       Type ty;
       Text ", but it must have the type ";
       Type index_type;
       Text "."
     ]
  | FunPointerNamedArgs ->
     [
       Text "You can't call a function pointer with a named argument list, because function pointers don't preserve parameter names, so we wouldn't know how to assign arguments to parameters."
     ]
  | IfInequal { lhs; rhs } ->
     [
       Text "The branches of the ";
       Code "if";
       Text "-expression have different types: ";
       Type lhs;
       Text " and ";
       Type rhs
     ]
  | LogicalOperandsNotBoolean operands ->
     (* The operator's word is a piece of text of its own: the JSON form of a
        message lists its pieces. *)
     let both_operands (operator: string) (first: ty) (second: ty): err_text =
       [
         Text "Both operands of a ";
         Text operator;
         Text " operator must be boolean expressions, but they have types ";
         Type first;
         Text " and ";
         Type second
       ]
     in
     (match operands with
      | NegationOperand ty ->
         [
           Text "The operand of a ";
           Text "negation";
           Text " operator must be a boolean expression, but it has the type ";
           Type ty
         ]
      | ConjunctionOperands (first, second) ->
         both_operands "conjunction" first second
      | DisjunctionOperands (first, second) ->
         both_operands "disjunction" first second)
  | NoSuchSlot { type_name; slot_name } ->
     [
       Text "The type ";
       Code (ident_string type_name);
       Text " has no slot with name ";
       Code (ident_string slot_name)
     ]
  | NoSuitableInstance { typeclass; ty } ->
     [
       Text "The typeclass ";
       Code (ident_string typeclass);
       Text " has no instance which matches for ";
       Type ty
     ]
  | PathNotPublic { type_name; slot_name } ->
     [
       Text "The slot ";
       Code (ident_string slot_name);
       Text " is not publically visible in the type ";
       Code (ident_string type_name);
       Text " and so cannot be read."
     ]
  | PathNotRecord ty ->
     [
       Text "Cannot take a path of the type ";
       Type ty;
       Text " because it is not a record."
     ]
  | SlotWrongType { name; expected; actual } ->
     [
       Text "The slot ";
       Code (ident_string name);
       Text " should have type ";
       Type expected;
       Text " but is declared to have type ";
       Type actual
     ]
  | UnconstrainedGenericFunction name ->
     [
       Code (ident_string name);
       Text " is generic but unconstrained, so its type is ambiguous.";
       Break;
       Text "Consider clarifying its type using a cast."
     ]
  | UnconstrainedTypeParameter { typeclass; typaram } ->
     [
       Text "The type parameter ";
       Code (ident_string typaram);
       Text " does not implement the type class ";
       Code (ident_string typeclass);
       Break;
       Text "Consider adding a constraint to the type parameter."
     ]
  | CantAccessSlotNotRecord { slot_name; ty } ->
     [
       Text "Can't access the slot ";
       Code (ident_string slot_name);
       Text " because the type ";
       Type ty;
       Text " is not a record."
     ]
  | CantIndexNotSpan ty ->
     [
       Text "I can't use the array indexing operator here, because the type ";
       Type ty;
       Text " is not a span."
     ]
  | ExportDisallowedType ty ->
     [
       Text "The type ";
       Type ty;
       Text " is not allowed in the signature of an exported function."
     ]
  | ImportDisallowedType { function_name; parameter; ty } ->
     (match parameter with
      | Some parameter ->
         [Text "The type "; Type ty; Text " of the parameter "; Code (ident_string parameter)]
      | None ->
         [Text "The return type "; Type ty])
     @ [
         Text " is not allowed in the signature of the imported function ";
         Code (ident_string function_name);
         Text "."
       ]
  | TyparamRedefinition { param; was; redef } ->
     [
       Text "The type parameter ";
       Code (typaram_name param |> ident_string);
       Text " cannot be bound to both ";
       Type was;
       Text " and ";
       Type redef;
     ]
  | TyparamBindingWrongUniverse { param; ty; expected; actual } ->
     [
       Text "The type parameter ";
       Code (typaram_name param |> ident_string);
       Text " must be ";
       Code (universe_string expected);
       Text " but ";
       Type ty;
       Text " is ";
       Code (universe_string actual)
     ]
  | InstanceArgumentWrongUniverse { ty; expected; actual } ->
     [
       Text "Cannot define an instance with argument ";
       Type ty;
       Text " because it should belong to the ";
       Code (universe_string expected);
       Text " universe, but it is actually in the ";
       Code (universe_string actual);
       Text " universe."
     ]
  | TypeMismatch { expected; actual } ->
     [
       Text "Expected a value of type ";
       Type expected;
       Text ", but got a value of type ";
       Type actual;
       Text "."
     ]
  | UnsatisfiedConstraint { tyvar; ty; typeclass } ->
     let (TypeVariable (tyvar_name, _, _, _, _)) = tyvar in
     [
       Text "Type constraint not satisfied: the type ";
       Type ty;
       Text " does not implement the typeclass ";
       Code (ident_string (sident_name typeclass));
       Text ".";
       Break;
       Text "This constraint is for the type variable ";
       Code (ident_string tyvar_name);
       Text "."
     ]
  | ConstraintNotTypeclass { tyvar; owner; typeclass } ->
     let (TypeVariable (tyvar_name, _, _, _, _)) = tyvar in
     [Text "The type parameter "; Code (ident_string tyvar_name)]
     @ wording_of_type_parameter_owner owner
     @ [
         Text " is constrained by ";
         Code (ident_string (sident_name typeclass));
         Text ", which is not a typeclass. A constraint must name a typeclass."
       ]
  | ConstraintUnknownTypeclass { tyvar; owner; typeclass } ->
     let (TypeVariable (tyvar_name, _, _, _, _)) = tyvar in
     [Text "The type parameter "; Code (ident_string tyvar_name)]
     @ wording_of_type_parameter_owner owner
     @ [
         Text " is constrained by ";
         Code (ident_string (sident_name typeclass));
         Text ", but no typeclass with that name is declared or imported."
       ]
  | ConstraintOnRegionParameter { tyvar; owner; typeclass } ->
     let (TypeVariable (tyvar_name, _, _, _, _)) = tyvar in
     [Text "The type parameter "; Code (ident_string tyvar_name)]
     @ wording_of_type_parameter_owner owner
     @ [
         Text " is constrained by ";
         Code (ident_string (sident_name typeclass));
         Text ", but it is a region. A region is the argument of no instance, so a type parameter of the ";
         Code "Region";
         Text " universe cannot have a constraint."
       ]
  | TypeArgumentWrongUniverse { param; expected; actual } ->
     [
       Text "The type parameter ";
       Code (typaram_name param |> ident_string);
       Text " is expected to be ";
       Code (universe_string expected);
       Text " but the supplied argument is ";
       Code (universe_string actual)
     ]
  | UnresolvedType name ->
     [
       Text "Unable to find a type with the name ";
       Code (ident_string name);
       Text ".";
       Break;
       Text "Consider importing it, if it is defined in another module."
     ]
  | IntegerDoesNotFit { literal; ty } ->
     (* The message shows the literal's value in decimal, whatever the literal
        looked like (NumberLiteral.int_text). *)
     [
       Text "The integer ";
       Code (NumberLiteral.int_text literal);
       Text" does not fit the type ";
       Type ty;
       Text "."
     ]
  | DivisorIsZero ->
     [
       Text "The divisor of this division is zero."
     ]
  | PointerAccessNotReference ty ->
     [
       Text "The type ";
       Type ty;
       Text " is not a reference."
     ]
  | ArrayIndexNotReference ty ->
     [
       Text "Expected the head of an array indexing operator to be a reference, but found the type ";
       Type ty
     ]
  | CaseNotUnionOrReference ty ->
     [
       Text "The type for the expression in a case statement must be a union or a reference to a union, but I got ";
       Type ty
     ]
  | ReferenceRegionNotARegion ty ->
     [
       Text "The region of a reference or a span must be a region, such as ";
       Code "Static";
       Text " or a type parameter of the ";
       Code "Region";
       Text " universe, but ";
       Type ty;
       Text " is not a region."
     ]
  | IntegerLiteralGivenToTypeOtherThanDecimal { typename; literal } ->
     [
       Text "Only ";
       Code BuiltInNames.(type_name Decimal);
       Text " takes integer literals as type arguments, but I found ";
       Code literal.written;
       Text " among the type arguments of ";
       Code (ident_string typename);
       Text "."
     ]
  | DecimalTypeArgumentNotPlainIntegerLiteral argument ->
     [
       Text "The ";
       Text (decimal_type_argument_word argument);
       Text " of a ";
       Code BuiltInNames.(type_name Decimal);
       Text " must be an integer literal in decimal digits, without a sign or digit separators, as in ";
       Code "Decimal[7, 2]";
       Text "."
     ]
  | DecimalTypeArgumentOutOfRange (PrecisionOutOfRange precision) ->
     [
       Text "The precision of a ";
       Code BuiltInNames.(type_name Decimal);
       Text " must be from ";
       Code "1";
       Text " to ";
       Code (string_of_int PrecisionAndScaleOfDecimal.largest_precision);
       Text ", but it is ";
       Code (Z.to_string precision);
       Text "."
     ]
  | DecimalTypeArgumentOutOfRange (ScaleOutOfRange { precision; scale }) ->
     [
       Text "The scale of a ";
       Code BuiltInNames.(type_name Decimal);
       Text " must be from ";
       Code "0";
       Text " to its precision, ";
       Code (string_of_int precision);
       Text ", but it is ";
       Code (Z.to_string scale);
       Text "."
     ]
  | LiteralNotExactInDecimal { literal; precision_and_scale } ->
     [
       Text "The type ";
       Type (Decimal precision_and_scale);
       Text " cannot hold the value of the literal ";
       Code (NumberLiteral.written_text literal);
       Text " exactly. It holds up to ";
       Code (string_of_int (precision_and_scale.precision - precision_and_scale.scale));
       Text " digits before the decimal point and up to ";
       Code (string_of_int precision_and_scale.scale);
       Text " after it."
     ]
  | LiteralFormNotDecimal { literal; ty } ->
     [
       Text "The literal ";
       Code (NumberLiteral.written_text literal);
       Text " cannot be a ";
       Type ty;
       Text ". Write it in decimal digits without an exponent, as in ";
       Code "1234.50";
       Text "."
     ]
  | LiteralWithoutDecimalType literal ->
     [
       Text "No type reaches the literal ";
       Code (NumberLiteral.written_text literal);
       Text " here, so only an integer in decimal digits can be a ";
       Code BuiltInNames.(type_name Decimal);
       Text ". Write the type of any other literal, as in ";
       Code "(0.10 : Decimal[3, 2])";
       Text ", or use a constant that has a type."
     ]
  | LiteralExpressionWithoutDecimalType ->
     [
       Text "No type reaches this expression made of number literals, so it cannot be a ";
       Code BuiltInNames.(type_name Decimal);
       Text ". Write its value as one literal: an integer in decimal digits, or a literal with its type, as in ";
       Code "(0.10 : Decimal[3, 2])";
       Text "."
     ]
  | ComputedIntegerNotDecimal ty ->
     [
       Text "An expression made of integer literals is computed with integers, so it cannot be a ";
       Type ty;
       Text ". Write its value as one literal, as in ";
       Code "1234.50";
       Text "."
     ]
  | ResultTypeNotFromPlace { name; operation; expected } ->
     let (kind, arguments, example): string * string * string =
       match operation with
       | RoundedOperation (_, StopsTheProgram) -> ("Decimal type", "a, b, mode", "Decimal[9, 2]")
       | RoundedOperation (_, GivesNone) -> ("Option of a Decimal type", "a, b, mode", "Option[Decimal[9, 2]]")
       | DecimalConversion Widen -> ("Decimal type or the integer type", "x", "Decimal[9, 2]")
       | DecimalConversion Approximate -> ("Decimal type", "x", "Decimal[9, 2]")
       | DecimalConversion (Exact StopsTheProgram) -> ("Decimal type or the integer type", "x", "Decimal[9, 2]")
       | DecimalConversion (Exact GivesNone) -> ("Option of a Decimal type or of an integer type", "x", "Option[Decimal[9, 2]]")
       | DecimalConversion (Round StopsTheProgram) -> ("Decimal type or the integer type", "x, mode", "Decimal[9, 2]")
       | DecimalConversion (Round GivesNone) -> ("Option of a Decimal type or of an integer type", "x, mode", "Option[Decimal[9, 2]]")
       | CheckedSum (AddDecimals | SubtractDecimals) -> ("Option of a Decimal type", "a, b", "Option[Decimal[9, 2]]")
       | ParseDecimal -> ("Option of a Decimal type", "text", "Option[Decimal[9, 2]]")
     in
     [
       Text "The result of ";
       Code (ident_string name);
       Text (" has the " ^ kind ^ " that its place expects, but ")
     ]
     @ (match expected with
        | Some ty -> [Text "this place expects the type "; Type ty]
        | None -> [Text "no type reaches this place"])
     @ [
         Text ". Annotate the call with the type of its result, as in ";
         Code ("(" ^ ident_string name ^ "(" ^ arguments ^ ") : " ^ example ^ ")");
         Text "."
       ]
  | OperandNotDecimalOrInteger { operation; ty } ->
     [
       Text "An operand of ";
       Code (ident_string operation);
       Text " has a Decimal type or an integer type, but this one has the type ";
       Type ty;
       Text "."
     ]
  | OperandNotRoundable { operation; ty } ->
     [
       Text "The operand of ";
       Code (ident_string operation);
       Text " has a Decimal type, an integer type or the type ";
       Type DoubleFloat;
       Text ", but this one has the type ";
       Type ty;
       Text "."
     ]
     @ (if equal_ty ty SingleFloat then
          [Text " Convert it to "; Type DoubleFloat; Text " first, with "; Code "toFloat64"; Text ", which gives an "; Code "Option[Float64]"; Text "."]
        else
          [])
  | OperandNotDecimal { operation; ty } ->
     [
       Text "The operand of ";
       Code (ident_string operation);
       Text " has a Decimal type, but this one has the type ";
       Type ty;
       Text "."
     ]
  | WidenedTypeTooNarrow { operation; source; integer_digits; fraction_digits; target } ->
     let lacking (where: string) ~(needed: int) ~(held: int): err_text =
       if needed > held then
         [
           Text " It has ";
           Code (string_of_int held);
           Text (" digits " ^ where ^ " the decimal point, and a value of ");
           Type source;
           Text " has up to ";
           Code (string_of_int needed);
           Text "."
         ]
       else
         []
     in
     [
       Code (ident_string operation);
       Text " converts to a type that holds every value of the type of its operand, and ";
       Type (Decimal target);
       Text " does not hold every ";
       Type source;
       Text "."
     ]
     @ lacking "before" ~needed:integer_digits ~held:(target.precision - target.scale)
     @ lacking "after" ~needed:fraction_digits ~held:target.scale
     @ [
         Text " Write a wider type, or convert with ";
         Code BuiltInNames.exact_name;
         Text ", which stops the program when the type does not hold the value, or with ";
         Code BuiltInNames.round_name;
         Text "."
       ]
  | IntegerTypeDoesNotHoldDecimal { operation; source; target; widest } ->
     [
       Code (ident_string operation);
       Text " converts to a type that holds every value of the type of its operand, and ";
       Type target;
       Text " does not hold every ";
       Type source;
       Text "."
     ]
     @ (match widest with
        | Some widest -> [Text " The widest Decimal type that it holds is "; Type (Decimal widest); Text "."]
        | None -> [Text " It holds no negative value."])
     @ [
         Text " Convert with ";
         Code BuiltInNames.exact_name;
         Text ", which stops the program when the type does not hold the value, or with ";
         Code BuiltInNames.round_name;
         Text "."
       ]
  | ConversionWithoutDecimal { operation; source; target } ->
     [
       Code (ident_string operation);
       Text " converts from a Decimal type or to one, and not from the type ";
       Type source;
       Text " to the type ";
       Type target;
       Text "."
     ]
  | IntegerDivisionInDecimalOperand operation ->
     [
       Text "An operand of ";
       Code (ident_string operation);
       Text " divides integers with ";
       Code "/";
       Text ", which drops the fraction. Divide with ";
       Code BuiltInNames.divide_name;
       Text ", or, when the whole part is what you want, give it a name with ";
       Code "let";
       Text " first."
     ]
  | ComputedIntegerInDecimalOperand operation ->
     [
       Text "An operand of ";
       Code (ident_string operation);
       Text " has an expression made of integer literals in it, which is computed with integers. Write its value as one literal."
     ]
  | OperandOfCheckedSumNotDecimal { operation; ty } ->
     [
       Text "An operand of ";
       Code (ident_string operation);
       Text " has a Decimal type, but this one has the type ";
       Type ty;
       Text "."
     ]
  | DecimalOperationNamedArgs operation ->
     [
       Text "The arguments of ";
       Code (ident_string operation);
       Text " are given by position, without names."
     ]
  | DecimalOperationAsValue { name; operation } ->
     let source_of_type: string =
       match operation with
       | RoundedOperation _ | DecimalConversion (Widen | Exact _ | Round _) | ParseDecimal ->
          " takes the type of its result from the place it is called in"
       | CheckedSum _ ->
          " takes the type of its result from its operands"
       | DecimalConversion Approximate ->
          " takes a Decimal of any precision and scale"
     in
     [
       Code (ident_string name);
       Text (source_of_type ^ ", so it can only be called, and is not a value.")
     ]
