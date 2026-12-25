#!/usr/bin/env bash
set -euo pipefail
prefix=${LLVM_PREFIX:-/usr/lib/llvm23}
grep -Fx "set(LLVM_PACKAGE_VERSION $LLVM_VERSION)" "$prefix/lib/cmake/llvm/LLVMConfig.cmake"
mkdir -p "$LLDB_BUILD/tmp"
export TMPDIR="$LLDB_BUILD/tmp"
cmake -G Ninja -S "$LLVM_TREE/lldb" -B "$LLDB_BUILD" \
    -DPython3_EXECUTABLE="$(command -v python3)" \
    -DLLVM_DIR="$prefix/lib/cmake/llvm" -DClang_DIR="$prefix/lib/cmake/clang" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O1 -DNDEBUG" \
    -DLLDB_ENABLE_PYTHON=OFF -DLLDB_ENABLE_SWIG=OFF -DLLDB_ENABLE_LUA=OFF \
    -DLLDB_ENABLE_LIBEDIT=OFF -DLLDB_ENABLE_LIBXML2=OFF -DLLDB_ENABLE_CURSES=OFF \
    -DLLDB_ENABLE_LZMA=OFF -DLLDB_ENABLE_FBSDVMCORE=OFF -DLLDB_INCLUDE_TESTS=OFF \
    -DLLVM_HOST_TRIPLE="${HOST%%-*}-alpine-linux-musl" -DLLDB_ENABLE_PROTOCOL_SERVERS=OFF
cmake --build "$LLDB_BUILD" --parallel "$BUILD_JOBS" --target lldb lldb-dap lldb-argdumper
