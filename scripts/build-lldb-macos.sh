#!/usr/bin/env bash
set -euo pipefail
[[ $(uname -s) == Darwin ]]
case $HOST in
    aarch64-macos) arch=arm64 ;;
    x86_64-macos) arch=x86_64 ;;
    *) exit 1 ;;
esac

source="$PWD/out/lldb/macos-source-$LLVM_SHA256"
python="$LLDB_BUILD/python"
mkdir -p "$LLDB_BUILD/tmp"
export TMPDIR="$LLDB_BUILD/tmp" PYTHONDONTWRITEBYTECODE=1 XZ_OPT=-T4 LC_ALL=C TZ=UTC
work=$(mktemp -d "$LLDB_BUILD/inputs.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

if [[ ! -d $source ]]; then
    mkdir "$work/source"
    tar -xJf "out/$LLVM_SOURCE" --strip-components=1 -C "$work/source" \
        "${LLVM_SOURCE%.tar.xz}"/{llvm,clang,lldb,cmake,libc,third-party}
    mv -T "$work/source" "$source" || [[ -d $source ]]
fi
if [[ ! -f $python/.input-$LLDB_PYTHON_SHA256 ]]; then
    if [[ -e $python ]]; then
        printf 'Use a fresh LLDB_BUILD for the locked Python input: %s\n' "$python" >&2
        exit 1
    fi
    mkdir "$work/python"
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=2 -C "$work/python" \
        --exclude='*/site-packages' python/install
    touch "$work/python/.input-$LLDB_PYTHON_SHA256"
    mv -T "$work/python" "$python"
fi

flags="\"-ffile-prefix-map=$source=/usr/src/aosstudio-llvm\" \"-ffile-prefix-map=$LLDB_BUILD=/usr/src/aosstudio-llvm-build\""
cmake -G Ninja -S "$source/llvm" -B "$LLDB_BUILD" \
    -DCMAKE_C_COMPILER="$(xcrun --sdk "$MACOS_SDK" --find clang)" \
    -DCMAKE_CXX_COMPILER="$(xcrun --sdk "$MACOS_SDK" --find clang++)" \
    -DCMAKE_C_FLAGS="$flags" -DCMAKE_CXX_FLAGS="$flags" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_APPLE_SILICON_PROCESSOR="$arch" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_DEPLOYMENT_TARGET" -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$MACOS_SDK" --show-sdk-path)" \
    -DLLVM_HOST_TRIPLE="${HOST%%-*}-apple-darwin" \
    -DLLVM_ENABLE_PROJECTS='clang;lldb' -DLLVM_TARGETS_TO_BUILD='AArch64;ARM;RISCV;X86' \
    -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF \
    -DLLVM_APPEND_VC_REV=OFF -DLLVM_PARALLEL_LINK_JOBS=1 -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF \
    -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLDB_INCLUDE_TESTS=OFF \
    -DLLDB_ENABLE_LIBXML2=OFF -DLLDB_ENABLE_LZMA=OFF -DLLDB_ENABLE_LIBEDIT=OFF -DLLDB_ENABLE_CURSES=OFF \
    -DLLDB_ENABLE_LUA=OFF -DLLDB_USE_SYSTEM_DEBUGSERVER=ON -DLLDB_ENABLE_PYTHON=ON -DLLDB_ENABLE_DYNAMIC_SCRIPTINTERPRETERS=OFF \
    -DPython3_EXECUTABLE="$python/bin/python$LLDB_PYTHON_MINOR" \
    -DPython3_LIBRARY="$python/lib/libpython$LLDB_PYTHON_MINOR.dylib" \
    -DPython3_INCLUDE_DIR="$python/include/python$LLDB_PYTHON_MINOR" \
    -DLLDB_EMBED_PYTHON_HOME=ON -DLLDB_PYTHON_HOME=../python \
    -DLLDB_PYTHON_RELATIVE_PATH="python/lib/python$LLDB_PYTHON_MINOR/site-packages" \
    -DLLDB_NO_INSTALL_DEFAULT_RPATH=ON -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
    '-DCMAKE_INSTALL_RPATH=@loader_path/../lib;@loader_path/../python/lib'
cmake --build "$LLDB_BUILD" --parallel "$BUILD_JOBS" --target lldb lldb-dap lldb-argdumper clang-resource-headers
