---
name: agent-diff
description: >-
  Fast pure-Blood structural and line-level diff checker, error spotter,
  root-cause tracer, and structured feedback tool for code snippets, files,
  repositories, and Git worktrees. Use when checking proposed edits before
  writing, diffing codebases or branches, catching Blood v0.0.26/syntax/type/
  logic/arity errors, tracing errors back to their source file and line, or
  detecting overlapping edits across parallel Git worktrees.
---

# agent-diff

> Diff fast, spot errors before compiling, fix root causes in priority order,
> and stop repeating the same mistakes.

`agent-diff` (`0.2.1`, pure Blood `0.0.26`, zero FFI, `1003.4 KiB`) computes
structural + Myers O(ND) line diffs across code snippets, files, directories,
Git repos, and parallel Git worktrees — attributing errors back to their source
and returning priority-ordered `AGENT NEXT ACTIONS` and `MISTAKE PATTERNS`.

## Mode Router

| Goal | Command |
| --- | --- |
| Pre-flight an inline or piped snippet (~3 ms) | `agent-diff snippet --old TEXT --new TEXT --lang EXT` |
| Compare a file on disk against a proposed snippet | `agent-diff snippet --old-file PATH --new TEXT --lang EXT` |
| Compare two files and scan for errors | `agent-diff file <A> <B>` |
| Diff two directories/codebases + cross-file ref/arity checks | `agent-diff dir <A> <B>` |
| Check uncommitted Git changes vs `HEAD` (incl. untracked) | `agent-diff git [PATH] --errors-only` |
| Check staged changes before commit | `agent-diff git [PATH] --staged --errors-only` |
| Diff + static/logic checks + live compiler diagnostics | `agent-diff check [PATH] --json --errors-only` |
| Audit all parallel Git worktrees for bugs & `HOT_OVERLAP` | `agent-diff wt [PATH] --errors-only` |
| Diff two Git worktrees by path or branch name | `agent-diff wt <wtA> <wtB>` |

## Fast Agent Iteration Loop

1. **Pre-flight snippets** before applying risky edits:
   ```sh
   ./scripts/run_agent_diff.sh snippet --lang blood --old-file lib.blood --new "$PROPOSED"
   ```
   Or pipe old and new code over stdin split by a `<<<BDIFF_NEW>>>` line with
   `--stdin --json`.
2. **Post-edit fast gate** (compact context, no hunk noise):
   ```sh
   ./scripts/run_agent_diff.sh git . --errors-only
   ```
   Pass `--json` when parsing results programmatically.
3. **Fix root causes top-down (`P1` → `P5`)**:
   - Follow `AGENT NEXT ACTIONS` in priority order — fixing a `P1` unclosed
     delimiter or merge conflict clears cascading downstream errors in one pass.
   - Read `MISTAKE PATTERNS` to avoid re-introducing the same error code
     (especially Blood `v0.0.26` rules and missing `mut` arguments).
   - Follow `src:` (the `root_cause` object) rather than blindly patching the
     caller/symptom line.
4. **Final verification & worktree safety**:
   ```sh
   ./scripts/run_agent_diff.sh check . --json --errors-only
   ./scripts/run_agent_diff.sh wt . --errors-only   # when using parallel worktrees
   ```
   Exit `0` = clean, `1` = errors detected (or warnings with `--strict`, or
   diffs with `--exit-code`), `2` = CLI/I/O/Git failure.

## Running `agent-diff`

Use [scripts/run_agent_diff.sh](scripts/run_agent_diff.sh) from the workspace root (or
invoke `agent-diff/out/agent-diff` directly on Linux x86-64). On Intel macOS it
automatically runs `agent-diff/out/agent-diff` inside the `blood-toolchain` Docker
container with identical bind-mounted paths and stdin forwarding.

## References

Read only the reference you need:

- [references/cli-and-modes.md](references/cli-and-modes.md) — full subcommand
  table, all flags, exit codes, recipes, default ignores, and build/rebuild
  commands.
- [references/diagnostics-and-root-causes.md](references/diagnostics-and-root-causes.md)
  — catalog of every finding code, all 7 `CauseKind` values, correlation
  precedence, and `P1`–`P5` fixing rules.
- [references/json-schema-and-integration.md](references/json-schema-and-integration.md)
  — exact `--json` schema (`structural_changes`, `agent_feedback`,
  `worktree_conflicts`), multi-agent worktree coordination, and embedding
  `agent-diff` packages in Blood workspaces.

## Non-Negotiable Rules

1. **Fix `P1` root causes before symptoms** — never patch downstream syntax
   errors while an `UNCLOSED_DELIMITER`, `UNCLOSED_STRING`, or `MERGE_CONFLICT`
   exists above them.
2. **Pass `--errors-only` in tight loops** to keep agent context small; drop it
   only when inspecting hunks or structural diffs.
3. **Never ignore `HOT_OVERLAP` (`WORKTREE_CONFLICT`)** — coordinate or rebase
   worktrees editing overlapping lines before merging.
4. **Honour rename & arity suggestions** — when `BROKEN_SYMBOL_REF` reports
   `renamed to '<new>'` or `SIGNATURE_ARITY_MISMATCH` reports the changed
   signature, update all listed callers in one batch.
5. **Respect Blood `v0.0.26` rules** flagged by `agent-diff`: no `/* */`, no
   `let mut`, no `as` numeric casts, no `Clone` in `@derive(...)`, `.` instead
   of `::`, leading-dot `.Some`/`.Ok`/`.Err`, and `mut` at call sites.
