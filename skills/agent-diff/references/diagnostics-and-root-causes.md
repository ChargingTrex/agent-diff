# Diagnostics, Finding Codes & Root-Cause Attribution

## Priority Tiers (`AGENT NEXT ACTIONS`)

`agent-diff` deduplicates findings by `(target_file, target_line, code)`, caps
`next_actions` at the top **12**, and sorts them in fixing order:

| Priority | Meaning | Action Strategy |
| --- | --- | --- |
| `P1` | Blocking syntax / conflict (`MERGE_CONFLICT`, `UNCLOSED_*`, `MISMATCHED_DELIMITER`, `UNMATCHED_DELIMITER`, `JSON_SYNTAX`) | Fix first — resolves cascading downstream parse errors in one pass |
| `P2` | Structural / cross-file / concurrency (`BROKEN_SYMBOL_REF`, `SIGNATURE_ARITY_MISMATCH`, `WORKTREE_CONFLICT`, `DUPLICATE_SYMBOL`) | Fix all callers/overlaps together before compiling |
| `P3` | Blood `v0.0.26` syntax & ownership traps (`BLOOD_BLOCK_COMMENT`, `BLOOD_LET_MUT`, `BLOOD_AS_CAST`, `BLOOD_DERIVE_CLONE`, `BLOOD_RUST_PATH_SEP`, `BLOOD_MISSING_MUT_ARG`) | Mechanical one-line fixes |
| `P4` | Logic bugs & other errors (`SELF_ASSIGNMENT`, `REDUNDANT_COMPARISON`, `FLOAT_NAN_EQ`, compiler errors) | Inspect intent before changing behavior |
| `P5` | Warnings (`UNREACHABLE_CODE`, `DEBUG_LEFTOVER`, `BLOOD_BARE_VARIANT`, `BLOOD_SILENT_CLONE`, `WORKTREE_DIFF_ERROR`) | Clean up before finalizing (fails under `--strict`) |

## Complete Finding Code Catalog

### Syntax & Structure

| Code | Severity | Meaning & Root Cause |
| --- | --- | --- |
| `MERGE_CONFLICT` | Error | Unresolved `<<<<<<<`, `=======`, or `>>>>>>>`; root cause points to `<<<<<<<` start line |
| `UNCLOSED_DELIMITER` | Error | Unclosed `(`, `[`, or `{` left at EOF; root cause points to opening line/col |
| `MISMATCHED_DELIMITER` | Error | Closing delimiter does not match stack top; root cause points to opening line |
| `UNMATCHED_DELIMITER` | Error | Unexpected closing delimiter with empty stack |
| `UNCLOSED_STRING` | Error | Unclosed `"..."`, raw `r#"..."#`, triple-quoted Python string, or JS template literal |
| `UNCLOSED_COMMENT` | Error | Unclosed `/* ... */` block comment in C-style/Rust/JS/Go files |
| `JSON_SYNTAX` | Error | Invalid JSON or trailing bytes after root value (`std.json.Cursor`, exact 1-based line/col) |

### Blood `v0.0.26` Traps

| Code | Severity | Fix |
| --- | --- | --- |
| `BLOOD_BLOCK_COMMENT` | Error | Replace `/* ... */` with `//` line comments |
| `BLOOD_LET_MUT` | Error | Remove `mut` from `let` binding (Blood locals are mutable by default) |
| `BLOOD_AS_CAST` | Error | Replace `x as T` with explicit `.to_T()` (e.g. `.to_u64()`, `.to_u8()`, `.to_i64()`) |
| `BLOOD_DERIVE_CLONE` | Error | Remove `Clone` from `@derive(...)` |
| `BLOOD_RUST_PATH_SEP` | Error | Replace `::` with `.` |
| `BLOOD_MISSING_MUT_ARG` | Error | Prefix argument with `mut` at Blood call site (exact arity match only) |
| `BLOOD_BARE_VARIANT` | Warning | Use leading-dot syntax: `.Some(...)`, `.Ok(...)`, `.Err(...)` |
| `BLOOD_SILENT_CLONE` | Warning | Added `.append_cloned(` — prefer `Vec.append_move(mut v, move more)` or `Vec.append_copy` |

