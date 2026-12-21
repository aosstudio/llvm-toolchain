#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d out/server-check.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
tar -xzf "out/dist/$SERVER_ASSET" -C "$work"
case "$ANDROID_ABI" in
    arm64-v8a) machine=AArch64 ;;
    armeabi-v7a) machine=ARM ;;
    x86) machine='Intel 80386' ;;
    x86_64) machine='Advanced Micro Devices X86-64' ;;
    *) exit 1 ;;
esac
server="$work/bin/lldb-server"
test -x "$server"
test -s "$work/share/licenses/lldb/LICENSE.TXT"
test -s "$work/share/licenses/ndk/libcxx.txt"
test -s "$work/share/licenses/ndk/clang-runtimes.txt"
readelf -h "$server" | grep -E "Machine: +$machine$"
readelf -l "$server" | grep -E 'Requesting program interpreter: /system/bin/linker(64)?\]'
readelf -d "$server" | awk '/NEEDED/ {print; if ($NF !~ /^\[lib(c|m|dl|log|z)\.so\]$/) exit 1}'
