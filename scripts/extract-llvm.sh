#!/usr/bin/env bash
set -euo pipefail
case "$(findmnt -n -o FSTYPE -T out)" in
    tmpfs|ramfs) echo 'Use a disk-backed output directory.' >&2; exit 1 ;;
esac
exec 8>out/source.lock
flock 8
if [[ ! -d $LLVM_TREE ]]; then
    work=$(mktemp -d out/source.XXXXXXXX)
    trap 'rm -rf -- "$work"' EXIT
    tar -xJf "out/$LLVM_SOURCE" --strip-components=1 -C "$work"
    if [[ $ANDROID_ABI == x86 ]]; then
        patch --batch --fuzz=0 -d "$work" -p1 < patches/android-x86-ptrace.patch
    fi
    mv -T "$work" "$LLVM_TREE"
fi
