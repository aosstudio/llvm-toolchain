#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d "$PWD/out/verify-lldb.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" TMPDIR="$work" PYTHONDONTWRITEBYTECODE=1
tar -xzf "out/dist/$LLDB_ASSET" -C "$work"
for tool in lldb lldb-dap; do
    version=$("$work/bin/$tool" --version 2>&1) || { echo "$version" >&2; exit 1; }
    printf '%s\n' "$version"
    [[ $version == *"lldb version $LLVM_VERSION"* && $version != *Traceback* ]]
done
test -s "$work/share/licenses/lldb/LICENSE.TXT"
test -s "$work/share/licenses/lldb/tools/lldb-dap/LICENSE.TXT"
test -s "$work/lib/clang/${LLVM_VERSION%%.*}/include/stddef.h"
"${CXX:-c++}" -g -O0 tests/hello.cpp -o "$work/hello"
"$work/bin/lldb" -x -b "$work/hello" -o 'breakpoint set -n main' | tee "$work/result"
grep -Eq 'Breakpoint 1: .*main.* at hello.cpp:[0-9]+' "$work/result"
