#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
umask 022
printf '%s  out/%s\n' "$LLVM_SHA256" "$LLVM_SOURCE" | sha256sum --check
if [[ $(uname -s) == Linux ]]; then
    case "$(findmnt -n -o FSTYPE -T out)" in
        tmpfs|ramfs) echo 'Use a disk-backed output directory.' >&2; exit 1 ;;
    esac
fi
work=$(mktemp -d out/editor.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
stage="$work/package"
licenses="$stage/share/licenses"
mkdir -p "$licenses" out/dist
source=${LLVM_SOURCE%.tar.xz}
export XZ_OPT=-T4
if [[ $HOST == *-macos ]]; then
    # The upstream Apple Silicon binaries require macOS 14.
    arch=${HOST%%-*}
    [[ $arch != aarch64 ]] || arch=arm64
    export TMPDIR="$PWD/$work/tmp"
    mkdir "$TMPDIR"
    tar -xJf "out/$LLVM_SOURCE" -C "$work" "$source"/{llvm,clang,clang-tools-extra,cmake,libc,third-party}
    cmake -G Ninja -S "$work/$source/llvm" -B "$work/build" \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_APPLE_SILICON_PROCESSOR="$arch" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_DEPLOYMENT_TARGET" -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$MACOS_SDK" --show-sdk-path)" \
        -DLLVM_HOST_TRIPLE="${HOST%%-*}-apple-darwin" \
        -DLLVM_ENABLE_PROJECTS='clang;clang-tools-extra' -DLLVM_TARGETS_TO_BUILD='AArch64;ARM;RISCV;X86' \
        -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF \
        -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF \
        -DLLVM_ENABLE_TERMINFO=OFF -DLLVM_PARALLEL_LINK_JOBS=1
    cmake --build "$work/build" --parallel "${BUILD_JOBS:-4}" --target clangd clang-format clang-resource-headers
    mkdir -p "$stage/bin" "$stage/lib/clang/23"
    cp "$work/build/bin/"{clangd,clang-format} "$stage/bin/"
    cp -R "$work/build/lib/clang/23/include" "$stage/lib/clang/23/"
    for tool in "$stage"/bin/*; do
        strip -S "$tool"
        codesign --force --sign - --timestamp=none "$tool"
    done
elif [[ $HOST == *-linux-musl ]]; then
    inputs=out/$HOST
    (cd "$inputs" && sha256sum --strict -c "../../locks/$HOST.sha256")
    mkdir -p "$stage/bin" "$stage/lib"
    while read -r _ name; do
        case "$name" in
            clang23-extra-tools-*) files=(usr/lib/llvm23/bin/{clangd,clang-format}) ;;
            clang23-headers-*) files=(usr/lib/llvm23/lib/clang/23/include) ;;
            clang23-libs-*) files=(usr/lib/llvm23/lib/libclang-cpp.so.23.1) ;;
            llvm23-libs-*) files=(usr/lib/libLLVM.so.23.1) ;;
            *) exit 1 ;;
        esac
        tar --warning=no-unknown-keyword -xzf "$inputs/$name" -C "$work" "${files[@]}"
    done < "locks/$HOST.sha256"
    mv "$work"/usr/lib/llvm23/bin/* "$stage/bin/"
    mv "$work"/usr/lib/llvm23/lib/* "$work/usr/lib/libLLVM.so.23.1" "$stage/lib/"
    for tool in "$stage"/bin/*; do
        patchelf --set-rpath "\$ORIGIN/../lib" "$tool"
    done
    printf '%s\n' 'AOSStudio changed the RUNPATH of Alpine clangd and clang-format to load the accompanying LLVM and Clang libraries.' > "$licenses/NOTICE"
else
    printf '%s  out/%s\n' "$LLVM_BINARY_SHA256" "$LLVM_BINARY" | sha256sum --check
    binary=${LLVM_BINARY%.tar.xz}
    suffix=
    if [[ $HOST == *-windows ]]; then
        suffix=.exe
    fi
    tar -xJf "out/$LLVM_BINARY" --strip-components=1 -C "$stage" \
        "$binary/bin/clangd$suffix" "$binary/bin/clang-format$suffix" "$binary/lib/clang/${LLVM_VERSION%%.*}/include"
fi

bash scripts/llvm-notices.sh "$licenses" editor
if [[ $HOST == *-linux-* ]]; then
    PYTHONPATH=build-common/python python3 -B -m build_common.linux_runtime install clang-tools "$HOST" "$stage"
fi

tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --format=gnu \
    -C "$stage" -cf - bin lib share | gzip -n > "$work/$EDITOR_ASSET"
mv -f "$work/$EDITOR_ASSET" "out/dist/$EDITOR_ASSET"
sha256sum "out/dist/$EDITOR_ASSET"
