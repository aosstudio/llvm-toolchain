#!/usr/bin/env bash
set -euo pipefail
mkdir -p out
target=out/$1
url=$2
digest=$3
if [[ -f $target ]] && printf '%s  %s\n' "$digest" "$target" | sha256sum --check --status; then
    exit 0
fi
temp=$(mktemp out/download.XXXXXXXX)
trap 'rm -f -- "$temp"' EXIT
curl --disable --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
    --connect-timeout 30 --output "$temp" "$url"
printf '%s  %s\n' "$digest" "$temp" | sha256sum --check
mv -fT "$temp" "$target"
