# agent-diff

Fast pure-Blood (`v0.0.26`) structural + line-level diff checker, error spotter, root-cause tracer, and structured feedback tool for **code snippets**, **files**, **repositories**, and **Git worktrees** — built to accelerate AI coding agent iteration loops.

## What It Does

- **Fast structural + line-level diffs (`pkg/diffcore`)**
  - Myers O(ND) line diff with FNV-1a 64-bit hashing, zero-copy `LineSpan` indexing, CRLF normalization, binary detection, prefix/suffix trimming, bounded fallback for massive rewrites, and enclosing-declaration hunk hints.
  - Structural diff engine extracting functions, structs, enums, classes, impls, consts, and types across Blood, Rust, Python, JS/TS, Go, and C-style languages — classifying `added`, `removed`, `renamed` (via whitespace-normalized body-hash matching), `signature_changed` (with parameter count tracking and Blood `mut` parameter positions), and `body_modified`.
- **Syntax, type, logic & trap detection (`pkg/analyzer`)**
  - **Syntax & structure:** unresolved Git merge conflicts (`<<<<<<<`, `=======`, `>>>>>>>`), string-/comment-aware unbalanced delimiters and quotes (pointing root cause to the exact opening line), and strict JSON validation via `std.json.Cursor`.
  - **Blood `v0.0.26` syntax/type traps:** `/* */` block comments, `let mut`, `as` numeric casts, `@derive(... Clone ...)`, `::` path separators, bare `Some(`/`Ok(`/`Err(` variants, missing `mut` at Blood call sites (`BLOOD_MISSING_MUT_ARG`), and newly added `.append_cloned(` silent clones.
  - **Logic & cross-file checks:** duplicate declarations (`DUPLICATE_SYMBOL`), self-assignment (`SELF_ASSIGNMENT`), redundant self-comparisons (`REDUNDANT_COMPARISON`), IEEE 754 `== NaN`/`!= NaN` (`FLOAT_NAN_EQ`), unreachable code after `return`/`break`/`continue`/`fail` (`UNREACHABLE_CODE`), debug leftovers on added lines (`DEBUG_LEFTOVER`), dangling references to removed/renamed symbols (`BROKEN_SYMBOL_REF` — suggesting the exact new name for renames!), and caller argument-count mismatches (`SIGNATURE_ARITY_MISMATCH`).
  - **Compiler diagnostics:** parses `blood --json check`, Rust/GCC/Go `path:line:col: error|warning:`, TypeScript `path(line,col): error`, and Python tracebacks.
- **Root-cause attribution & structured agent feedback**
  - Correlates findings to diff hunks, removed/renamed symbols, signature changes, earlier unclosed delimiters, or pre-existing code (optionally enriched with `git blame`).
  - Emits `agent_feedback`: root-cause vs cascading counts, aggregated `patterns` (error code, count, concise rule summary), and priority-ordered, deduplicated `next_actions` (top 12).
- **Codebases & Git worktrees (`pkg/codebase`)**
  - Fast directory walker with inode + size + single-pass byte-equality fast paths and **lazy** untouched-file loading (only scans untouched files when removed/renamed symbols, signature arity changes, or Blood `mut` parameters require cross-file checks).
  - Full Git support (`HEAD` vs working tree + untracked, `--staged`, `--base..--head`, `--blame`) and multi-worktree inspection (`agent-diff wt`) distinguishing `HOT_OVERLAP` (same lines edited in parallel) from `SAME_FILE_MODIFIED`.

## Package Layout

| Package | Capabilities | Purpose |
| --- | --- | --- |
| `pkg/diffcore` | `[]` (pure) | FNV-1a hashing, zero-copy `LineSpan`, Myers O(ND) diff (`hash.blood`, `myers.blood`), structural diff & param/mut parser (`structural.blood`) |
| `pkg/analyzer` | `[]` (pure) | Syntax/Blood trap scanner (`scanner.blood`), logic/arity/`mut`-arg checks (`logic.blood`), rename-aware symbol tracker (`symbols.blood`), compiler parsers (`diagnostics.blood`), root-cause correlator (`root_cause.blood`), agent feedback (`feedback.blood`) |
| `pkg/codebase` | `[.Fs, .Process]` | Tree walker & inode/byte fast-path diff + lazy loader (`tree.blood`), Git diff/status/blame/worktrees + conflict detector (`git.blood`), compiler runner (`runner.blood`) |
| `pkg/report` | `[]` (pure) | `agent`, `json` (RFC 8259 via `std.json.Writer`), and `unified` renderers (`format.blood`) |
| `apps/agent-diff` | host CLI | `snippet`/`snip`, `file`, `dir`, `git`, `worktree`/`wt`, `check`, and auto-detect `<A> <B>` (`main.blood`) |

