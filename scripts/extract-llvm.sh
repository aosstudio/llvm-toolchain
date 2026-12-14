#!/usr/bin/env bash
set -euo pipefail
tree=$PWD/out/source-$LLVM_SHA256
case "$(findmnt -n -o FSTYPE -T out)" in
    tmpfs|ramfs) echo 'Use a disk-backed output directory.' >&2; exit 1 ;;
esac
exec 8>out/source.lock
flock 8
if [[ ! -d $tree ]]; then
    work=$(mktemp -d out/source.XXXXXXXX)
    trap 'rm -rf -- "$work"' EXIT
    tar -xJf "out/$LLVM_SOURCE" --strip-components=1 -C "$work"
    mv -T "$work" "$tree"
fi
