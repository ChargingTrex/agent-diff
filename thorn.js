const version = thorn.version
const mac = thorn.platform === "darwin-arm64"
const blood = thorn.import("blood")

export default thorn.build({
  name: "agent-diff",
  version,
  source: { url: `https://github.com/ChargingTrex/agent-diff/archive/refs/tags/v${version}.tar.gz` },
  requires: mac ? [] : [thorn.import("libc")],
  tools: mac ? [blood] : [blood, thorn.import("clang-bootstrap"), thorn.import("coreutils")],
  script: `
    mkdir -p "$out/bin" "$out/share/licenses/agent-diff"
    blood build agent_diff.main -o "$out/bin/agent-diff" --opt 3
    "$out/bin/agent-diff" --version | grep '^agent-diff '
    cp LICENSE README.md "$out/share/licenses/agent-diff/"
  `,
})