(`pkg/codebase` declares `test_caps: [.Fs, .Process, .Env]` for `TempDir` integration tests.)

## CLI Usage

```sh
agent-diff [OPTIONS] snippet               # diff/check inline or stdin code snippets
agent-diff [OPTIONS] file <A> <B>          # diff two files and scan B for errors
agent-diff [OPTIONS] dir <A> <B>           # diff two directories/codebases + cross-file ref/arity check
agent-diff [OPTIONS] git [PATH]            # diff Git working tree vs HEAD (or --staged / --base..--head)
agent-diff [OPTIONS] worktree [PATH]       # inspect all Git worktrees + detect overlapping conflicts
agent-diff [OPTIONS] worktree <wtA> <wtB>  # diff two Git worktrees (path or branch name)
agent-diff [OPTIONS] check [PATH]          # git diff + static/logic analysis + compiler diagnostics (--compiler auto)
agent-diff [OPTIONS] <A> <B>               # auto-detect file or directory pair
agent-diff [OPTIONS]                       # defaults to `agent-diff git .`
```

(`snip` is an alias for `snippet`; `wt` is an alias for `worktree`.)

### Snippet Options

| Flag | Description |
| --- | --- |
| `--old TEXT` | Inline old code snippet |
| `--new TEXT` | Inline new code snippet |
| `--old-file PATH` | Read old code from a file on disk to compare against `--new` |
| `--stdin` | Read snippet from stdin (split old vs new with a `<<<BDIFF_NEW>>>` line) |
| `--lang EXT` | Language extension hint (default: `blood`; e.g. `rs`, `py`, `ts`, `go`, `c`, `json`) |

### General Options

| Flag | Description |
| --- | --- |
| `-f`, `--format FMT` | Output format: `agent` (default), `json`, `unified` |
| `--json` | Shorthand for `--format json` |
| `-e`, `--errors-only` | Show only summary, errors, root causes, next actions, patterns, and conflicts |
| `--stat` | Show changed file counts and structural changes without hunk lines |
| `-U`, `--context N` | Context lines around edits (default: `3`) |
| `--check` / `--no-check` | Enable (default) or skip static/logic/type analysis |
| `--compiler MODE` | Compiler check: `auto`, `blood`, `cargo`, `tsc`, `go`, `none` (default: `none`; `auto` in `check`) |
| `--exec CMD` | Run custom check command directly as argv (no shell, 60 s timeout) |
| `--base REF` / `--head REF` | Git refs for base/head comparison |
| `--staged`, `--cached` | Diff staged index against `HEAD` |
| `--blame` | Attach `git blame` commit/author/summary to pre-existing errors |
| `--ignore NAME` | Ignore an extra directory/file name (repeatable) |
| `--no-ignore` | Disable default ignores (`.git`, `.blood`, `target`, `node_modules`, `dist`, `build`, `__pycache__`, `.venv`, `venv`, `.cache`, `.next`, `.turbo`, `out`) |
| `--max-files N` / `--max-hunks N` | Output truncation limits (defaults: `200` / `50`) |
| `--strict` | Exit `1` on warnings as well as errors |
| `--exit-code` | Exit `1` when differences exist |
| `-V`, `--version` | Print version (`agent-diff 0.2.1 (pure Blood 0.0.26)`) |
| `-h`, `--help` | Show help |

### Exit Codes

- `0` — clean (no errors; no diffs if `--exit-code`)
- `1` — errors detected (or warnings with `--strict`, or diffs with `--exit-code`)
- `2` — CLI, I/O, or Git failure

## Agent Workflow Examples

```sh
# 1. Check an inline snippet before writing it to disk (3 ms)
agent-diff snippet --lang blood \
  --old 'pub fn compute(a: u64) -> u64 { a + 1 }' \
  --new 'pub fn compute_v2(a: u64) -> u64 { a + 1 }'

# 2. Pipe old/new snippets via stdin as JSON
printf "pub fn a(x: u64) -> u64 {\n    x\n}\n<<<BDIFF_NEW>>>\npub fn a(x: u64, y: u64) -> u64 {\n    x + y\n}\n" \
  | agent-diff snippet --stdin --json --lang blood

# 3. Fast pre-commit check with root causes, next actions & mistake patterns
agent-diff git . --errors-only

# 4. Full check + live Blood compiler diagnostics in JSON
agent-diff check . --json --errors-only

# 5. Audit parallel agent worktrees for conflicts, renames & arity mismatches
agent-diff wt . --errors-only
```

## JSON Schema (`--json`)

