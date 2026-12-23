(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open Identifier
open Stages.AstDB
open Stages.Tast

let arguments_of_call_typed_by_its_place (infer_argument: identifier -> aexpr -> texpr option) (params: value_parameter list) (args: abstract_arglist): typed_arglist option =
  let rec infer_each (args: (identifier * aexpr) list): (identifier * texpr) list option =
    match args with
    | (parameter, arg) :: rest ->
       Option.bind (infer_argument parameter arg) (fun value ->
           Option.map (fun values -> (parameter, value) :: values) (infer_each rest))
    | [] ->
       Some []
  in
  match args with
  | Named pairs ->
     Option.map (fun pairs -> TNamedArglist pairs) (infer_each pairs)
  | Positional args when List.compare_lengths params args = 0 ->
     let names: identifier list = List.map (fun (ValueParameter (name, _)) -> name) params in
     Option.map (fun pairs -> TPositionalArglist (List.map snd pairs)) (infer_each (List.combine names args))
  | Positional _ ->
     None
