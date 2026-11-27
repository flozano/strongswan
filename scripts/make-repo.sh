#!/bin/bash
#
# Make the dnf repository from signed RPMs: el9/<arch>/ and el9/SRPMS/ with
# their repodata, each repomd.xml signed with the release key, the public key
# and a .repo file. Run inside an EL9 container, as the CI does.
#
# Usage:
#     RPM_SIGNING_KEY="$(cat secret-key.asc)" \
#         scripts/make-repo.sh RPM-DIR SITE-DIR BASE-URL
#     e.g. scripts/make-repo.sh rpms/ site/ https://flozano.github.io/strongswan
#
# RPM_SIGNING_KEY is the armored secret key, without a passphrase. RPMs whose
# signature does not verify with the repository's public key are left out.
#
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
PUBKEY_NAME=RPM-GPG-KEY-strongswan
PUBKEY="$SRC/$PUBKEY_NAME"

[ $# -eq 3 ] || { echo "usage: $0 RPM-DIR SITE-DIR BASE-URL"; exit 1; }
IN=$1
OUT=$2
BASEURL=${3%/}
[ -n "${RPM_SIGNING_KEY:-}" ] || { echo "RPM_SIGNING_KEY is not set"; exit 1; }

dnf -y -q install createrepo_c gnupg2 >/dev/null
rpmkeys --import "$PUBKEY"

# One directory per architecture, as $basearch in the .repo file: x86_64,
# aarch64. noarch packages go into each of them.
ARCHES=(x86_64 aarch64)
mkdir -p "$OUT/el9/SRPMS"
for arch in "${ARCHES[@]}"; do mkdir -p "$OUT/el9/$arch"; done
n=0
for rpm in "$IN"/*.rpm; do
	out=$(rpmkeys --checksig "$rpm" 2>&1) || true
	if [[ "$out" != *": digests signatures OK" ]]; then
		echo "left out, signature does not verify: $(basename "$rpm")"
		continue
	fi
	case "$rpm" in
	*.src.rpm) dirs=(SRPMS) ;;
	*.noarch.rpm) dirs=("${ARCHES[@]}") ;;
	*) dirs=("$(rpm -qp --qf '%{ARCH}' "$rpm")") ;;
	esac
	for dir in "${dirs[@]}"; do
		[ -d "$OUT/el9/$dir" ] || { echo "unexpected architecture $dir: $(basename "$rpm")"; exit 1; }
		cp "$rpm" "$OUT/el9/$dir/"
	done
	n=$((n + 1))
done
[ "$n" -gt 0 ] || { echo "no signed RPMs in $IN"; exit 1; }

GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'gpgconf --kill gpg-agent; rm -rf "$GNUPGHOME"' EXIT
printf '%s\n' "$RPM_SIGNING_KEY" | gpg --batch --quiet --import
FPR=$(gpg --batch --with-colons --list-secret-keys | awk -F: '/^fpr:/ { print $10; exit }')
gpg --dearmor < "$PUBKEY" > "$GNUPGHOME/public.gpg"

for dir in "$OUT"/el9/*/; do
	createrepo_c --quiet "$dir"
	gpg --batch --yes --armor --detach-sign --local-user "$FPR" \
		--output "$dir/repodata/repomd.xml.asc" "$dir/repodata/repomd.xml"
	# The signature must verify with the key users import, not just the one in
	# the secret.
	gpgv --keyring "$GNUPGHOME/public.gpg" "$dir/repodata/repomd.xml.asc" "$dir/repodata/repomd.xml"
	echo "$(basename "$dir"): $(find "$dir" -maxdepth 1 -name '*.rpm' | wc -l) packages"
done

cp "$PUBKEY" "$OUT/"
cat > "$OUT/strongswan.repo" <<EOF
[strongswan]
name=strongSwan for EL9 - \$basearch
baseurl=$BASEURL/el9/\$basearch/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=$BASEURL/$PUBKEY_NAME

[strongswan-source]
name=strongSwan for EL9 - Source
baseurl=$BASEURL/el9/SRPMS/
enabled=0
gpgcheck=1
repo_gpgcheck=1
gpgkey=$BASEURL/$PUBKEY_NAME
EOF
cat > "$OUT/index.html" <<EOF
<!doctype html>
<meta charset="utf-8">
<title>strongSwan for EL9</title>
<p>A dnf repository with strongSwan for EL9 and the strongswan-psk-radius
plugin. See the README of
<a href="https://github.com/${GITHUB_REPOSITORY:-flozano/strongswan}">its repository</a>.</p>
<pre>sudo curl -o /etc/yum.repos.d/strongswan.repo $BASEURL/strongswan.repo</pre>
EOF
