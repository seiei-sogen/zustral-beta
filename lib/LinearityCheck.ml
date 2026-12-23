(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Identifier
open IdentifierMap
open Stages.Tast
open Type
open TypeSystem
open Error

(* Data structures *)

type var_state =
  | Unconsumed
  | BorrowedRead
  | BorrowedWrite
  | Consumed
[@@deriving show]

(* The error module is below this one and has its own names for the states
   an error mentions. *)
let reported_state (state: var_state): LinearityErrors.reported_state =
  match state with
  | Unconsumed -> ReportedUnconsumed
  | BorrowedRead -> ReportedBorrowedRead
  | BorrowedWrite -> ReportedBorrowedWrite
  | Consumed -> ReportedConsumed

let is_consumed (state: var_state): bool =
  match state with
  | Consumed -> true
  | Unconsumed | BorrowedRead | BorrowedWrite -> false

let universe_linear_ish = function
  | LinearUniverse -> true
  | TypeUniverse -> true
  | FreeUniverse | RegionUniverse -> false

(* How many times the evaluation of an expression consumes a variable. *)
type appearances =
  | OnEveryPath of int
  (* The same number of times, whichever branches the evaluation takes. *)
  | OnSomePathsOnly of { at_most: int; parts_at: LinearityErrors.partly_evaluated_expression }
  (* Fewer times on one path than on another, and never more than `at_most`
     times. The paths part at the expression `parts_at`. *)

let zero_appearances: appearances = OnEveryPath 0

let consumed_once: appearances = OnEveryPath 1

let most_times (appearances: appearances): int =
  match appearances with
  | OnEveryPath times -> times
  | OnSomePathsOnly { at_most; _ } -> at_most

(* The appearances in two expressions that are evaluated one after the other. *)
let merge (a: appearances) (b: appearances): appearances =
  match (a, b) with
  | (OnEveryPath times_in_a, OnEveryPath times_in_b) ->
     OnEveryPath (times_in_a + times_in_b)
  | (OnSomePathsOnly { parts_at; _ }, (OnEveryPath _ | OnSomePathsOnly _))
  | (OnEveryPath _, OnSomePathsOnly { parts_at; _ }) ->
     OnSomePathsOnly { at_most = most_times a + most_times b; parts_at }

(* The appearances in the two branches of an `if` expression. The evaluation
   takes one of the branches. *)
let merge_if_expression_branches (then_branch: appearances) (else_branch: appearances): appearances =
  let at_most: int = max (most_times then_branch) (most_times else_branch) in
  match (then_branch, else_branch) with
  | (OnEveryPath times_in_then, OnEveryPath times_in_else) ->
     if times_in_then = times_in_else then
       then_branch
     else
       OnSomePathsOnly { at_most; parts_at = IfExpressionBranches }
  | (OnSomePathsOnly { parts_at; _ }, (OnEveryPath _ | OnSomePathsOnly _))
  | (OnEveryPath _, OnSomePathsOnly { parts_at; _ }) ->
     OnSomePathsOnly { at_most; parts_at }

(* The appearances of a variable that the right operand of `and` or of `or`
   uses. The evaluation skips that operand when the left one decides the
   result. *)
let in_right_operand_evaluated_on_some_paths (expression: LinearityErrors.partly_evaluated_expression) (right_operand: appearances): appearances =
  match right_operand with
  | OnEveryPath times ->
     OnSomePathsOnly { at_most = times; parts_at = expression }
  | OnSomePathsOnly _ ->
     right_operand

(* The appearances of each variable that an expression uses. A variable the
   expression does not use has no entry, so it costs nothing to check
   (issue #177). *)
type appearances_by_variable = appearances IdentifierMap.t

(* Combines, variable by variable, the appearances in two parts of an
   expression. A variable that one part does not use appears zero times in it. *)
let combine_by_variable (combine: appearances -> appearances -> appearances) (a: appearances_by_variable) (b: appearances_by_variable): appearances_by_variable =
  IdentifierMap.merge (fun _ (in_a: appearances option) (in_b: appearances option) ->
      Some (combine (Option.value in_a ~default:zero_appearances) (Option.value in_b ~default:zero_appearances)))
    a b

let merge_list (l: appearances_by_variable list): appearances_by_variable =
  List.fold_left (combine_by_variable merge) IdentifierMap.empty l

(* A variable in the state table, with the number of the change to the table
   that last added it or set its state. *)
type state_row = { row_type: ty; row_state: var_state; row_last_change: int }

module RowsByLastChange = Map.Make (Int)

(* The rows are found by name, so that a lookup does not grow with the number
   of variables in scope (issue #177). When several variables are wrong, the
   checks report them from the one changed last: the order the table had when
   it was a list, and each change put its variable at the head. *)
type state_tbl = {
    rows: state_row IdentifierMap.t;
    last_change: int;
    linear_rows_by_last_change: (identifier * state_row) RowsByLastChange.t;
    (* The rows of the variables whose type is not Free, so that what a branch
       or a loop body changed is found without a look at the rows it did not
       change (issue #258). *)
    borrows_in_progress: borrow_in_progress list;
    initializers_of_temporaries: initializer_of_temporary IdentifierMap.t;
  }

(* A variable that a `borrow` statement around the statement being checked
   borrows, with the state it has until that statement ends. *)
and borrow_in_progress = { borrowed_variable: identifier; state_during_borrow: var_state }

(* What the expression that gives a temporary its value did: the borrows that
   were in progress around it, and the variables it consumed. The control
   lifting moves an expression of a statement into such a temporary, so the
   borrows that the expression alone made have ended where the statement uses
   the temporary (#217). *)
and initializer_of_temporary = {
    borrows_in_progress_around_initializer: borrow_in_progress list;
    variables_consumed_by_initializer: appearances_by_variable;
  }

let empty_tbl: state_tbl = {
    rows = IdentifierMap.empty;
    last_change = 0;
    linear_rows_by_last_change = RowsByLastChange.empty;
    borrows_in_progress = [];
    initializers_of_temporaries = IdentifierMap.empty;
  }

(* The variables from the one changed last. *)
let table_rows (tbl: state_tbl): (identifier * ty * var_state) list =
  IdentifierMap.bindings tbl.rows
  |> List.sort (fun (_, a) (_, b) -> compare b.row_last_change a.row_last_change)
  |> List.map (fun (name, row) -> (name, row.row_type, row.row_state))

let show_state_tbl (tbl: state_tbl): string =
  "Entries:\n"
  ^ (String.concat "\n" (List.map (fun (n, _, v) -> (ident_string n) ^ "\t" ^ (show_var_state v)) (table_rows tbl)))

let remove_row (tbl: state_tbl) (name: identifier): state_tbl =
  match IdentifierMap.find_opt name tbl.rows with
  | Some row ->
     { tbl with
       rows = IdentifierMap.remove name tbl.rows;
       linear_rows_by_last_change = RowsByLastChange.remove row.row_last_change tbl.linear_rows_by_last_change }
  | None ->
     tbl

(* The table with the variable `name` in the given state, as its latest change. *)
let set_variable_as_latest_change (tbl: state_tbl) (name: identifier) (ty: ty) (state: var_state): state_tbl =
  let tbl: state_tbl = remove_row tbl name in
  let change: int = tbl.last_change + 1 in
  let row: state_row = { row_type = ty; row_state = state; row_last_change = change } in
  { tbl with
    rows = IdentifierMap.add name row tbl.rows;
    last_change = change;
    linear_rows_by_last_change =
      if universe_linear_ish (type_universe ty) then
        RowsByLastChange.add change (name, row) tbl.linear_rows_by_last_change
      else
        tbl.linear_rows_by_last_change }

(* The variables whose type is not Free that were added to the table, or whose
   state was set, after it was `before`: from the one changed last. *)
let linear_rows_changed_since (before: state_tbl) (after: state_tbl): (identifier * state_row) list =
  RowsByLastChange.to_rev_seq after.linear_rows_by_last_change
  |> Seq.take_while (fun (change, _) -> change > before.last_change)
  |> Seq.map snd
  |> List.of_seq

let get_entry (tbl: state_tbl) (name: identifier): (ty * var_state) option =
  Option.map (fun row -> (row.row_type, row.row_state)) (IdentifierMap.find_opt name tbl.rows)

let get_state_row_or_fail (place: place) (tbl: state_tbl) (name: identifier): state_row =
  match IdentifierMap.find_opt name tbl.rows with
  | Some row -> row
  | None ->
     (* Depends on the stage: the type checker has rejected a use of an
        undeclared variable, and this pass adds each variable to the table where
        it is declared. *)
     internal_err place ("variable `"
          ^ (ident_string name)
          ^ "` not in state table. Table contents: \n\n"
          ^ (show_state_tbl tbl))

let get_entry_or_fail (place: place) (tbl: state_tbl) (name: identifier): (ty * var_state) =
  let row: state_row = get_state_row_or_fail place tbl name in
  (row.row_type, row.row_state)

let add_entry (place: place) (tbl: state_tbl) (name: identifier) (ty: ty): state_tbl =
  match get_entry tbl name with
  | None ->
     set_variable_as_latest_change tbl name ty Unconsumed
  | Some _ ->
     (* The justification for this being an internal error is that the compiler
        should already have caught a duplicate variable. *)
     internal_err place ("An entry exists in the state table with this name: " ^ (ident_string name))

(* A write reference and a write span are in the Linear universe, so that they
   are not copied, and can be dropped without being used. *)
let need_not_be_consumed (ty: ty): bool =
  match ty with
  | WriteRef _ | SpanMut _ ->
     true
  | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
  | ReadRef _ | Span _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
     false

(* A name this pass updates or removes is in the table: the statement that
   declares it added it, and every statement removes only the names it added
   itself, which `add_entry` keeps distinct. *)
let update_tbl (place: place) (tbl: state_tbl) (name: identifier) (state: var_state): state_tbl =
  let (ty, _) = get_entry_or_fail place tbl name in
  set_variable_as_latest_change tbl name ty state

let remove_entry (place: place) (tbl: state_tbl) (name: identifier): state_tbl =
  let (ty, state) = get_entry_or_fail place tbl name in
  if not (is_consumed state || need_not_be_consumed ty) && universe_linear_ish (type_universe ty) then
    linearity_error place (ForgotToConsume name)
  else
    remove_row tbl name

let rec remove_entries (place: place) (tbl: state_tbl) (names: identifier list): state_tbl =
  match names with
  | first::rest ->
     remove_entries place (remove_entry place tbl first) rest
  | [] ->
     tbl

(* Counting appearances of variables in expressions *)

let rec count_appearances_of_variables (expr: texpr): appearances_by_variable =
  let c = count_appearances_of_variables in
  match expr with
  | TNilConstant ->
     IdentifierMap.empty
  | TBoolConstant _ ->
     IdentifierMap.empty
  | TIntConstant _ ->
     IdentifierMap.empty
  | TFloatConstant _ ->
     IdentifierMap.empty
  | TDecimalConstant _ ->
     IdentifierMap.empty
  | TStringConstant _ ->
     IdentifierMap.empty
  | TConstVar _ ->
     (* Constants variables can't be linear. *)
     IdentifierMap.empty
  | TParamVar (name, _) ->
     IdentifierMap.singleton name consumed_once
  | TLocalVar (name, _) ->
     IdentifierMap.singleton name consumed_once
  | TTemporary (name, _) ->
     IdentifierMap.singleton name consumed_once
  | TFunVar _ ->
     IdentifierMap.empty
  | TFuncall (_, _, args, _, _, _) ->
     merge_list (List.map c args)
  | TMethodCall (_, _, _, _, args, _, _, _) ->
     merge_list (List.map c args)
  | TVarMethodCall { args; _ } ->
     merge_list (List.map c args)
  | TFptrCall (function_pointer_variable, _, args, _) ->
     (* The call reads the variable (#216). *)
     merge_list (IdentifierMap.singleton function_pointer_variable consumed_once :: List.map c args)
  | TCast (e, _) | TImplicitCast (e, _) ->
     c e
  | TComparison (_, lhs, rhs) ->
     combine_by_variable merge (c lhs) (c rhs)
  | TConjunction (lhs, rhs) ->
     combine_by_variable merge (c lhs) (IdentifierMap.map (in_right_operand_evaluated_on_some_paths ConjunctionRightOperand) (c rhs))
  | TDisjunction (lhs, rhs) ->
     combine_by_variable merge (c lhs) (IdentifierMap.map (in_right_operand_evaluated_on_some_paths DisjunctionRightOperand) (c rhs))
  | TNegation e ->
     c e
  | TArithmeticNegation (_, e) ->
     c e
  | TDecimalAdditive (_, _, _, lhs, rhs) | TDecimalProduct (_, lhs, rhs) ->
     combine_by_variable merge (c lhs) (c rhs)
  | TIfExpression (e, t, f) ->
     combine_by_variable merge (c e) (combine_by_variable merge_if_expression_branches (c t) (c f))
  | TRecordConstructor (_, args) ->
     merge_list (List.map (fun (_, e) -> c e) args)
  | TUnionConstructor { args; _ } ->
     merge_list (List.map (fun (_, e) -> c e) args)
  | TEmbed (_, _, args) ->
     merge_list (List.map c args)
  | TDeref (e, _) ->
     c e
  | TSizeOf _ ->
     IdentifierMap.empty
  | TSlotAccessor (e, _, _) ->
     c e
  | TPointerSlotAccessor (e, _, _) ->
     c e
  | TArrayIndex (_, e, i, _, _, _) ->
     combine_by_variable merge (c e) (c i)
  | TSpanIndex (_, e, i, _, _, _) ->
     combine_by_variable merge (c e) (c i)

(* Utilities *)

let get_state (place: place) (tbl: state_tbl) (name: identifier): var_state =
  let (_, state) = get_entry_or_fail place tbl name in
  state

type partitions =
  | One
  | MoreThanOne

(* The argument counts the appearances of a variable that the expression
   uses: at least one. *)
let partition (n: int): partitions =
  if n > 1 then
    MoreThanOne
  else
    One

(* Table consistency *)

(* The tables after two branches that both began with the table `before`. A
   variable in a different state after each was changed by one of them. *)
let tables_are_consistent (place: place) (statement: LinearityErrors.branching) (before: state_tbl) (a: state_tbl) (b: state_tbl): unit =
  (* The variables both tables have in different states, each with its row in A
     and its row in B. *)
  let inconsistent: (identifier * state_row * state_row) list =
    List.filter_map (fun (name, _) ->
        match (IdentifierMap.find_opt name a.rows, IdentifierMap.find_opt name b.rows) with
        | (Some row_a, Some row_b) ->
           if row_a.row_state <> row_b.row_state then Some (name, row_a, row_b) else None
        | (None, _) | (_, None) ->
           None)
      (List.append (linear_rows_changed_since before a) (linear_rows_changed_since before b))
  in
  (* The error names the variable changed last in A. *)
  match List.sort (fun (_, a, _) (_, b, _) -> compare b.row_last_change a.row_last_change) inconsistent with
  | (name, { row_state = state_a; _ }, { row_state = state_b; _ }) :: _ ->
     linearity_error place (InconsistentBranches { name; statement; state_a = reported_state state_a; state_b = reported_state state_b })
  | [] ->
     ()

(* The branches of a `case` leave every variable in the same state when each
   of them agrees with the first. *)
let case_branch_tables_are_consistent (place: place) (before: state_tbl) (lst: state_tbl list): unit =
  match lst with
  | first :: rest ->
     List.iter (tables_are_consistent place CaseBranching before first) rest
  | [] ->
     ()

(* Linearity checking in expressions *)

let rec check_var_in_expr (place: place) (tbl: state_tbl) (name: identifier) (ty: ty) (appearances: appearances): state_tbl =
  match appearances with
  | OnSomePathsOnly { at_most; parts_at } ->
     if at_most > 1 || need_not_be_consumed ty then
       (* Checked as if every path consumed the variable `at_most` times. More
          than once is an error whichever path the evaluation takes. A value
          that need not be consumed loses nothing on the path that does not
          use it, and cannot be used again after a path that may have. *)
       check_var_consumed_on_every_path place tbl name ty at_most
     else if universe_linear_ish (type_universe ty) then
       linearity_error place (ConsumedOnSomePathsOnly { name; expression = parts_at })
     else
       (* A Free variable. Its read on one path is an error only under a
          write borrow (issue #179). *)
       check_var_consumed_on_every_path place tbl name ty at_most
  | OnEveryPath consumed ->
     check_var_consumed_on_every_path place tbl name ty consumed

and check_var_consumed_on_every_path (place: place) (tbl: state_tbl) (name: identifier) (ty: ty) (consumed: int): state_tbl =
  (* What is the current state of this variable? *)
  let state: var_state = get_state place tbl name in
  (* Make a tuple with the variable's state, and the partitioned appearances. *)
  let tup = (state, partition consumed) in
  match tup with
  (*       State        Consumed  *)
  (* ---------------|-------------*)
  | (     Unconsumed,          One) -> (* Not yet consumed, consumed once. *)
     consume_once place tbl name ty
  | (     Unconsumed,  MoreThanOne) -> (* Not yet consumed, consumed more than once. *)
     error_consumed_more_than_once place name ty;
     tbl
  | (   BorrowedRead,            _) -> (* Read borrowed, and consumed once or more. *)
     error_read_borrowed_and_consumed place name ty;
     tbl
  | (  BorrowedWrite,            _) -> (* Write borrowed, and used: an error in every universe. *)
     error_write_borrowed_and_used place name ty
  | (       Consumed,            _) -> (* Already consumed, and consumed again once or more. *)
     (* Only a variable of a linear type is ever Consumed (`consume_once`). *)
     linearity_error place (AlreadyConsumed name)

and consume_once (place: place) (tbl: state_tbl) (name: identifier) (ty: ty): state_tbl =
  if universe_linear_ish (type_universe ty) then
    update_tbl place tbl name Consumed
  else
    tbl

and error_consumed_more_than_once (place: place) (name: identifier) (ty: ty) =
  if universe_linear_ish (type_universe ty) then
    linearity_error place (ConsumedMoreThanOnce name)
  else
    ()

and error_read_borrowed_and_consumed (place: place) (name: identifier) (ty: ty) =
  if universe_linear_ish (type_universe ty) then
    linearity_error place (ConsumedWhileBorrowedRead name)
  else
    ()

(* A use of a Free variable copies its value. Under a write borrow, the
   reference can change the variable, so the value the copy gets would depend
   on when the use is evaluated (issue #179). *)
and error_write_borrowed_and_used (place: place) (name: identifier) (ty: ty): state_tbl =
  if universe_linear_ish (type_universe ty) then
    linearity_error place (ConsumedWhileBorrowedWrite name)
  else
    linearity_error place (ReadWhileBorrowedWrite name)

(* Checks each variable of the table that the expression uses, from the one
   changed last, so an error names the same variable as when the check went
   through the whole table. A variable that the expression does not use keeps
   its state. A variable missing from the table is an internal error, at its
   first use: the statement that declares it did not add it (issue #247). *)
let check_variables_consumed_by_expression (place: place) (tbl: state_tbl) (consumed: appearances_by_variable): state_tbl =
  let used: (state_row * identifier * appearances) list =
    IdentifierMap.bindings consumed
    |> List.map (fun (name, appearances) -> (get_state_row_or_fail place tbl name, name, appearances))
    |> List.sort (fun (a, _, _) (b, _, _) -> compare b.row_last_change a.row_last_change)
  in
  Util.iter_with_context (fun tbl (row, name, appearances) -> check_var_in_expr place tbl name row.row_type appearances) tbl used

let check_expr (place: place) (tbl: state_tbl) (expr: texpr): state_tbl =
  check_variables_consumed_by_expression place tbl (count_appearances_of_variables expr)

(* The initializers of the temporaries that the expression names. *)
let initializers_of_temporaries_named_in (tbl: state_tbl) (expr: texpr): initializer_of_temporary list =
  IdentifierMap.bindings (count_appearances_of_variables expr)
  |> List.filter_map (fun (name, _) -> IdentifierMap.find_opt name tbl.initializers_of_temporaries)

(* The control lifting moves expressions of one statement into temporaries: the
   two bounds of a `for`, and the right side of an assignment, which comes
   apart from the indexes of the left side. Such expressions are operands of
   one statement (#192). In one expression, a borrow that one operand makes
   lasts while the operands after it are evaluated, so those cannot consume the
   borrowed variable. Here the borrow has ended with the temporary's own
   statement, so this checks the later expression against it again (#217). *)
let check_later_expression_consumes_no_variable_borrowed_for_earlier_one (place: place) (tbl: state_tbl) (initializers_of_earlier_expressions: initializer_of_temporary list) (consumed_by_later: appearances_by_variable): unit =
  List.iter (fun (initializer_of_earlier_expression: initializer_of_temporary) ->
      List.iter (fun { borrowed_variable; state_during_borrow } ->
          let (ty, state_now) = get_entry_or_fail place tbl borrowed_variable in
          (* A borrow that is still in progress is around the whole statement,
             and the later expression was checked under it. *)
          if state_now <> state_during_borrow then
            Option.iter (fun (appearances: appearances) ->
                ignore (check_var_in_expr place (update_tbl place tbl borrowed_variable state_during_borrow) borrowed_variable ty appearances))
              (IdentifierMap.find_opt borrowed_variable consumed_by_later))
        initializer_of_earlier_expression.borrows_in_progress_around_initializer)
    initializers_of_earlier_expressions

(* Linearity checking *)

let rec check_stmt (place: place) (tbl: state_tbl) (stmt: tstmt): state_tbl =
  match stmt with
  | TSkip _ ->
     tbl
  | TLet _ | TDestructure _ | TBlock _ ->
     check_rest_of_block place tbl stmt Fun.id
  | TLetTmp (name, ty, expr) ->
     (* Add an entry to the table. *)
     let tbl: state_tbl = add_entry place tbl name ty in
     let consumed: appearances_by_variable = count_appearances_of_variables expr in
     let initializer_of_temporary: initializer_of_temporary =
       { borrows_in_progress_around_initializer = tbl.borrows_in_progress; variables_consumed_by_initializer = consumed }
     in
     let tbl: state_tbl = { tbl with initializers_of_temporaries = IdentifierMap.add name initializer_of_temporary tbl.initializers_of_temporaries } in
     check_variables_consumed_by_expression place tbl consumed
  | TAssignTmp (name, expr) ->
    let tbl: state_tbl = check_expr place tbl expr in
    begin
      match get_entry tbl name with
      | Some (ty, state) ->
         begin
           match state with
           | Unconsumed | BorrowedRead | BorrowedWrite ->
              if universe_linear_ish (type_universe ty) then
                linearity_error place (AssignToUnconsumed name)
              else
                tbl
           | Consumed ->
              update_tbl place tbl name Unconsumed
         end
      | None ->
         tbl
    end
  | TAssign (span, lvalue, rvalue) ->
     let place: place = place_inside place span in
     check_later_expression_consumes_no_variable_borrowed_for_earlier_one place tbl
       (initializers_of_temporaries_named_in tbl rvalue) (count_appearances_of_variables lvalue);
     let tbl: state_tbl = check_expr place tbl lvalue in
     let tbl: state_tbl = check_expr place tbl rvalue in
     tbl
  | TAssignVar (span, name, rvalue) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_expr place tbl rvalue in
     let name = local_name name in
     let (ty, state) = get_entry_or_fail place tbl name in
     begin
       match state with
       | Unconsumed ->
          if universe_linear_ish (type_universe ty) then
            linearity_error place (AssignToUnconsumed name)
          else
            tbl
       | BorrowedRead | BorrowedWrite ->
          (* Whatever the universe of the type: a reference into the old
             value would point into the new one. *)
          linearity_error place (AssignToBorrowed { name; state = reported_state state })
       | Consumed ->
          update_tbl place tbl name Unconsumed
     end
  | TInitialAssign (_, rvalue) ->
     let tbl: state_tbl = check_expr place tbl rvalue in
     tbl
  | TIf (span, cond, tb, fb) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_expr place tbl cond in
     let true_tbl: state_tbl = check_stmt place tbl tb in
     let false_tbl: state_tbl = check_stmt place tbl fb in
     let _ = tables_are_consistent place IfBranching tbl true_tbl false_tbl in
     true_tbl
  | TCase (span, expr, _, _, whens, _) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_expr place tbl expr in
     let tbls: state_tbl list = check_whens place tbl whens in
     let _ = case_branch_tables_are_consistent place tbl tbls in
     (match tbls with
      | first::rest ->
         let _ = rest in
         first
      | [] ->
         tbl)
  | TWhile (span, cond, body) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_expr place tbl cond in
     check_loop_body place tbl body
  | TFor (span, name, start, final, body) ->
     let place: place = place_inside place span in
     check_later_expression_consumes_no_variable_borrowed_for_earlier_one place tbl
       (initializers_of_temporaries_named_in tbl start)
       (merge_list (List.map (fun (final_bound: initializer_of_temporary) -> final_bound.variables_consumed_by_initializer) (initializers_of_temporaries_named_in tbl final)));
     let tbl: state_tbl = check_expr place tbl start in
     let tbl: state_tbl = check_expr place tbl final in
     (* A `TFor` carries no type for its variable. The type checker gives it
        the type Index (TypingPass.augment_for). *)
     let tbl: state_tbl = add_entry place tbl name index_type in
     let tbl: state_tbl = check_loop_body place tbl body in
     remove_entry place tbl name
  | TBorrow { original; mode; body; rename; ref_type; span; _ } ->
     let place: place = place_inside place span in
     let state_before_borrow: var_state = get_state place tbl original in
     let state_during_borrow: var_state =
       match (mode, state_before_borrow) with
       | (Read, (Unconsumed | BorrowedRead)) ->
          BorrowedRead
       | ((Write | Reborrow), Unconsumed) ->
          BorrowedWrite
       | (Read, (BorrowedWrite | Consumed)) | ((Write | Reborrow), (BorrowedRead | BorrowedWrite | Consumed)) ->
          linearity_error place (CannotBorrow { mode; name = original; state = reported_state state_before_borrow })
     in
     let tbl: state_tbl = update_tbl place tbl original state_during_borrow in
     let borrows_in_progress_outside: borrow_in_progress list = tbl.borrows_in_progress in
     let tbl: state_tbl = { tbl with borrows_in_progress = { borrowed_variable = original; state_during_borrow } :: borrows_in_progress_outside } in
     (* Add the rename. *)
     let tbl: state_tbl = add_entry place tbl rename ref_type in
     (* Traverse the body. *)
     let tbl: state_tbl = check_stmt place tbl body in
     let tbl: state_tbl = { tbl with borrows_in_progress = borrows_in_progress_outside } in
     (* The borrow ends. A read borrow that began inside another read borrow
        leaves the variable borrowed: the outer borrow goes on. *)
     let tbl: state_tbl = update_tbl place tbl original state_before_borrow in
     (* Remove the rename from the table. *)
     let tbl: state_tbl = remove_entry place tbl rename in
     tbl
  | TDiscarding (span, expr) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_expr place tbl expr in
     tbl
  | TReturn (span, expr) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_expr place tbl expr in
     (* Ensure that all variables are Consumed. *)
     List.iter (fun (name, row) ->
         if is_consumed row.row_state || need_not_be_consumed row.row_type then
           ()
         else
           linearity_error place (NotConsumedAtReturn name))
       (linear_rows_changed_since empty_tbl tbl);
     tbl

(* `finish` leaves the scopes of the variables declared before this statement:
   see the rest of a block in Stages. *)
and check_rest_of_block (place: place) (tbl: state_tbl) (stmt: tstmt) (finish: state_tbl -> state_tbl): state_tbl =
  match stmt with
  | TLet (span, _, name, ty, body) ->
     let place: place = place_inside place span in
     (* Add an entry to the table. *)
     let tbl: state_tbl = add_entry place tbl name ty in
     check_rest_of_block place tbl body (fun tbl ->
         (* Once we leave the scope, remove the variable we added. *)
         finish (remove_entry place tbl name))
  | TDestructure (span, _, bindings, expr, body) ->
     let place: place = place_inside place span in
     (* First, check the expression. *)
     let tbl: state_tbl = check_expr place tbl expr in
     (* Iterate over the bidings, for each, add an entry to the table. Also,
        keep track of the names of the variables. *)
     let linear_names: identifier list =
       List.filter_map (fun (TypedBinding { rename; _ }) ->
           Some rename)
         bindings
     in
     let tbl: state_tbl =
       Util.iter_with_context
         (fun tbl (TypedBinding { rename; ty; _ }) ->
           add_entry place tbl rename ty)
         tbl
         bindings
     in
     check_rest_of_block place tbl body (fun tbl ->
         (* Once we leave the scope, remove the linear variables we added. *)
         finish (remove_entries place tbl linear_names))
  | TBlock (span, a, b) ->
     let place: place = place_inside place span in
     let tbl: state_tbl = check_stmt place tbl a in
     check_rest_of_block place tbl b finish
  | TSkip _ | TAssign _ | TAssignVar _ | TInitialAssign _ | TIf _ | TCase _ | TWhile _ | TFor _
  | TBorrow _ | TDiscarding _ | TReturn _ | TLetTmp _ | TAssignTmp _ ->
     finish (check_stmt place tbl stmt)

(* The body of a loop runs zero times or many times, so it leaves every
   variable in the state it found it in. *)
and check_loop_body (place: place) (tbl: state_tbl) (body: tstmt): state_tbl =
  let after: state_tbl = check_stmt place tbl body in
  (* The linear variables whose state the body changed, in one direction. A
     temporary that the body declared is only in the table after it. *)
  let changed_by_body (consumed_before: bool) (consumed_after: bool): identifier list =
    List.filter_map (fun (name, row_after) ->
        match get_entry tbl name with
        | Some (_, state_before) ->
           if is_consumed state_before = consumed_before && is_consumed row_after.row_state = consumed_after then
             Some name
           else
             None
        | None ->
           None)
      (linear_rows_changed_since tbl after)
  in
  match (changed_by_body false true, changed_by_body true false) with
  | (_ :: _ as consumed_in_loop, _) ->
     linearity_error place (ConsumedInLoop consumed_in_loop)
  | ([], (_ :: _ as assigned_in_loop)) ->
     linearity_error place (AssignedInLoop assigned_in_loop)
  | ([], []) ->
     after

and check_whens (place: place) (tbl: state_tbl) (whens: typed_when list): state_tbl list =
  List.map (check_when place tbl) whens

and check_when (place: place) (tbl: state_tbl) (whn: typed_when): state_tbl =
  let TypedWhen (_, bindings, body) = whn in
  (* Add bindings to the table. *)
  let names: identifier list =
    List.map (fun (TypedBinding { rename; _ }) -> rename) bindings
  in
  let tbl: state_tbl =
    Util.iter_with_context
      (fun tbl (TypedBinding { rename; ty; _ }) ->
        add_entry place tbl rename ty)
      tbl
      bindings
  in
  (* Check the body. *)
  let tbl: state_tbl = check_stmt place tbl body in
  (* Once we leave the scope, remove the linear variables we added. *)
  let tbl: state_tbl = remove_entries place tbl names in
  tbl

let init_tbl (place: place) (tbl: state_tbl) (params: value_parameter list): state_tbl =
  let f (tbl: state_tbl) (ValueParameter (name, ty)): state_tbl =
    add_entry place tbl name ty
  in
  Util.iter_with_context f tbl params

let linearity_check (params: value_parameter list) (body: tstmt): unit =
  (* Initialize the state table to the empty table. *)
  let tbl: state_tbl = empty_tbl in
  (* Populate the table with the linear parameters. *)
  let tbl: state_tbl = init_tbl NoSpan tbl params in
  (* Traverse the code in execution order. *)
  let _ = check_stmt NoSpan tbl body in
  ()

(* Linearity checking of whole modules *)

type checked_module = CheckedModule of typed_module

let rec check_module_linearity (m: typed_module): checked_module Outcome.t =
  let (TypedModule (_, decls)) = m in
  Outcome.map (fun (_: unit list) -> CheckedModule m)
    (Outcome.traverse (fun decl -> Outcome.catch (fun () -> check_decl_linearity decl)) decls)

and check_decl_linearity (decl: typed_decl): unit =
  match decl with
  | TFunction (_, _, _, _, params, _, b, _) ->
     (linearity_check params b)
  | TInstance (_, _, _, _, _, methods, _) ->
     let _ = List.map check_method_linearity methods in
     ()
  | TConstant _ | TRecord _ | TUnion _ | TForeignFunction _ | TTypeClass _ ->
     ()

and check_method_linearity (TypedMethodDef (_, _, params, _, b)) =
  linearity_check params b

let as_typed_module (CheckedModule m): typed_module =
  m
