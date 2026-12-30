# agent-diff CLI & Modes Reference

## Subcommands

```text
agent-diff [OPTIONS] snippet               diff/check inline or stdin code snippets
agent-diff [OPTIONS] snip                  alias for `snippet`
agent-diff [OPTIONS] file <A> <B>          diff two files and scan B for errors
agent-diff [OPTIONS] dir <A> <B>           diff two directories/codebases + cross-file ref/arity check
agent-diff [OPTIONS] git [PATH]            diff Git working tree vs HEAD (or --staged / --base..--head)
agent-diff [OPTIONS] worktree [PATH]       inspect all Git worktrees + detect overlapping conflicts
agent-diff [OPTIONS] wt [PATH]             alias for `worktree`
agent-diff [OPTIONS] worktree <wtA> <wtB>  diff two Git worktrees (path or branch name)
agent-diff [OPTIONS] check [PATH]          git diff + static/logic analysis + compiler diagnostics (--compiler auto)
agent-diff [OPTIONS] <A> <B>               auto-detect file pair or directory pair
agent-diff [OPTIONS]                       defaults to `agent-diff git .`
```

## Snippet Flags (`snippet` / `snip`)

| Flag | Description |
| --- | --- |
| `--old TEXT` | Inline old code snippet |
| `--new TEXT` | Inline new code snippet |
| `--old-file PATH` | Read old code from a file on disk (paired with `--new`) |
| `--stdin` | Read snippet from stdin; split old vs new on a `<<<BDIFF_NEW>>>` line (otherwise scans entire input as new code) |
| `--lang EXT` | Language extension hint for analysis (default: `blood`; e.g. `rs`, `py`, `ts`, `tsx`, `js`, `go`, `c`, `cpp`, `java`, `json`, `toml`) |

## General Flags

| Flag | Description |
| --- | --- |
| `-f`, `--format FMT` | Output format: `agent` (default), `json`, `unified` (alias: `diff`) |
| `--json` | Shorthand for `--format json` |
| `-e`, `--errors-only` | Emit only summary, errors, root causes, next actions, mistake patterns, and worktree conflicts |
| `--stat` | Show changed file counts and `[struct]` deltas without hunk lines |
| `-U`, `--context N` | Context lines around edits (default: `3`) |
| `--check` / `--no-check` | Enable (default) or disable static, logic, arity, and root-cause checks |
| `--compiler MODE` | Compiler checker: `auto`, `blood`, `cargo`, `tsc`, `go`, `none` (default: `none`; `auto` in `check`) |
| `--exec CMD` | Run a custom checker command directly as argv (no shell, 60 s timeout) |
| `--base REF` | Base Git ref (commit, branch, or tag) |
| `--head REF` | Head Git ref (paired with `--base` for `A..B` commit diff) |
| `--staged`, `--cached` | Diff staged index against `HEAD` |
| `--blame` | Attach `git blame` commit/author/summary to `pre_existing` findings |
| `--ignore NAME` | Ignore an extra directory or file name (repeatable) |
| `--no-ignore` | Disable default ignore list |
| `--max-files N` | Max changed files printed (default: `200`) |
| `--max-hunks N` | Max hunks printed per file (default: `50`) |
| `--strict` | Exit `1` on warnings as well as errors |
| `--exit-code` | Exit `1` when any file differs |
| `-V`, `--version` | Print `agent-diff 0.2.1 (pure Blood 0.0.26)` |
| `-h`, `--help` | Print CLI help |

Most value flags also accept `--flag=VALUE` (e.g. `--format=json`, `--lang=rs`,
`--context=1`, `--base=main`).

## Exit Codes

| Code | Meaning |
| --- | --- |
| `0` | Clean — no errors (no warnings under `--strict`; no diffs under `--exit-code`) |
| `1` | Errors detected (or warnings with `--strict`, or diffs with `--exit-code`) |
| `2` | CLI usage error, I/O error, or Git failure |

## Default Ignored Directories

Skipped automatically in `dir`, `git`, `check`, and `wt` modes unless
`--no-ignore` is passed:

`.git`, `.blood`, `target`, `node_modules`, `dist`, `build`, `__pycache__`,
`.venv`, `venv`, `.cache`, `.next`, `.turbo`, `out`

## Practical Recipes

```sh
# Inline snippet check (~3 ms)
./.agents/skills/bdiff/scripts/run_agent_diff.sh snippet --lang blood \
  --old 'pub fn add(a: u64) -> u64 { a + 1 }' \
  --new 'pub fn add_v2(a: u64) -> u64 { a + 1 }'

# Piped old/new snippets via stdin as JSON
printf "pub fn a(x: u64) -> u64 {\n    x\n}\n<<<BDIFF_NEW>>>\npub fn a(x: u64, y: u64) -> u64 {\n    x + y\n}\n" \
  | ./.agents/skills/bdiff/scripts/run_agent_diff.sh snippet --stdin --json --lang blood

# Compare an existing file on disk against a proposed edit string
./.agents/skills/bdiff/scripts/run_agent_diff.sh snippet --old-file pkg/lib.blood --new "$NEW_CODE" --errors-only

# Diff staged changes only
./.agents/skills/bdiff/scripts/run_agent_diff.sh git . --staged --errors-only

# Diff two branches/commits and attribute pre-existing errors via git blame
./.agents/skills/bdiff/scripts/run_agent_diff.sh git . --base main --head HEAD --blame

# Run custom test/linter command and correlate its diagnostics to diff hunks
./.agents/skills/bdiff/scripts/run_agent_diff.sh git . --exec "blood check --json" --json --errors-only

# Inspect all worktrees for bugs and overlapping edits
./.agents/skills/bdiff/scripts/run_agent_diff.sh wt . --errors-only

# Compare two worktrees directly by branch name
./.agents/skills/bdiff/scripts/run_agent_diff.sh wt main feat-auth --stat

# Fast raw unified diff without static analysis
./.agents/skills/bdiff/scripts/run_agent_diff.sh dir ./old ./new --no-check --format unified
```

## Building & Rebuilding `agent-diff`

On Intel macOS (`bin/blood` runs the Linux `x86_64` compiler in Docker):

```sh
export PATH="/usr/local/bin:$PATH"
cd agent-diff
../bin/blood check
../bin/blood lint
../bin/blood test --release
../bin/blood build agent_diff.main -o out/agent-diff --opt 3
```

Optional native Intel macOS IR build (untested in upstream Blood CI):

```sh
../bin/blood build --target macos-x64 --emit ir -o out
sh out/bootstrap.sh
./out/blood0 --version
```
