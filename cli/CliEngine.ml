(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Zustral_core
open CliParser
open Version
open CRenderer
open Os
open ReadSourceFileThatMustBeUtf8
open Error
open SourceContext

(* Source map stuff *)

(* Map of filenames to file contents. *)
module SourceMap =
  Map.Make(
      struct
        type t = string
        let compare a b = compare a b
      end
    )

type source_map = string SourceMap.t

(* Parsing file contents *)

let make_module_source (m: mod_source): Pipeline.module_source =
  match m with
  | ModuleSource { inter_path; body_path; } ->
     Pipeline.TwoFileModuleSource {
         int_filename = inter_path;
         int_code = read_source_file_that_must_be_utf8 inter_path;
         body_filename = body_path;
         body_code = read_source_file_that_must_be_utf8 body_path
       }
  | ModuleBodySource { body_path; } ->
     Pipeline.BodyModuleSource {
         body_filename = body_path;
         body_code = read_source_file_that_must_be_utf8 body_path
       }

let parse_source_files (mods: mod_source list): (Pipeline.module_source list * source_map) =
  let contents = List.map make_module_source mods in
  (* Build source map for error handling. The built-in modules are in it, so
     that an error in one of them shows its lines too (issue #172). *)
  let source_maps =
    List.map (fun source ->
        match source with
        | Pipeline.TwoFileModuleSource { int_filename; int_code; body_filename; body_code; } ->
           let smap = SourceMap.empty in
           let smap = SourceMap.add int_filename int_code smap in
           let smap = SourceMap.add body_filename body_code smap in
           smap
        | Pipeline.BodyModuleSource { body_filename; body_code; } ->
           let smap = SourceMap.empty in
           let smap = SourceMap.add body_filename body_code smap in
           smap)
      (contents @ BuiltInModuleSources.built_in_module_sources)
  in
  let source_map =
    List.fold_left
      (fun sm sm' -> SourceMap.union (fun _ v _ -> Some v) sm sm')
      (SourceMap.empty)
      source_maps
  in
  (contents, source_map)

(* Execution *)

open Outcome.Syntax

let rec exec (cmd: cmd): unit =
  match cmd with
  | HelpCommand ->
     print_usage ()
  | VersionCommand ->
     print_version ()
  | CompileHelp ->
     print_compile_usage ()
  | WholeProgramCompile { modules; target } ->
     exec_compile modules target

and print_usage _: unit =
  print_endline ("zustral " ^ version_string);
  print_endline "";
  print_endline "Usage:";
  print_endline "    zustral [options] <command>";
  print_endline "";
  print_endline "Options:";
  print_endline "    --help     Print this text.";
  print_endline "    --version  Print the compiler's version.";
  print_endline "";
  print_endline "Commands:";
  print_endline "    compile    Compile modules."

and print_version _: unit =
  print_endline version_string

and print_compile_usage _: unit =
  print_endline "zustral compile";
  print_endline "";
  print_endline "Usage:";
  print_endline "    zustral compile [options] <module...>";
  print_endline "";
  print_endline "Options:";
  print_endline "    --help          Print this text.";
  print_endline "    --target-type   One of `exe`, `tc`, `c`. Default is `exe`.";
  print_endline "    --output        Path to the output file.";
  print_endline "    --entrypoint    The name of the entrypoint function, in the";
  print_endline "                    format `<module name>:<function name>`.";
  print_endline "    --no-entrypoint  Don't compile an entrypoint. Incompatible with";
  print_endline "                    `exe` target.";
  print_endline "    --error-format  One of `plain`, `json`. Default is `plain`. With";
  print_endline "                    `json`, every error is printed as JSON, also an";
  print_endline "                    error of the command line.";
  print_endline "";
  print_endline "Positional arguments:";
  print_endline "    module    Of the form 'file.zui,file.zum' for modules with";
  print_endline "              both an interface and body file, or 'file.zum' for";
  print_endline "              modules with only a body."

and exec_compile (modules: mod_source list) (target: target): unit =
  (* Parse source files *)
  let (mods, source_map): (Pipeline.module_source list * source_map) = parse_source_files modules in
  (* The compiler returns its errors. An exception that a bug in it lets out
     goes on to Cli.main, which reports it as an internal error. *)
  match Result.join (Outcome.catch (fun () -> exec_target mods target)) with
  | Ok () ->
     ()
  | Error (first, _) ->
     (* The compiler stops at its first error (issue #57), so there are none
        after it. Cli.main reports it, as it reports every error. *)
     raise (Zustral_error (try_adding_source_ctx first source_map))

and try_adding_source_ctx (error: zustral_error) (source_map: source_map): zustral_error =
  let (ZustralError { location; _ }) = error in
  let source_ctx_of_span (span: Span.span): source_ctx option =
    let (Span { filename; _ }) = span in
    Option.map (fun code -> get_source_ctx code span) (SourceMap.find_opt filename source_map)
  in
  match Option.bind (location_span location) source_ctx_of_span with
  | Some ctx ->
     add_source_ctx error ctx
  | None ->
     error

(** Compile the modules and write what the target asks for. The errors of the
    compiler, and those of writing the output and running `cc`, are in the
    result. *)
and exec_target (mods: Pipeline.module_source list) (target: target): unit Outcome.t =
  match target with
  | TypeCheck ->
     (* Compile everything, emit no code. *)
     Compiler.check mods
  | Executable { bin_path; entrypoint; } ->
     let* (code: string) = compile_to_c mods (Some entrypoint) in
     Outcome.catch (fun () ->
         (* Write the output to a temporary file, which `cc` compiles. *)
         let cfile: string = create_temporary_file_with_suffix ".c" in
         (* The file may be gone already (a cleaner of the temporary directory):
            removing it must not replace the result of the compilation. *)
         Fun.protect ~finally:(fun () -> if Sys.file_exists cfile then Sys.remove cfile) (fun () ->
             write_string_to_file cfile code;
             let _ = compile_c_code cfile bin_path in
             ()))
  | CStandalone { output_path; entrypoint; } ->
     let* (code: string) = compile_to_c mods entrypoint in
     Outcome.catch (fun () -> write_string_to_file output_path code)

(** Compile the modules to C. Without an entrypoint, the result is a
    library. *)
and compile_to_c (mods: Pipeline.module_source list) (entrypoint: entrypoint option): string Outcome.t =
  let entrypoint =
    Option.map (fun (Entrypoint (module_name, name): entrypoint) -> (module_name, name)) entrypoint
  in
  Outcome.map render_program (Compiler.compile mods entrypoint)
