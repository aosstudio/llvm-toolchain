#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d "$PWD/out/verify-lldb.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" TMPDIR="$work" PYTHONDONTWRITEBYTECODE=1
tar -xzf "out/dist/$LLDB_ASSET" -C "$work"
if [[ $HOST == *-linux-* ]]; then
    PYTHONPATH=build-common/python python3 -B -m build_common.linux_runtime verify lldb "$HOST" "$work"
fi
suffix=
python=
case $HOST in
    *-windows) suffix=.exe; python=$work/bin/python.exe ;;
    *-macos)
        python=$work/python/bin/python$LLDB_PYTHON_MINOR
        bash scripts/verify-macos.sh "$work/bin/"{lldb,lldb-dap,lldb-argdumper} "$work/lib/liblldb.dylib" \
            "$python" "$work/python/lib/libpython$LLDB_PYTHON_MINOR.dylib"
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
test -s "$work/lib/clang/${LLVM_VERSION%%.*}/include/stddef.h"
if [[ -n $python ]]; then
    "$python" -B tests/verify-lldb-dap.py "$work/bin" "$HOST"
fi
if [[ -n $python || $HOST == *-linux-gnu ]]; then
    test -s "$work/share/licenses/python/LICENSE.cpython.txt"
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
        compiler="out/wclang-${LLVM_BINARY_SHA256:0:12}/bin"
        fixture=$work/libhello.so
        "$compiler/clang.exe" --target=aarch64-linux-android28 -fuse-ld=lld \
            -g -O0 -nostdlib -shared -Wl,--build-id=none tests/hello.cpp -o "$fixture"
        # CIDR remaps the Android library directory before loading local symbols.
        remote=/data/app/org.example.debug/lib/arm64
        MSYS2_ARG_CONV_EXCL='target modules search-paths' "$work/bin/lldb.exe" -x -b "$fixture" \
            -o "target modules search-paths add $remote '$(cygpath -am "$work")'" \
            -o "target modules search-paths query $remote" | tee "$work/mapping.log"
        grep -Fxq "$(cygpath -aw "$work")" < <(tr -d '\r' < "$work/mapping.log")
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
