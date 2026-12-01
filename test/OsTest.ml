(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_cli.Os
open TestUtil

let test_run_command _ =
  let (CommandOutput { command; code; stdout; stderr }) = run_command "echo derp" in
  eq "echo derp" command;
  eq 0 code;
  eq "derp" stdout;
  eq "" stderr

(* Issue #173: a command that writes more to stderr than a pipe holds (65536
   bytes on Linux) finishes, and all of its stderr comes back. Before,
   `run_command` read the stdout of the command to its end first, the command
   waited for room in the pipe of its stderr, and neither finished. *)
let test_run_command_that_writes_much_to_stderr _ =
  let (CommandOutput { code; stdout; stderr; _ }) =
    run_command "echo out; head -c 300000 /dev/zero | tr '\\0' 'x' >&2; exit 3"
  in
  eq 3 code;
  eq "out" stdout;
  eq 300000 (String.length stderr)

(* The shell reports a command it cannot parse on its own stderr, before it
   runs anything: that report comes back too. *)
let test_run_command_that_the_shell_cannot_parse _ =
  let (CommandOutput { code; stdout; stderr; _ }) = run_command "echo 'unterminated" in
  eq 2 code;
  eq "" stdout;
  eq true (String.length stderr > 0)

(* A signal gives 128 and the system's number of the signal, as a shell
   reports it (issue #144). SIGKILL is 9 and SIGTERM 15 on every system.
   `run_command` never sees a stopped process: it waits for the command to
   finish. *)
let test_exit_code _ =
  eq 3 (Zustral_cli.ProcessStatus.exit_code (Unix.WEXITED 3));
  eq 137 (Zustral_cli.ProcessStatus.exit_code (Unix.WSIGNALED Sys.sigkill));
  eq 143 (Zustral_cli.ProcessStatus.exit_code (Unix.WSTOPPED Sys.sigterm))

(* Issue #93: a file of a million lines is read without running out of
   stack. A command-line test would need a fixture of megabytes. *)
let test_read_file_of_a_million_lines _ =
  let line_count = 1_000_000 in
  let path = Filename.temp_file "zustral_test_" ".zum" in
  let contents =
    Fun.protect ~finally:(fun () -> Sys.remove path) (fun () ->
        let channel = open_out path in
        for _ = 1 to line_count do output_string channel "a\n" done;
        close_out channel;
        read_file_to_string path)
  in
  eq (2 * line_count - 1) (String.length contents)

(* Issue #194: the paths reach the C compiler as they are, also with a space
   and with characters the shell reads. A command-line test cannot hold a
   space: the runner splits `args.txt` at white space. *)
let test_compile_c_code_with_paths_the_shell_would_split _ =
  let directory = Filename.temp_file "zustral_test_" " with a space; and 'quotes'" in
  Sys.remove directory;
  Sys.mkdir directory 0o700;
  let source_path = Filename.concat directory "the source.c" in
  let output_path = Filename.concat directory "the output" in
  let output_exists =
    Fun.protect ~finally:(fun () -> ignore (Sys.command ("rm -r " ^ Filename.quote directory))) (fun () ->
        write_string_to_file source_path "int main(void) { return 0; }\n";
        ignore (compile_c_code source_path output_path);
        Sys.file_exists output_path)
  in
  eq true output_exists

let suite =
  "Operating system" >::: [
      "run_command" >:: test_run_command;
      "run_command of a command that writes much to stderr" >:: test_run_command_that_writes_much_to_stderr;
      "run_command of a command that the shell cannot parse" >:: test_run_command_that_the_shell_cannot_parse;
      "compile_c_code with paths the shell would split" >:: test_compile_c_code_with_paths_the_shell_would_split;
      "exit_code" >:: test_exit_code;
      "read a file of a million lines" >:: test_read_file_of_a_million_lines
    ]

let _ = run_test_tt_main suite
