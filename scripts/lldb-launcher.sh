#!/bin/sh
set -eu
launcher=$(realpath "$0")
PYTHONHOME=${launcher%/bin/*}
export PYTHONHOME PYTHONDONTWRITEBYTECODE=1
unset PYTHONPATH
exec "$PYTHONHOME/libexec/${launcher##*/}" "$@"
