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
    "alpine": "alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf"
  },
  "aarch64-linux-musl": {
    "tools": ["clang-tools", "lldb"],
    "runner": "ubuntu-26.04-arm",
    "debian": "debian@sha256:65d15c0ac2dd6639a130a05ffaf36b9d60697ef8d07125d79aecaaa9871bc97b",
    "alpine": "alpine@sha256:1829893486be257df5049ab3b7fc95afbd0fc09d89803cbc580bda1ba5386b29"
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