### Logic, Type & Cross-File Checks

| Code | Severity | Scope & Meaning |
| --- | --- | --- |
| `DUPLICATE_SYMBOL` | Error | Duplicate declaration name within same file; root cause points to first declaration |
| `SELF_ASSIGNMENT` | Error | `x = x` no-op assignment (skips `let`/`const`/`var` shadowing and `x = x + 1`) |
| `REDUNDANT_COMPARISON` | Error | `x == x`, `x != x`, `x < x`, `x > x` self-comparison |
| `FLOAT_NAN_EQ` | Error | `== NaN` or `!= NaN` (always false/true under IEEE 754); use `.is_nan()` |
| `UNREACHABLE_CODE` | Warning | Statement at same indent after unconditional `return`, `break`, `continue`, or `fail` |
| `DEBUG_LEFTOVER` | Warning | Added `dbg!(`, `console.log(`, `pdb.set_trace`, or `breakpoint()` in diff hunk |
| `BROKEN_SYMBOL_REF` | Error | Reference to removed or renamed symbol; root cause points to defining file/line, and for renames suggests `Replace '<old>' with '<new>'` |
| `SIGNATURE_ARITY_MISMATCH` | Error | Caller passes wrong argument count after a `signature_changed` diff; root cause points to new signature line |

### Worktree & Compiler Diagnostics

| Code | Severity | Meaning |
| --- | --- | --- |
| `WORKTREE_CONFLICT` | Error | `HOT_OVERLAP` — 2+ Git worktrees edited overlapping line ranges in the same file |
| `WORKTREE_DIFF_ERROR` | Warning | Failed to diff one worktree (e.g. unreadable metadata or missing directory) |
| `BLOOD_CHECK` *(or Blood code)* | Error/Warn | Parsed from `blood --json check` (`untyped_literal`, `unbound_name`, `moved_read_param`, `service_wiring`, `syntax_error`, `dot_call`, `loop_arity_mismatch` get built-in fix hints) |
| `COMPILER_DIAG` | Error/Warn | Parsed from `path:line:col: error\|warning:` (Rust/GCC/Go) or TypeScript `path(line,col): error` |
| `PYTHON_ERROR` | Error | Parsed from Python traceback `File "path", line N` + exception line |

## `CauseKind` Values & Correlation Precedence

Every finding carries `root_cause.kind`:

| Value | Meaning |
| --- | --- |
| `introduced_in_diff` | Inside (or within ±2 lines of) a changed hunk in this diff |
| `caused_by_removed_symbol` | Triggered by a deleted, renamed, or signature-changed symbol (`source_file`, `source_line`, `source_symbol`) |
| `caused_by_unclosed_delimiter` | Opened at `source_file:source_line` or cascaded from an earlier unclosed delimiter/string |
| `caused_by_merge_conflict` | Belongs to merge conflict starting at `source_file:source_line` |
| `cross_worktree_conflict` | Parallel edit overlap across Git worktrees |
| `compiler_diagnostic` | Uncorrelated raw compiler output (before attribution) |
| `pre_existing` | Outside changed hunks and not linked to diff errors (eligible for `--blame`) |

When attributing `compiler_diagnostic` findings, `agent-diff` checks in order:

1. Word-boundary match against any removed/renamed/signature-changed symbol → `caused_by_removed_symbol`
2. Earlier `UNCLOSED_DELIMITER` / `UNCLOSED_STRING` / `UNCLOSED_COMMENT` in the same file → `caused_by_unclosed_delimiter`
3. Line inside (or within ±2 lines of) a changed hunk → `introduced_in_diff`
4. Otherwise → `pre_existing` (with optional `git_commit`, `git_author`, `git_summary` when `--blame` is passed)

## Avoiding Repeated Mistakes

- Compare `root_cause_count` vs `cascading_count` in `agent_feedback`: if
  `cascading_count > 0`, fix the earliest `P1` item and re-run `agent-diff` before
  editing anything else.
- Check `patterns` sorted by descending `count` (e.g.
  `SIGNATURE_ARITY_MISMATCH (x7)`): one batch refactor fixes the whole class of
  errors instead of chasing them one compile cycle at a time.
