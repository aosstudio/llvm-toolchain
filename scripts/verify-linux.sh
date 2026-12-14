#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C.UTF-8

out=$(realpath out)
exec 9>"$out/build.lock"
flock --shared 9
work=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
stage="$work/llvm"
mkdir "$stage"
tar --extract --gzip --file "$out/dist/$LLVM_ASSET" --directory "$stage"

bin="$stage/bin"
clang_version=$("$bin/clang" --version)
lld_version=$("$bin/ld.lld" --version)
[[ $clang_version == *"clang version $LLVM_VERSION"* ]]
[[ $lld_version == "LLD $LLVM_VERSION"* ]]

resource_dir=$("$bin/clang" -print-resource-dir)
[[ $resource_dir == "$stage"/lib/clang/* ]]
test -s "$resource_dir/include/stddef.h"

targets=$("$bin/clang" --print-targets)
for target in aarch64 arm bpf riscv64 x86-64; do
    grep -Eq "^[[:space:]]+${target}[[:space:]]+-" <<< "$targets"
done

symbols=$("$bin/llvm-readelf" --dyn-syms --wide "$stage/lib/libclang.so")
grep -Eq ' clang_parseTranslationUnit(@[^[:space:]]+)?$' <<< "$symbols"
for project in llvm clang lld; do
    test -s "$stage/share/licenses/$project.txt"
done

"$bin/clang++" -c tests/hello.cpp -o "$work/hello.o"
"$bin/llvm-ar" rcs "$work/libhello.a" "$work/hello.o"
"$bin/clang++" --ld-path="$bin/ld.lld" "$work/libhello.a" -o "$work/hello"
elf=$("$bin/llvm-readelf" --file-header "$work/hello")
grep -Eq 'Class:[[:space:]]+ELF64' <<< "$elf"
grep -Eq 'Machine:.*X86-64' <<< "$elf"
[[ $("$work/hello") == 'Hello from LLVM' ]]
printf '%s\n' 'Packaged LLVM toolchain verified.'
