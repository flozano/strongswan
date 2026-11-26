#!/bin/bash
#
# Build the psk-radius plugin, at the commit in release.conf, against the
# strongSwan source RPM that scripts/build-strongswan.sh left in out/. Run
# inside an EL9 container, as the CI does; scripts/build-el9.sh runs it
# locally.
#
# Usage:
#     scripts/build-plugin.sh
#     -> out/strongswan-psk-radius-*.rpm, out/BUILT_AGAINST
#
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
dnf -y -q install git >/dev/null
"$SRC/scripts/checkout-plugin.sh"

SRPMS=("$SRC"/out/strongswan-[0-9]*.src.rpm)
[ ${#SRPMS[@]} -eq 1 ] && [ -f "${SRPMS[0]}" ] ||
	{ echo "expected one strongSwan source RPM in out/, run scripts/build-strongswan.sh first"; exit 1; }

mkdir -p "$SRC/psk-radius/out"
rm -f "$SRC"/psk-radius/out/*.rpm
STRONGSWAN_SRPM=${SRPMS[0]} "$SRC/psk-radius/contrib/build-rpm.sh"
find "$SRC/psk-radius/out" -name 'strongswan-psk-radius-*.rpm' \
	! -name '*-debuginfo-*' ! -name '*-debugsource-*' -exec cp {} "$SRC/out/" \;
cp "$SRC/psk-radius/out/BUILT_AGAINST" "$SRC/out/"
ls -la "$SRC/out"
