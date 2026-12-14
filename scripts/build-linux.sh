#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C.UTF-8

jobs=$1
if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]] || ! getconf GNU_LIBC_VERSION >/dev/null; then
    printf '%s\n' 'This build requires a Linux x86-64 host with glibc.' >&2
    exit 1
fi
if [[ ! $jobs =~ ^[1-9][0-9]*$ ]]; then
    printf '%s\n' 'Set BUILD_JOBS to a positive integer.' >&2
    exit 1
fi

mkdir -p out
out=$(realpath out)
case "$(findmnt --noheadings --output FSTYPE --target "$out")" in
    tmpfs | ramfs)
        printf '%s\n' 'Use a disk-backed LLVM build directory.' >&2
        exit 1
        ;;
esac

exec 9>"$out/build.lock"
flock 9
work=$(mktemp -d "$out/work.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/tmp"
export TMPDIR="$work/tmp"

source_tree="$out/source-$LLVM_SHA256"
build_dir="$out/build-$LLVM_SHA256"
bash scripts/fetch.sh "$LLVM_SOURCE" "$LLVM_SOURCE_URL" "$LLVM_SHA256"

bash scripts/extract-llvm.sh

prefix=/opt/aosstudio/llvm
components=(
    LLVM clang-cpp clang clang-resource-headers lld libclang
    llvm-ar llvm-cov llvm-dwp llvm-nm llvm-objcopy llvm-objdump
    llvm-profdata llvm-ranlib llvm-readelf llvm-readobj llvm-size llvm-strings
    llvm-strip llvm-symbolizer
)
distribution=$(IFS=';'; printf '%s' "${components[*]}")
cmake -S "$source_tree/llvm" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$prefix" \
    -DCLANG_VENDOR=AOSStudio \
    -DCLANG_DEFAULT_LINKER=lld \
    -DCLANG_LINK_CLANG_DYLIB=ON \
    -DLLVM_BUILD_LLVM_DYLIB=ON \
    -DLLVM_LINK_LLVM_DYLIB=ON \
    -DLLVM_ENABLE_PROJECTS='clang;lld' \
    -DLLVM_TARGETS_TO_BUILD='AArch64;ARM;BPF;RISCV;X86' \
    -DLLVM_DISTRIBUTION_COMPONENTS="$distribution" \
    -DLLVM_PARALLEL_LINK_JOBS=1 \
    -DLLVM_INCLUDE_TESTS=OFF \
    -DLLVM_INCLUDE_BENCHMARKS=OFF \
    -DLLVM_INCLUDE_EXAMPLES=OFF \
    -DLLVM_INCLUDE_DOCS=OFF \
    -DLLVM_ENABLE_LIBXML2=OFF \
    -DLLVM_ENABLE_LIBEDIT=OFF \
    -DLLVM_ENABLE_CURL=OFF \
    -DLLVM_ENABLE_ZLIB=FORCE_ON \
    -DLLVM_ENABLE_ZSTD=FORCE_ON
cmake --build "$build_dir" --parallel "$jobs" --target distribution
DESTDIR="$work/install" cmake --build "$build_dir" --parallel 1 --target install-distribution-stripped

stage="$work/install$prefix"
mkdir -p "$stage/share/licenses"
for project in llvm clang lld; do
    install -m 0644 "$source_tree/$project/LICENSE.TXT" "$stage/share/licenses/$project.txt"
done
{
    printf 'LLVM version: %s\nSource commit: %s\n' "$LLVM_VERSION" "$LLVM_COMMIT"
    printf 'Source archive: %s\n' "$LLVM_SOURCE_URL"
    getconf GNU_LIBC_VERSION
} > "$stage/aosstudio-build-info.txt"

tar --create --gzip --file "$work/$LLVM_ASSET" --directory "$stage" .
mkdir -p "$out/dist"
mv -f "$work/$LLVM_ASSET" "$out/dist/$LLVM_ASSET"