```json
{
  "ok": false,
  "mode": "snippet",
  "target_a": "old:snippet.blood",
  "target_b": "new:snippet.blood",
  "elapsed_ms": 3,
  "summary": {
    "scanned_files": 1,
    "unchanged_files": 0,
    "changed_files": 1,
    "structural_changes": 2,
    "added_lines": 10,
    "deleted_lines": 1,
    "errors": 4,
    "warnings": 1,
    "worktrees": 0,
    "conflicts": 0
  },
  "findings": [
    {
      "code": "SIGNATURE_ARITY_MISMATCH",
      "severity": "error",
      "file": "pkg/gzip/gzip_tests.blood",
      "line": 12,
      "col": 17,
      "message": "Call to `decompress` passes 1 argument(s), expected 2 (changed from 1 at pkg/gzip/gzip.blood:162)",
      "snippet": "...",
      "suggested_fix": "Update call site to match new signature: ...",
      "root_cause": {
        "kind": "caused_by_removed_symbol",
        "source_file": "pkg/gzip/gzip.blood",
        "source_line": 162,
        "source_symbol": "decompress",
        "explanation": "..."
      }
    }
  ],
  "agent_feedback": {
    "root_cause_count": 4,
    "cascading_count": 0,
    "patterns": [
      { "code": "SIGNATURE_ARITY_MISMATCH", "count": 7, "rule_summary": "Update every caller after adding or removing function parameters." }
    ],
    "next_actions": [
      { "priority": 2, "file": "pkg/gzip/gzip_tests.blood", "line": 12, "action": "Update call site...", "reason": "..." }
    ]
  },
  "worktrees": [],
  "worktree_conflicts": [],
  "files": [
    {
      "old_path": "snippet.blood",
      "new_path": "snippet.blood",
      "status": "M",
      "is_binary": false,
      "added": 10,
      "deleted": 1,
      "structural_changes": [
        {
          "kind": "signature_changed",
          "symbol_kind": "fn",
          "old_name": "a",
          "new_name": "a",
          "old_line": 1,
          "new_line": 1,
          "old_params": 1,
          "new_params": 2
        }
      ],
      "hunks": []
    }
  ]
}
```

## Security & Process Execution

`agent-diff` uses zero FFI and makes no network requests. `pkg/diffcore`, `pkg/analyzer`, and `pkg/report` declare `caps: []`. `pkg/codebase` declares `caps: [.Fs, .Process]` and invokes `std.sys.Process` with explicit argument vectors and timeouts (never via a shell):

- `git` (`pkg/codebase/git.blood`): diffs, status, worktree listing, and optional `--blame` (30 s timeout).
- Compiler/checker executables (`pkg/codebase/runner.blood`): `blood`, `cargo`, `tsc`, `go`, or `--exec CMD` parsed directly into `[program, args...]` (60 s timeout).

## Build & Test

On this Intel Mac, `../bin/blood` runs the Blood `0.0.26` Linux `x86_64` compiler in Docker:

```sh
export PATH="/usr/local/bin:$PATH"
cd "/Users/fi-it/Documents/projects/BLOOD projects/bdiff"
../bin/blood check
../bin/blood lint
../bin/blood test --release
../bin/blood build agent_diff.main -o out/agent-diff --opt 3
```

Latest verification results:
- `blood check`: **clean** (`176 ms`, 0 errors)
- `blood lint`: **clean — 0 findings** (`308 ms`, 0 errors, 0 warnings, 0 advice)
- `blood test --release`: **33 passed** (`18.12 s`)
- `blood build --opt 3`: **999.7 KiB** `x86_64-unknown-linux-gnu` binary (zero FFI)

To build a native Intel macOS binary instead:

```sh
../bin/blood build --target macos-x64 --emit ir -o out
sh out/bootstrap.sh
./out/blood0 --version
```

*(Note: `macos-x64` is not tested in Blood's upstream CI.)*

## Benchmarks

Measured inside the `blood-toolchain` Docker container (7 runs each, wall-clock ms) on a **34-file, 349,896-byte** corpus combining `bgzip` and `agent-diff` sources with edits across 3 files:

| Command | Median | Individual Runs (ms) |
| --- | ---: | --- |
| `diff -ru` | 5 ms | `5, 5, 5, 4, 5, 4, 4` |
| `agent-diff dir --no-check` | 10 ms | `10, 10, 10, 10, 11, 11, 10` |
| `agent-diff dir --stat --no-check` | 10 ms | `10, 10, 10, 10, 10, 10, 10` |
| `agent-diff dir` *(structural + static + logic + arity + root-cause + feedback)* | 16 ms | `16, 16, 16, 16, 16, 16, 16` |

Smoke tests completed in **3 ms** (`agent-diff snippet`) and **49 ms** (`agent-diff wt` across 2 Git worktrees detecting 7 `SIGNATURE_ARITY_MISMATCH` callers, 1 rename-aware `BROKEN_SYMBOL_REF`, 4 Blood/logic errors, 1 `HOT_OVERLAP` `WORKTREE_CONFLICT`, plus priority-ordered `AGENT NEXT ACTIONS` and `MISTAKE PATTERNS`).
