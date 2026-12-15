#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d "$PWD/out/verify-lldb.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" TMPDIR="$work" PYTHONDONTWRITEBYTECODE=1
tar -xzf "out/dist/$LLDB_ASSET" -C "$work"
suffix=
if [[ $HOST == *-windows ]]; then
    suffix=.exe
    unset PYTHONHOME PYTHONPATH
fi
for tool in lldb lldb-dap; do
    version=$("$work/bin/$tool$suffix" --version 2>&1) || { echo "$version" >&2; exit 1; }
    printf '%s\n' "$version"
    [[ $version == *"lldb version $LLVM_VERSION"* && $version != *Traceback* ]]
done
test -s "$work/share/licenses/lldb/LICENSE.TXT"
test -s "$work/share/licenses/lldb/tools/lldb-dap/LICENSE.TXT"
test -s "$work/lib/clang/${LLVM_VERSION%%.*}/include/stddef.h"
fixture=$work/hello
if [[ $HOST == *-windows ]]; then
    test -s "$work/share/licenses/python/LICENSE.cpython.txt"
    "$work/bin/python.exe" -B tests/verify-lldb-dap.py "$work/bin" "$HOST"
    (
        cd "$work"
        bin/lldb.exe -x -b -o 'script import lldb, pathlib; assert pathlib.Path(lldb.__file__).resolve().is_relative_to(pathlib.Path.cwd()); print("Bundled LLDB Python bindings loaded")'
    ) | tee "$work/python.log"
    grep -Fxq 'Bundled LLDB Python bindings loaded' < <(tr -d '\r' < "$work/python.log")

    # Resolve a breakpoint in Android DWARF without needing an NDK, emulator or host SDK.
    compiler="out/wclang-${LLDB_BOOTSTRAP_SHA256:0:12}/bin"
    fixture=$work/libhello.so
    "$compiler/clang.exe" --target=aarch64-linux-android28 -fuse-ld=lld \
        -g -O0 -nostdlib -shared tests/hello.cpp -o "$fixture"
else
    "${CXX:-c++}" -g -O0 tests/hello.cpp -o "$fixture"
fi
"$work/bin/lldb$suffix" -x -b "$fixture" -o 'breakpoint set -n main' | tee "$work/result"
grep -Eq 'Breakpoint 1: .*main.* at hello.cpp:[0-9]+' "$work/result"
