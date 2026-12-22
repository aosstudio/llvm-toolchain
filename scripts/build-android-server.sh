#!/usr/bin/env bash
set -euo pipefail
: "${ANDROID_NDK_HOME:?Set ANDROID_NDK_HOME to the extracted AOSStudio NDK}"
source_tree=$LLVM_TREE
build=$SERVER_BUILD
case $ANDROID_ABI in
    x86_64) triple=x86_64-linux-android; backend=X86 ;;
    x86) triple=i686-linux-android; backend=X86 ;;
    arm64-v8a) triple=aarch64-linux-android; backend=AArch64 ;;
    armeabi-v7a) triple=armv7-linux-androideabi; backend=ARM ;;
    *) echo "Unsupported Android ABI: $ANDROID_ABI" >&2; exit 1 ;;
esac
export CMAKE_BUILD_PARALLEL_LEVEL=$BUILD_JOBS
mkdir -p "$build/tmp"
export TMPDIR="$build/tmp"
# Strip at link time so the ELF build ID excludes local paths in DWARF.
cmake -G Ninja -S "$source_tree/llvm" -B "$build" \
    -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$ANDROID_ABI" -DANDROID_PLATFORM=android-28 -DANDROID_STL=c++_static \
    -DCMAKE_EXE_LINKER_FLAGS=-Wl,--strip-all \
    -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_CXX_FLAGS="-ffile-prefix-map=$source_tree=/llvm" \
    -DLLVM_APPEND_VC_REV=OFF -DLLVM_ENABLE_PROJECTS='clang;lldb' -DLLVM_TARGETS_TO_BUILD="$backend" \
    -DLLVM_HOST_TRIPLE="$triple" -DLLVM_NATIVE_TOOL_DIR=/usr/lib/llvm-21/bin \
    -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF \
    -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_ZSTD=OFF \
    -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_TERMINFO=OFF -DLLVM_ENABLE_LIBPFM=OFF \
    -DLLDB_ENABLE_PYTHON=OFF -DLLDB_ENABLE_SWIG=OFF -DLLDB_ENABLE_LUA=OFF \
    -DLLDB_ENABLE_LIBEDIT=OFF -DLLDB_ENABLE_LIBXML2=OFF -DLLDB_ENABLE_CURSES=OFF \
    -DLLDB_ENABLE_LZMA=OFF -DLLDB_ENABLE_FBSDVMCORE=OFF
cmake --build "$build" --target lldb-server --parallel "$BUILD_JOBS"
