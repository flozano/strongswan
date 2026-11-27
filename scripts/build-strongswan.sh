#!/bin/bash
#
# Build strongSwan RPMs for EL9 with a newer upstream release than EPEL 9 has.
# Run inside an EL9 container (AlmaLinux, Rocky), as the CI does;
# scripts/build-el9.sh runs it locally.
#
# Takes Fedora's epel9 packaging at the commit in release.conf,
# changes only Version, Release and the changelog, checks the upstream tarball
# against Fedora's checksums and its signature, and builds with the test suite.
#
# Usage:
#     scripts/build-strongswan.sh
#     -> out/strongswan-*.rpm (binary and source packages), out/STRONGSWAN_BUILT
#
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=release.conf
. "$SRC/release.conf"
V=$STRONGSWAN_VERSION
R=$STRONGSWAN_RELEASE

dnf -y -q install epel-release dnf-plugins-core rpm-build git crypto-policies-scripts >/dev/null
dnf config-manager --set-enabled crb

TOP=$(mktemp -d)
# src.fedoraproject.org sometimes drops a clone halfway; a fresh directory per
# attempt.
PKG=
for i in 1 2 3; do
	git clone -q https://src.fedoraproject.org/rpms/strongswan.git "$TOP/packaging-$i" &&
		{ PKG=$TOP/packaging-$i; break; }
	sleep 15
done
[ -n "$PKG" ] || { echo "could not clone Fedora's packaging"; exit 1; }
git -C "$PKG" checkout -q "$FEDORA_PACKAGING_COMMIT"
mkdir -p "$TOP/SOURCES" "$TOP/SPECS"
find "$PKG" -maxdepth 1 -type f ! -name strongswan.spec ! -name sources \
	! -name changelog ! -name .gitignore -exec cp {} "$TOP/SOURCES/" \;

SPEC="$TOP/SPECS/strongswan.spec"
sed -e "s/^Version:[[:space:]].*/Version:        $V/" \
	-e "s/^Release:[[:space:]].*/Release:        $R%{?dist}/" \
	"$PKG/strongswan.spec" |
	awk -v cl="$SRC/changelog" \
		'{ print } /^%changelog$/ { while ((getline line < cl) > 0) print line }' > "$SPEC"
grep -qx "Version:        $V" "$SPEC" && grep -qx "Release:        $R%{?dist}" "$SPEC" ||
	{ echo "could not set Version and Release in the spec"; exit 1; }

cd "$TOP/SOURCES"
for f in "strongswan-$V.tar.bz2" "strongswan-$V.tar.bz2.sig"; do
	curl -sSfL --retry 5 --retry-all-errors --connect-timeout 30 -O "https://download.strongswan.org/$f"
done
sha512sum -c --quiet - <<EOF
$STRONGSWAN_TARBALL_SHA512  strongswan-$V.tar.bz2
$STRONGSWAN_SIGNATURE_SHA512  strongswan-$V.tar.bz2.sig
EOF

dnf -y -q builddep -D "_with_check 1" "$SPEC" >/dev/null
# Test environment only: one libtls test negotiates TLS 1.0 with SHA-1
# signatures, which EL9's DEFAULT crypto policy forbids. The packages are
# built the same either way.
update-crypto-policies --set DEFAULT:SHA1 >/dev/null
# %prep verifies the tarball signature (gpgverify).
rpmbuild --define "_topdir $TOP" --with check -ba "$SPEC" > "$TOP/rpmbuild.log" 2>&1 ||
	{ tail -80 "$TOP/rpmbuild.log"; exit 1; }
grep -E "^(PASS|FAIL): |^Passed all [0-9]+ '[^']+' suites|Good signature" "$TOP/rpmbuild.log"

mkdir -p "$SRC/out"
rm -f "$SRC"/out/*.rpm "$SRC/out/STRONGSWAN_BUILT" "$SRC/out/BUILT_AGAINST"
find "$TOP/RPMS" "$TOP/SRPMS" -name '*.rpm' ! -name '*-debuginfo-*' ! -name '*-debugsource-*' \
	-exec cp {} "$SRC/out/" \;
rpm -q --qf 'strongswan-%{VERSION}-%{RELEASE}\n' --specfile "$SPEC" | head -1 > "$SRC/out/STRONGSWAN_BUILT"
ls -la "$SRC/out"
