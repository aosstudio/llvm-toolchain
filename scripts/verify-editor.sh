#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d "$PWD/out/verify-editor.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" TMPDIR="$work"
tar -xzf "out/dist/$EDITOR_ASSET" -C "$work"
if [[ $HOST == *-linux-* ]]; then
    PYTHONPATH=build-common/python python3 -B -m build_common.linux_runtime verify clang-tools "$HOST" "$work"
fi
case "$HOST" in
    *-windows) suffix=.exe ;;
    *) suffix= ;;
esac
if [[ $HOST == *-macos ]]; then
    bash scripts/verify-macos.sh "$work/bin/clangd" "$work/bin/clang-format"
fi
for tool in clangd clang-format; do
    version=$("$work/bin/$tool$suffix" --version)
    printf '%s\n' "$version"
    first=${version%%$'\n'*}
    [[ " ${first%$'\r'} " == *" $tool version $LLVM_VERSION "* ]]
    if [[ $HOST == *-linux-gnu ]]; then
        [[ $version == *"$LLVM_COMMIT"* ]]
    fi
    if [[ $tool == clangd ]]; then
        case "$HOST" in
            x86_64-*) [[ $version == *"Platform: x86_64-"* ]] ;;
            aarch64-*) [[ $version =~ Platform:\ (aarch64|arm64)- ]] ;;
        esac
    fi
done
for project in llvm clang clang-tools-extra; do
    test -s "$work/share/licenses/$project/LICENSE.TXT"
done
test -s "$work/lib/clang/${LLVM_VERSION%%.*}/include/stddef.h"
if (( $# )); then
    project=$(realpath "${1:?Set JNI_APP to the SDK sample built by Gradle}")
    database="$project/.cxx/tools/debug/x86_64"
    test -s "$database/compile_commands.json"
    file="$project/greeting.cpp"
else
    database="$work"
    file="$work/editor.cpp"
    cp tests/editor.cpp "$file"
    printf '%s\n' -ffreestanding -nostdlibinc > "$work/compile_flags.txt"
fi
"$work/bin/clang-format$suffix" --style=LLVM --dry-run --Werror "$file"
"$work/bin/clangd$suffix" --enable-config=0 --background-index=0 \
    --compile-commands-dir="$database" --check="$file" 2>&1 | tee "$work/check.log"
if (( $# )); then
    # Reject a successful parse that silently used the host fallback command.
    grep -Eq 'Compile command from CDB .*--target=x86_64[^ ]*-linux-android[0-9]+ .*--sysroot=' "$work/check.log"
fi
