(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
(** Sources of the builtin modules and the prelude, injected into OCaml source
    by the concat_builtins.py script. *)

(** Source code of the Zustral.Pervasive interface file. *)
val pervasive_interface_source: string
(** Source code of the Zustral.Pervasive body file. *)
val pervasive_body_source: string

(** Source code of the Zustral.Memory interface file. *)
val memory_interface_source: string
(** Source code of the Zustral.Memory body file. *)
val memory_body_source: string

(** Source code of the Zustral.Decimal interface file. *)
val decimal_interface_source: string
(** Source code of the Zustral.Decimal body file. *)
val decimal_body_source: string

(** The C that every program starts with: the check of the C compiler and the
    target, prelude.c, and what prints a Decimal, with the files of
    decimal-runtime/ that it needs. *)
val prelude_c: string
