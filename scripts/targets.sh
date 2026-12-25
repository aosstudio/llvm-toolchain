#!/usr/bin/env bash
set -euo pipefail

version=$(sed -n 's/^LLVM_VERSION := //p' locks/llvm.mk)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
targets=$(jq -c --arg version "$version" --argjson inputs "$DISPATCH_INPUTS" '
  [to_entries[] | .key as $target
    | select($inputs.all or $inputs[$target] == true)
    | .value | .tools[] as $tool
    | del(.tools) + {
        target: $target, tool: $tool,
        asset: "aosstudio-\($tool)-\($version)-\($target).tar.gz"
      }]
  | if length == 0 then error("Select at least one LLVM build target") else . end
' <<'JSON'
{
  "x86_64-linux-gnu": {
    "tools": ["clang-tools", "lldb"],
    "runner": "ubuntu-26.04",
    "debian": "debian@sha256:ab3b3c8c5159eebfca4376430132d53c4d425f869c765ecbe47177a030da575d"
  },
  "aarch64-linux-gnu": {
    "tools": ["clang-tools", "lldb"],
    "runner": "ubuntu-26.04-arm",
    "debian": "debian@sha256:65d15c0ac2dd6639a130a05ffaf36b9d60697ef8d07125d79aecaaa9871bc97b"
  },
  "x86_64-linux-musl": {
    "tools": ["clang-tools", "lldb"],
    "runner": "ubuntu-26.04",
    "debian": "debian@sha256:ab3b3c8c5159eebfca4376430132d53c4d425f869c765ecbe47177a030da575d",
    "alpine": "alpine@sha256:4982316723c1242097cdb63f1362899011d8f95168da8a619a774453b7d9e1c1"
  },
  "aarch64-linux-musl": {
    "tools": ["clang-tools", "lldb"],
    "runner": "ubuntu-26.04-arm",
    "debian": "debian@sha256:65d15c0ac2dd6639a130a05ffaf36b9d60697ef8d07125d79aecaaa9871bc97b",
    "alpine": "alpine@sha256:b5ac4df5e99669dffdfe70f57cf3002dc86c84de66424814811c8c035428ed4a"
  },
  "x86_64-macos": {"tools": ["clang-tools", "lldb"], "runner": "xcode-27"},
  "aarch64-macos": {"tools": ["clang-tools", "lldb"], "runner": "xcode-27"},
  "x86_64-windows": {"tools": ["clang-tools", "lldb"], "runner": "windows-2025-vs2026"},
  "aarch64-windows": {"tools": ["clang-tools", "lldb"], "runner": "windows-11-vs2026-arm"},
  "android-x86_64": {"tools": ["lldb-server"], "runner": "ubuntu-26.04"},
  "android-arm64-v8a": {"tools": ["lldb-server"], "runner": "ubuntu-26.04"},
  "android-x86": {"tools": ["lldb-server"], "runner": "ubuntu-26.04"},
  "android-armeabi-v7a": {"tools": ["lldb-server"], "runner": "ubuntu-26.04"}
}
JSON
)
printf 'version=%s\n' "$version" >> "$GITHUB_OUTPUT"
printf 'targets=%s\n' "$targets" >> "$GITHUB_OUTPUT"
