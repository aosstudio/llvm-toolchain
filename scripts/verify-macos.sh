#!/usr/bin/env bash
set -euo pipefail
arch=${HOST%%-*}
[[ $arch != aarch64 ]] || arch=arm64
for binary in "$@"; do
    [[ $(lipo -archs "$binary") == "$arch" ]]
    codesign --verify "$binary"
    minimum=$(xcrun vtool -show-build "$binary" | awk '$1 == "minos" { print $2 }')
    printf '%s requires macOS %s\n' "$binary" "${minimum:-unknown}"
    [[ $minimum =~ ^[0-9]+([.][0-9]+){1,2}$ ]]
    awk -v version="$minimum" -v target="$MACOS_DEPLOYMENT_TARGET" 'BEGIN {
        split(version, v, ".")
        split(target, t, ".")
        for (i = 1; i <= 3; ++i)
            if (v[i]+0 != t[i]+0) exit (v[i]+0 > t[i]+0)
    }'
done
