#!/bin/bash
#
# Check out the psk-radius plugin at the commit in release.conf, in
# psk-radius/.
#
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=release.conf
. "$SRC/release.conf"
DIR=$SRC/psk-radius
g() { git -c safe.directory="$DIR" -C "$DIR" "$@"; }

[ -d "$DIR/.git" ] || git clone -q "$PSK_RADIUS_REPO" "$DIR"
g cat-file -e "$PSK_RADIUS_COMMIT^{commit}" 2>/dev/null || g fetch -q origin
g -c advice.detachedHead=false checkout -q "$PSK_RADIUS_COMMIT"
[ "$(g rev-parse HEAD)" = "$PSK_RADIUS_COMMIT" ]
echo "psk-radius at $(g describe --tags --always)"
