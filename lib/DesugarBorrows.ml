(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Stages
open Identifier
open Common
open Span

(* Lift anonymous borrows from expressions. *)

type acc_rec = { original: qident; rename: qident; mode: borrow_stmt_kind }
type acc = acc_rec list

(* A name that starts with `_`, so that no variable or declaration the user
   writes has it (issue #250). *)
let make_rename (supply: Supply.t) (original: qident): qident * Supply.t =
  let (fresh_id, supply) = Supply.next_borrow_rename supply in
  let rename = make_ident ("_tmp_ref" ^ string_of_int fresh_id) in
  (make_qident (source_module_name original, rename, rename), supply)

let make_mode (mode: borrowing_mode): borrow_stmt_kind =
  match mode with
  | ReadBorrow -> Read
  | WriteBorrow -> Write

let rec lift_borrows (supply: Supply.t) (expr: AstDP.aexpr) (acc: acc): AstDB.aexpr * acc * Supply.t =
  match expr with
  | AstDP.NilConstant -> (AstDB.NilConstant, acc, supply)
  | AstDP.BoolConstant b -> (AstDB.BoolConstant b, acc, supply)
  | AstDP.IntConstant i -> (AstDB.IntConstant i, acc, supply)
  | AstDP.FloatConstant f -> (AstDB.FloatConstant f, acc, supply)
  | AstDP.StringConstant s -> (AstDB.StringConstant s, acc, supply)
  | AstDP.Variable id -> (AstDB.Variable id, acc, supply)
  | AstDP.Temporary id -> (AstDB.Temporary id, acc, supply)
  | AstDP.BorrowExpr (mode, original) ->
    let (rename, supply) = make_rename supply original in
    let acc_rec = { original; rename; mode=make_mode mode } in
    let renamed_expr = AstDB.Variable rename in
    (renamed_expr, acc_rec :: acc, supply)
  | AstDP.Reborrow original ->
    let (rename, supply) = make_rename supply original in
    let acc_rec = { original; rename; mode = Reborrow } in
    let renamed_expr = AstDB.Variable rename in
    (renamed_expr, acc_rec :: acc, supply)
  | AstDP.FunctionCall (span, id, args) ->
    let (args', acc, supply) = lift_arglist supply args acc in
    let expr' = AstDB.FunctionCall (span, id, args') in
    (expr', acc, supply)
  | AstDP.ArithmeticExpression (span, op, left, right) ->
    let (left', acc, supply) = lift_borrows supply left acc in
    let (right', acc, supply) = lift_borrows supply right acc in
    (AstDB.ArithmeticExpression (span, op, left', right'), acc, supply)
  | AstDP.ArithmeticNegation (span, operand) ->
    let (operand', acc, supply) = lift_borrows supply operand acc in
    (AstDB.ArithmeticNegation (span, operand'), acc, supply)
  | AstDP.Comparison (op, left, right) ->
    let (left', acc, supply) = lift_borrows supply left acc in
    let (right', acc, supply) = lift_borrows supply right acc in
    (AstDB.Comparison (op, left', right'), acc, supply)
  | AstDP.Conjunction (left, right) ->
    let (left', acc, supply) = lift_borrows supply left acc in
    let (right', acc, supply) = lift_borrows supply right acc in
    (AstDB.Conjunction (left', right'), acc, supply)
  | AstDP.Disjunction (left, right) ->
    let (left', acc, supply) = lift_borrows supply left acc in
    let (right', acc, supply) = lift_borrows supply right acc in
    (AstDB.Disjunction (left', right'), acc, supply)
  | AstDP.Negation expr' ->
    let (expr'', acc, supply) = lift_borrows supply expr' acc in
    (AstDB.Negation expr'', acc, supply)
  | AstDP.IfExpression (cond, then', else') ->
    let (cond', acc, supply) = lift_borrows supply cond acc in
    let (then'', acc, supply) = lift_borrows supply then' acc in
    let (else'', acc, supply) = lift_borrows supply else' acc in
    (AstDB.IfExpression (cond', then'', else''), acc, supply)
  | AstDP.Embed (ty, str, exprs) ->
    let (exprs', acc, supply) = lift_borrows_list supply exprs acc in
    (AstDB.Embed (ty, str, exprs'), acc, supply)
  | AstDP.Deref expr' ->
    let (expr'', acc, supply) = lift_borrows supply expr' acc in
    (AstDB.Deref expr'', acc, supply)
  | AstDP.Typecast (expr', ty) ->
    let (expr'', acc, supply) = lift_borrows supply expr' acc in
    (AstDB.Typecast (expr'', ty), acc, supply)
  | AstDP.SizeOf ty -> (AstDB.SizeOf ty, acc, supply)
  | AstDP.SlotAccessor (subpath, name) ->
     let (subpath, acc, supply) = lift_borrows supply subpath acc in
     (AstDB.SlotAccessor (subpath, name), acc, supply)
  | AstDP.PointerSlotAccessor (subpath, name) ->
     let (subpath, acc, supply) = lift_borrows supply subpath acc in
     (AstDB.PointerSlotAccessor (subpath, name), acc, supply)
  | AstDP.ArrayIndex (span, subpath, expr) ->
     let (subpath, acc, supply) = lift_borrows supply subpath acc in
     let (expr, acc, supply) = lift_borrows supply expr acc in
     (AstDB.ArrayIndex (span, subpath, expr), acc, supply)

and lift_arglist (supply: Supply.t) (args: AstDP.abstract_arglist) (acc: acc): (AstDB.abstract_arglist * acc * Supply.t) =
  match args with
  | AstDP.Positional exprs ->
    let (exprs', acc', supply) = lift_borrows_list supply exprs acc in
    (AstDB.Positional exprs', acc', supply)
  | AstDP.Named pairs ->
    let (pairs', acc', supply) = lift_named_arg_pairs supply pairs acc in
    (AstDB.Named pairs', acc', supply)

and lift_named_arg_pairs (supply: Supply.t) (pairs: (identifier * AstDP.aexpr) list) (acc: acc): ((identifier * AstDB.aexpr) list * acc * Supply.t) =
  let ((acc, supply), l) = Util.map_with_context (fun ((acc, supply), pair) ->
                     let (name, expr) = pair in
                     let (expr, acc, supply) = lift_borrows supply expr acc in
                     let pair = (name, expr) in
                     ((acc, supply), pair))
                   (acc, supply)
                   pairs
  in
  (l, acc, supply)

and lift_borrows_list (supply: Supply.t) (exprs: AstDP.aexpr list) (acc: acc): (AstDB.aexpr list * acc * Supply.t) =
  let ((acc, supply), l) = Util.map_with_context (fun ((acc, supply), expr) ->
                     let (expr, acc, supply) = lift_borrows supply expr acc in
                     ((acc, supply), expr))
                   (acc, supply)
                   exprs
  in
  (l, acc, supply)

(* Wrap statements in borrow statements *)

let anonymous_region (supply: Supply.t): identifier * Supply.t =
  let (fresh_id, supply) = Supply.next_borrow_region supply in
  (make_ident ("_tmp_region_" ^ string_of_int fresh_id), supply)

(* `span` is where an error of the borrows is reported, and an error of a
   statement in them that has no span of its own. *)
let wrap_stmt_with_borrows_at (span: span) (supply: Supply.t) (stmt: AstDB.astmt) (acc: acc): AstDB.astmt * Supply.t =
  let wrap_with_borrow ((stmt, supply): AstDB.astmt * Supply.t) (acc_rec: acc_rec): AstDB.astmt * Supply.t =
    let (region, supply) = anonymous_region supply in
    (AstDB.ABorrow {
        span;
        original = acc_rec.original;
        rename = local_name acc_rec.rename;
        declared_reference = None;
        region;
        body = stmt;
        mode = acc_rec.mode;
      }, supply)
  in
  List.fold_left wrap_with_borrow (stmt, supply) acc

(* The borrows of a statement that has no span of its own: an error of the
   borrows is reported at the place around the statement. *)
let wrap_stmt_with_borrows (supply: Supply.t) (stmt: AstDB.astmt) (acc: acc): AstDB.astmt * Supply.t =
  wrap_stmt_with_borrows_at empty_span supply stmt acc

(* Transform statements. *)

let rec transform_stmt (supply: Supply.t) (stmt: AstDP.astmt): AstDB.astmt * Supply.t =
  match stmt with
  | AstDP.ASkip span ->
     (AstDB.ASkip span, supply)
  | AstDP.ALet _ | AstDP.ADestructure _ | AstDP.ABlock _ ->
     transform_rest_of_block supply stmt Fun.id
  | AstDP.AAssign (span, path, value) ->
     let (path, acc, supply) = lift_borrows supply path [] in
     let (value, acc, supply) = lift_borrows supply value acc in
     let stmt = AstDB.AAssign (span, path, value) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.AAssignVar (span, name, value) ->
     let (value, acc, supply) = lift_borrows supply value [] in
     let stmt = AstDB.AAssignVar (span, name, value) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.AInitialAssign (name, ty, value) ->
     let (value, acc, supply) = lift_borrows supply value [] in
     let stmt = AstDB.AInitialAssign (name, ty, value) in
     wrap_stmt_with_borrows supply stmt acc
  | AstDP.LetTmp (name, value) ->
     let (value, acc, supply) = lift_borrows supply value [] in
     let stmt = AstDB.LetTmp (name, value) in
     wrap_stmt_with_borrows supply stmt acc
  | AstDP.LetLoopBound (name, bound, value) ->
     let (value, acc, supply) = lift_borrows supply value [] in
     let stmt = AstDB.LetLoopBound (name, bound, value) in
     wrap_stmt_with_borrows supply stmt acc
  | AstDP.AssignTmp (name, value) ->
     let (value, acc, supply) = lift_borrows supply value [] in
     let stmt = AstDB.AssignTmp (name, value) in
     wrap_stmt_with_borrows supply stmt acc
  | AstDP.AIf (span, cond, then', else') ->
     let (cond, acc, supply) = lift_borrows supply cond [] in
     let (then', supply) = transform_stmt supply then' in
     let (else', supply) = transform_stmt supply else' in
     let stmt = AstDB.AIf (span, cond, then', else') in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.AWhen (span, cond, body) ->
     let (cond, acc, supply) = lift_borrows supply cond [] in
     let (body, supply) = transform_stmt supply body in
     let stmt = AstDB.AWhen (span, cond, body) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.ACase (span, expr, whens) ->
     let (expr, acc, supply) = lift_borrows supply expr [] in
     let (whens, supply) = transform_whens supply whens in
     let stmt = AstDB.ACase (span, expr, whens) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.AWhile (span, cond, body) ->
     let (cond, acc, supply) = lift_borrows supply cond [] in
     let (body, supply) = transform_stmt supply body in
     let stmt = AstDB.AWhile (span, cond, body) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.AFor { span; name; initial; final; body } ->
     let (initial, acc, supply) = lift_borrows supply initial [] in
     let (final, acc, supply) = lift_borrows supply final acc in
     let (body, supply) = transform_stmt supply body in
     let stmt = AstDB.AFor { span; name; initial; final; body } in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.ADiscarding (span, expr) ->
     let (expr, acc, supply) = lift_borrows supply expr [] in
     let stmt = AstDB.ADiscarding (span, expr) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.AReturn (span, expr) ->
     let (expr, acc, supply) = lift_borrows supply expr [] in
     let stmt = AstDB.AReturn (span, expr) in
     wrap_stmt_with_borrows_at span supply stmt acc
  | AstDP.ABorrow { span; original; rename; declared_reference; region; body; mode } ->
     let (body, supply) = transform_stmt supply body in
     (AstDB.ABorrow { span; original; rename; declared_reference = Some declared_reference; region; body; mode }, supply)

(* `finish` completes the statements before this one: see the rest of a block
   in Stages. *)
and transform_rest_of_block (supply: Supply.t) (stmt: AstDP.astmt) (finish: AstDB.astmt * Supply.t -> AstDB.astmt * Supply.t): AstDB.astmt * Supply.t =
  match stmt with
  | AstDP.ALet (span, mutability, name, ty, body) ->
     transform_rest_of_block supply body (fun (body, supply) ->
         finish (AstDB.ALet (span, mutability, name, ty, body), supply))
  | AstDP.ADestructure (span, mutability, bindings, value, body) ->
     let (value, acc, supply) = lift_borrows supply value [] in
     transform_rest_of_block supply body (fun (body, supply) ->
         match acc with
         | [] ->
            finish (AstDB.ADestructure (span, mutability, bindings, value, body), supply)
         | _ :: _ ->
            (* The statement holds its body. The borrows last while the value is
               computed and end before the body, as they do for a `let` that
               declares one variable. A temporary holds the value in between. *)
            let (destructured_value, supply) = fresh_ident supply in
            let (borrowed_value, supply) = wrap_stmt_with_borrows_at span supply (AstDB.LetTmp (destructured_value, value)) acc in
            let stmt = AstDB.ADestructure (span, mutability, bindings, AstDB.Temporary destructured_value, body) in
            finish (AstDB.ABlock (empty_span, borrowed_value, stmt), supply))
  | AstDP.ABlock (span, stmt1, stmt2) ->
     let (stmt1, supply) = transform_stmt supply stmt1 in
     transform_rest_of_block supply stmt2 (fun (stmt2, supply) ->
         finish (AstDB.ABlock (span, stmt1, stmt2), supply))
  | AstDP.ASkip _ | AstDP.AAssign _ | AstDP.AAssignVar _ | AstDP.AInitialAssign _ | AstDP.AIf _
  | AstDP.AWhen _ | AstDP.ACase _ | AstDP.AWhile _ | AstDP.AFor _ | AstDP.ABorrow _ | AstDP.ADiscarding _
  | AstDP.AReturn _ | AstDP.LetTmp _ | AstDP.LetLoopBound _ | AstDP.AssignTmp _ ->
     finish (transform_stmt supply stmt)

and transform_whens (supply: Supply.t) (whens: AstDP.abstract_when list): AstDB.abstract_when list * Supply.t =
  Supply.map (fun supply (AstDP.AbstractWhen (id, bindings, body)) ->
    let (body, supply) = transform_stmt supply body in
    (AstDB.AbstractWhen (id, bindings, body), supply)
  ) supply whens

(* For an expression that is in no statement (the value of a constant). There
   is no statement to wrap in a borrow, so a borrow is an error. The supply is
   not returned: a name is taken from it only for a borrow, and then this
   raises. *)
let transform_expr (place: Error.place) (supply: Supply.t) (expr: AstDP.aexpr): AstDB.aexpr =
  let (expr, acc, _) = lift_borrows supply expr [] in
  if (List.length acc) > 0 then
    Error.generic_error place BorrowExpressionNotAllowed
  else
    expr
