#!/bin/sh
# Portable runner for bdiff (native on Linux or via blood-toolchain Docker on Intel macOS).
# Honors AGENT_DIFF_BIN if set, and preserves stdin for `bdiff snippet --stdin`.
set -eu

script_dir=$(CDPATH='' cd -P -- "$(dirname -- "$0")" && pwd -P)

# Locate workspace root containing agent-diff/out/agent-diff.
search=$script_dir
root=""
while [ "$search" != "/" ]; do
  if [ -x "$search/agent-diff/out/agent-diff" ]; then
    root=$search
    break
  fi
  if [ -x "$search/out/agent-diff" ] && [ -f "$search/workspace.blood" ]; then
    root=$(dirname -- "$search")
    break
  fi
  search=$(dirname -- "$search")
done

if [ -n "${AGENT_DIFF_BIN:-}" ] && [ -x "$AGENT_DIFF_BIN" ]; then
  exec "$AGENT_DIFF_BIN" "$@"
fi

if [ -z "$root" ]; then
  echo "run_agent_diff.sh: agent-diff/out/agent-diff not found. Build it with:" >&2
  echo "  cd agent-diff && ../bin/blood build agent_diff.main -o out/agent-diff --opt 3" >&2
  exit 2
fi

bin="$root/agent-diff/out/agent-diff"
if [ "$(uname -s)" = "Linux" ]; then
  exec "$bin" "$@"
fi

cwd=$(pwd -P)
case "$cwd/" in
  "$root"/*) mount=$root ;;
  *) mount=$cwd ;;
esac

export PATH="/usr/local/bin:/Applications/Docker.app/Contents/Resources/bin:/opt/homebrew/bin:$PATH"
if ! command -v docker >/dev/null 2>&1; then
  echo "run_agent_diff.sh: docker not found (required on Intel macOS to run Linux agent-diff binary)" >&2
  exit 2
fi

if [ "$mount" = "$root" ]; then
  exec docker run --rm --init -i \
    --mount "type=bind,source=$root,target=$root" \
    -w "$cwd" \
    blood-toolchain "$bin" "$@"
else
  exec docker run --rm --init -i \
    --mount "type=bind,source=$root,target=$root" \
    --mount "type=bind,source=$cwd,target=$cwd" \
    -w "$cwd" \
    blood-toolchain "$bin" "$@"
fi
