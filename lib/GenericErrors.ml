(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
(** The errors that have no category yet, and their wording. *)
open Identifier
open Type
open MonoType
open TypeParameter
open ErrorText

(** What a name that was not found was expected to name. *)
type name_kind =
  | CallableName
  | VariableName

let name_kind_word (kind: name_kind): string =
  match kind with
  | CallableName -> "callable"
  | VariableName -> "variable"

type t =
  | UnknownName of { kind: name_kind; name: identifier }
  | CannotAssignToConstant
  | CannotAssignToParameter
  | CantAssignToImmutableVar of identifier
  | RefTransformNeedsRef of ty
  | VarCollidesWithDecl of identifier
  | WrongNumberOfArguments of { expected: int; actual: int }
  | BrokenOrphanRule
  | OverlappingInstances
  | DuplicateTypeParameter of type_parameter option
  | TypeWrongArity of { typename: identifier; expected: int; actual: int option }
  | BorrowExpressionNotAllowed
  | BadWhitespaceEscape
  | UnknownEscapeSequence of string
  | SymbolImportedTwice
  | VariableAlreadyExists of identifier
  | ParameterNotFound
  | ParameterArgumentLengthMismatch of { parameters: type_parameter list; arguments: mono_ty list }
  | RegionAlreadyExists
  | NoBindingForParameter of identifier
  | InstanceOverlapTypeNotAllowed
  | FreeTypeWithNonFreeArgument of qident
  | AssignToNonMutableReference of ty
  | ReborrowOfNonMutableReference of ty
  | LeftoverArguments
  | GenericDeclarationUsesItselfWithDeeperTypeArguments of { declaration: identifier; times_deepened: int }

let render (error: t): err_text =
  match error with
  | UnknownName { kind; name } ->
     [
       Text "I can't find a ";
       Text (name_kind_word kind);
       Text " named ";
       Code (ident_string name);
       Text "."
     ]
  | CannotAssignToConstant ->
     [
       Text "Cannot assign a value to a constant."
     ]
  | CannotAssignToParameter ->
     [
       Text "Cannot assign a value to a function parameter."
     ]
  | CantAssignToImmutableVar name ->
     [
       Text "Cannot assign a value to ";
       Code (ident_string name);
       Text " because it is immutable."
     ]
  | RefTransformNeedsRef ty ->
     [
       Text "The head of a reference transform expression must be of a reference type, but I got ";
       Type ty
     ]
  | VarCollidesWithDecl name ->
     [
       Text "The variable ";
       Code (ident_string name);
       Text " collides with the name of a declaration."
     ]
  | WrongNumberOfArguments { expected; actual } ->
     [
       Text "Wrong number of arguments. Expected ";
       Code (string_of_int expected);
       Text " and got ";
       Code (string_of_int actual);
       Text "."
     ]
  | BrokenOrphanRule ->
     [
       Text "Orphan rule broken: typeclass and type are both foreign."
     ]
  | OverlappingInstances ->
     [
       Text "Instance overlaps."
     ]
  | DuplicateTypeParameter param ->
     (match param with
      | Some param -> [
          Text "Duplicate type parameter ";
          Code (typaram_name param |> ident_string)
        ]
      | None -> [
          Text "Multiple type parameters have the same name.";
        ])
  | TypeWrongArity { typename; expected; actual } ->
     (let text = [
        Text "The type ";
        Code (ident_string typename);
        Text " expects ";
        Code (string_of_int expected);
        Text " type arguments";
      ]
      in
      text @ match actual with
      | Some actual -> [
          Text ", but I only found ";
          Code (string_of_int actual);
          Text " arguments."
        ]
      | None -> [Text "."])
  | BorrowExpressionNotAllowed ->
     [
       Text "Borrow expressions not allowed in this context."
     ]
  | BadWhitespaceEscape ->
     [
       Text "Bad whitespace escape sequence"
     ]
  | UnknownEscapeSequence character_after_backslash ->
     [
       Code ("\\" ^ character_after_backslash);
       Text " is not an escape sequence. A string can have ";
       Code "\\n";
       Text ", ";
       Code "\\r";
       Text ", ";
       Code "\\t";
       Text ", ";
       Code "\\'";
       Text ", ";
       Code "\\\"";
       Text ", ";
       Code "\\\\";
       Text ", and whitespace between two backslashes."
     ]
  | SymbolImportedTwice ->
     [
       Text "Cannot add symbol to the import map twice."
     ]
  | VariableAlreadyExists name ->
     [
       Text "Another variable named ";
       Code (ident_string name);
       Text " is in scope here. A variable cannot hide another, so give one of the two another name."
     ]
  | ParameterNotFound ->
     [
       Text "Parameter not found."
     ]
  | ParameterArgumentLengthMismatch { parameters; arguments } ->
     [
       Text ("Parameter list and argument list don't have the same length:\n\nparameters:\n"
             ^ (String.concat ", " (List.map show_type_parameter parameters))
             ^ "\narguments:\n"
             ^ (String.concat ", " (List.map show_mono_ty arguments)))
     ]
  | RegionAlreadyExists ->
     [
       Text "Region map already has a region with this name"
     ]
  | NoBindingForParameter name ->
     [
       Text ("No binding for this parameter: " ^ (ident_string name))
     ]
  | InstanceOverlapTypeNotAllowed ->
     [
       Text "Not allowed"
     ]
  | FreeTypeWithNonFreeArgument name ->
     [
       Text ("Free type called with non-free argument: " ^ (qident_debug_name name))
     ]
  | AssignToNonMutableReference ty ->
     [
       Text ("Can't assign: lvalue is not a mutable reference: " ^ (type_string ty))
     ]
  | ReborrowOfNonMutableReference ty ->
     [
       Text ("Cannot reborrow something that is not a mutable reference: " ^ (type_string ty))
     ]
  | LeftoverArguments ->
     [
       Text "There are leftover arguments."
     ]
  | GenericDeclarationUsesItselfWithDeeperTypeArguments { declaration; times_deepened } ->
     [
       Text "The generic declaration ";
       Code (ident_string declaration);
       Text " keeps using itself with type arguments that nest deeper: ";
       Code (string_of_int times_deepened);
       Text " times, each deeper than every one before.";
       Break;
       Text "The compiler makes a copy of a generic declaration for each list of type arguments it is used with. A generic function or type that uses itself with a type argument that grows at each use, such as ";
       Code "Option[T]";
       Text " for its type parameter ";
       Code "T";
       Text ", needs copies without end."
     ]
