# JSON Schema, Worktrees & Blood Library Integration

## `--json` Output Schema

Strict RFC 8259 JSON produced via `std.json.Writer`:

```json
{
  "ok": false,
  "mode": "snippet | file | dir | git | check | worktree",
  "target_a": "HEAD",
  "target_b": "WORKTREE",
  "elapsed_ms": 16,
  "summary": {
    "scanned_files": 34,
    "unchanged_files": 31,
    "changed_files": 3,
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
      "snippet": "let got = decompress(gz.view_of())?",
      "suggested_fix": "Update call site to match new signature: ...",
      "root_cause": {
        "kind": "caused_by_removed_symbol",
        "source_file": "pkg/gzip/gzip.blood",
        "source_line": 162,
        "source_symbol": "decompress",
        "explanation": "Signature of `decompress` changed from 1 to 2 params at pkg/gzip/gzip.blood:162",
        "git_commit": "optional — present only with --blame",
        "git_author": "optional — present only with --blame",
        "git_summary": "optional — present only with --blame"
      }
    }
  ],
  "agent_feedback": {
    "root_cause_count": 4,
    "cascading_count": 0,
    "patterns": [
      {
        "code": "SIGNATURE_ARITY_MISMATCH",
        "count": 7,
        "rule_summary": "Update every caller after adding or removing function parameters."
      }
    ],
    "next_actions": [
      {
        "priority": 2,
        "file": "pkg/gzip/gzip_tests.blood",
        "line": 12,
        "action": "Update call site to match new signature: ...",
        "reason": "SIGNATURE_ARITY_MISMATCH: ..."
      }
    ]
  },
  "worktrees": [
    {
      "path": "/repo/main",
      "branch": "main",
      "head": "45e0867a9725",
      "changed_files": 2,
      "added_lines": 9,
      "deleted_lines": 2,
      "errors": 12,
      "warnings": 0
    }
  ],
  "worktree_conflicts": [
    {
      "rel_path": "apps/bgzip/main.blood",
      "severity": "HOT_OVERLAP",
      "reason": "Overlapping lines modified across 2 worktrees",
      "worktrees": ["main", "feat-x"],
      "overlap_lines": [500, 501]
    }
  ],
  "files": [
    {
      "old_path": "lib.blood",
      "new_path": "lib.blood",
      "status": "M",
      "is_binary": false,
      "added": 1,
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
      "hunks": [
        {
          "old_start": 1,
          "old_count": 3,
          "new_start": 1,
          "new_count": 3,
          "header_hint": "pub fn a(x: u64, y: u64) -> u64 {"
        }
      ]
    }
  ]
}
```

### Enum Values

- `files[].status`: `A` (added), `D` (deleted), `M` (modified), `R` (renamed), `=` (unchanged)
- `files[].structural_changes[].kind`: `added`, `removed`, `renamed`, `signature_changed`, `body_modified`
- `findings[].severity`: `error`, `warning`
- `worktree_conflicts[].severity`:
  - `HOT_OVERLAP` — same line ranges edited in 2+ worktrees (also emits a `P2` `WORKTREE_CONFLICT` error)
  - `SAME_FILE_MODIFIED` — same file edited in 2+ worktrees on disjoint hunks (informational warning in `worktree_conflicts`, does not fail exit code by itself)

When `--errors-only` is passed, `files` is `[]` while `summary`, `findings`,
`agent_feedback`, `worktrees`, and `worktree_conflicts` stay complete. When
`--stat` is passed, `hunks` is omitted from each file entry while
`structural_changes` is kept.

## Multi-Agent Worktree Coordination

Before merging or spawning parallel edits in Git worktrees:

1. Run `agent-diff wt . --json --errors-only`.
2. Check `worktree_conflicts`:
   - `HOT_OVERLAP`: pause one agent, rebase/merge the overlapping file first, or
     partition edits by file/function.
   - `SAME_FILE_MODIFIED`: safe to proceed in parallel, expect a clean merge.
3. Check per-worktree `errors` counts in `worktrees[]` to isolate which branch
   introduced a regression.
4. Diff two candidate worktrees directly with `agent-diff wt <branchA> <branchB>`.

## Embedding `agent-diff` Packages in Blood Workspaces

Each library package is independently reusable with explicit capabilities:

| Package | Path | `caps` | Key Entry Points |
| --- | --- | --- | --- |
| `diffcore` | `agent-diff/pkg/diffcore` | `[]` (pure) | `fnv1a_64`, `split_lines`, `diff_bytes`, `diff_files`, `extract_blocks`, `diff_structure`, `hunks_overlap` |
| `analyzer` | `agent-diff/pkg/analyzer` | `[]` (pure) | `scan_file`, `scan_logic_and_types`, `extract_removed_symbols`, `find_broken_references`, `check_signature_and_mut_callsites`, `parse_blood_json`, `parse_generic_diagnostics`, `attribute_root_causes`, `build_feedback` |
| `codebase` | `agent-diff/pkg/codebase` | `[.Fs, .Process]` | `scan_tree`, `diff_trees`, `load_remaining_text_files`, `git_diff_bundle`, `list_worktrees`, `git_blame_line`, `detect_worktree_conflicts`, `run_compiler` |
| `report` | `agent-diff/pkg/report` | `[]` (pure) | `render(data: Data, options: FormatOptions) -> str` |

Reference them via `.Path` in a Blood `package.blood` (remember to grant
`caps: [.Fs, .Process]` on `Dep { name: "codebase", ... }`).
