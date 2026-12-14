#!/usr/bin/env bash
set -euo pipefail
licenses=$1
source=${LLVM_SOURCE%.tar.xz}
case $2 in
    editor) notices=(clang-tools-extra/{LICENSE.TXT,clang-tidy/{cert,hicpp}/LICENSE.TXT}) ;;
    debugger) notices=(lldb/{LICENSE.TXT,tools/lldb-dap/LICENSE.TXT}) ;;
    *) exit 1 ;;
esac
mkdir -p "$licenses"
tar -xJf "out/$LLVM_SOURCE" --no-same-permissions --strip-components=1 -C "$licenses" \
    "$source"/{llvm,clang}/LICENSE.TXT "${notices[@]/#/$source/}" \
    "$source"/llvm/lib/Support/{BLAKE3/LICENSE,COPYRIGHT.regex,regstrlcpy.c,xxhash.cpp,MD5.cpp,ConvertUTF.cpp,UnicodeNameToCodepointGenerated.cpp}
support="$licenses/llvm/lib/Support"
for file in "$support"/*.c "$support"/*.cpp; do
    sed -n '/^\/\*$/,/^ *\*\/$/{p; /^ *\*\/$/q;}' "$file" > "${file%.*}.txt"
    test -s "${file%.*}.txt"
    rm -- "$file"
done
