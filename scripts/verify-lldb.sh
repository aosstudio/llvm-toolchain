#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d "$PWD/out/verify-lldb.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" TMPDIR="$work" PYTHONDONTWRITEBYTECODE=1
tar -xzf "out/dist/$LLDB_ASSET" -C "$work"
suffix=
python=
case $HOST in
    *-windows) suffix=.exe; python=$work/bin/python.exe ;;
    *-macos)
        python=$work/python/bin/python$LLDB_PYTHON_MINOR
        arch=${HOST%%-*}
        [[ $arch != aarch64 ]] || arch=arm64
        for binary in "$work/bin/"{lldb,lldb-dap,lldb-argdumper} "$work/lib/liblldb.dylib" \
            "$python" "$work/python/lib/libpython$LLDB_PYTHON_MINOR.dylib"; do
            [[ $(lipo -archs "$binary") == "$arch" ]]
            codesign --verify "$binary"
        done
        ;;
esac
if [[ -n $python ]]; then
    unset PYTHONHOME PYTHONPATH
    export PYTHONNOUSERSITE=1
fi
for tool in lldb lldb-dap; do
    version=$("$work/bin/$tool$suffix" --version 2>&1) || { echo "$version" >&2; exit 1; }
    printf '%s\n' "$version"
    [[ $version == *"lldb version $LLVM_VERSION"* && $version != *Traceback* ]]
done
test -s "$work/share/licenses/lldb/LICENSE.TXT"
test -s "$work/share/licenses/lldb/tools/lldb-dap/LICENSE.TXT"
test -s "$work/lib/clang/${LLVM_VERSION%%.*}/include/stddef.h"
if [[ -n $python ]]; then
    test -s "$work/share/licenses/python/LICENSE.cpython.txt"
    "$python" -B tests/verify-lldb-dap.py "$work/bin" "$HOST"
    (
        cd "$work"
        "bin/lldb$suffix" -x -b -o 'script import lldb, pathlib, sys; assert all(pathlib.Path(path).resolve().is_relative_to(pathlib.Path.cwd()) for path in (lldb.__file__, sys.prefix)); print("Bundled LLDB Python bindings loaded")'
    ) | tee "$work/python.log"
    grep -Fxq 'Bundled LLDB Python bindings loaded' < <(tr -d '\r' < "$work/python.log")
    if [[ $HOST == *-macos ]]; then
        "$python" -IB -c 'import lldb; print(lldb.SBDebugger.GetVersionString())' |
            grep -F "lldb version $LLVM_VERSION"
    fi
fi

case $HOST in
    *-windows)
        compiler="out/wclang-${LLDB_BOOTSTRAP_SHA256:0:12}/bin"
        fixture=$work/libhello.so
        "$compiler/clang.exe" --target=aarch64-linux-android28 -fuse-ld=lld \
            -g -O0 -nostdlib -shared tests/hello.cpp -o "$fixture"
        ;;
    *-macos)
        fixture=$work/hello.o
        xcrun clang --target=aarch64-linux-android28 -g -O0 -c tests/hello.cpp -o "$fixture"
        ;;
    *)
        fixture=$work/hello
        "${CXX:-c++}" -g -O0 tests/hello.cpp -o "$fixture"
        ;;
esac
"$work/bin/lldb$suffix" -x -b "$fixture" -o 'breakpoint set -n main' | tee "$work/result"
grep -Eq 'Breakpoint 1: .*main.* at hello.cpp:[0-9]+' "$work/result"
