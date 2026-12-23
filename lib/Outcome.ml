(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Error

type errors = zustral_error * zustral_error list

type 'a t = ('a, errors) result

let catch (f: unit -> 'a): 'a t =
  try
    Ok (f ())
  with Zustral_error error ->
    Error (error, [])

module Syntax = struct
  let ( let* ) = Result.bind
end
open Syntax

let map: ('a -> 'b) -> 'a t -> 'b t = Result.map

let map_errors (f: zustral_error -> zustral_error) (outcome: 'a t): 'a t =
  Result.map_error (fun (first, rest) -> (f first, List.map f rest)) outcome

let traverse (f: 'a -> 'b t) (list: 'a list): 'b list t =
  let rec traverse_rest (results_from_last_to_first: 'b list) (list: 'a list): 'b list t =
    match list with
    | [] ->
       Ok (List.rev results_from_last_to_first)
    | first :: rest ->
       (match f first with
        | Ok first ->
           traverse_rest (first :: results_from_last_to_first) rest
        | Error errors ->
           (* To report the errors of every element (issue #57), go on with
              [rest] here and put its errors after these. The
              callers already take a list of errors, but this function is not
              the only place that has to change:
              - cli/CliEngine.ml (exec_compile) prints the first error of the
                list and drops the rest;
              - lib/CombiningPass.ml (combine) chains the traversal of the
                interface and the one of the body with [let*], so the body is
                not looked at after an error in the interface;
              - BodyExtractionPass.extract_bodies and CodeGen.gen_module go
                through the declarations inside one [Outcome.catch], which
                ends at the first error. They do not call this function. *)
           Error errors)
  in
  traverse_rest [] list

let traverse_with_context (f: ('c * 'a) -> ('c * 'b) t) (ctx: 'c) (list: 'a list): ('c * 'b list) t =
  let rec traverse_rest (ctx: 'c) (results_from_last_to_first: 'b list) (list: 'a list): ('c * 'b list) t =
    match list with
    | [] ->
       Ok (ctx, List.rev results_from_last_to_first)
    | first :: rest ->
       let* (ctx, first) = f (ctx, first) in
       traverse_rest ctx (first :: results_from_last_to_first) rest
  in
  traverse_rest ctx [] list
