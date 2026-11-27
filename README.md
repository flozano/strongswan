# strongSwan for EL9

Newer [strongSwan](https://www.strongswan.org/) RPMs than EPEL 9 has, for EL9
(RHEL, AlmaLinux, Rocky Linux) on x86_64 and aarch64, built from Fedora's own
packaging, together with the
[psk-radius plugin](https://github.com/flozano/strongswan-psk-radius) built
against them. Both are in a signed dnf repository.

EPEL 9's strongswan (6.0.6-1.el9) has none of the security fixes released
since: CVE-2026-47895, fixed in 6.0.7, and the eleven fixed in
[6.1.0](https://github.com/strongswan/strongswan/releases/tag/6.1.0). Fedora
43 and 44 have 6.1.0.

## dnf repository

    sudo curl -o /etc/yum.repos.d/strongswan.repo \
        https://flozano.github.io/strongswan/strongswan.repo
    sudo dnf install strongswan

strongSwan's dependencies come from the distribution and EPEL, so enable EPEL
too. dnf checks the repository metadata and every package against the release
key below, which it imports from the repository the first time; compare the
fingerprint when it asks.

The repository's strongswan replaces EPEL's: its version is higher. Its
release (e.g. `6.1.0-0.1`) is below EPEL's own build of the same version, so
EPEL's package replaces this one once EPEL catches up.

The psk-radius plugin requires exactly the strongswan package it was built
against, so install and update the two together, or pin both:

    sudo dnf install strongswan-6.1.0-0.1.el9 strongswan-psk-radius-0.1.1-1.strongswan6.1.0.el9

From 6.1.0, upstream disables IKEv1 by default and has removed some plugins
(`gcrypt`, `led`, `duplicheck` and others), so check the release notes before
updating a gateway that uses them.

### Verifying packages

The RPMs and the repository metadata are signed with this key, which is in the
repository as
[`RPM-GPG-KEY-strongswan`](RPM-GPG-KEY-strongswan)
(it is also the psk-radius plugin's release key, hence its user ID
"strongswan-psk-radius release signing"):

    2B91 F35F 9491 3034 0F11  A9E8 0298 6632 30F9 7EEE

Check the fingerprint with `gpg --show-keys RPM-GPG-KEY-strongswan`,
then:

    sudo rpm --import RPM-GPG-KEY-strongswan
    rpm -K strongswan-*.rpm      # digests signatures OK

Each release also has a build provenance attestation, which shows an RPM was
built by this repository's workflow from the tagged commit:

    gh attestation verify strongswan-6.1.0-0.1.el9.x86_64.rpm --repo flozano/strongswan

## How the packages are built

[`scripts/build-strongswan.sh`](scripts/build-strongswan.sh) builds the
version in [`release.conf`](release.conf) from Fedora's epel9 packaging at a
pinned commit, changing only Version, Release and the changelog
([`changelog`](changelog)). It checks the upstream tarball against Fedora's
checksums and its signature, and runs strongSwan's test suite.

[`scripts/build-plugin.sh`](scripts/build-plugin.sh) builds the psk-radius
plugin, at the commit pinned in `release.conf`, against that strongSwan
source package. [`scripts/test.sh`](scripts/test.sh) runs the plugin's
integration test with both packages: a client connects to the gateway with a
pre-shared key that RADIUS returns.

To build and test locally, in AlmaLinux 9 containers (podman or docker), for
the machine's architecture:

    scripts/build-el9.sh      # -> out/*.rpm
    scripts/test.sh

CI does the same on every push, on x86_64 and aarch64 runners. A tag
`v$STRONGSWAN_VERSION-$STRONGSWAN_RELEASE` (e.g. `v6.1.0-0.1`) also signs the
RPMs, attaches them to a release, and publishes the RPMs of every release as
the dnf repository on GitHub Pages: `el9/x86_64/`, `el9/aarch64/` and
`el9/SRPMS/`, each with a signed `repomd.xml`, plus the public key and
`strongswan.repo` ([`scripts/make-repo.sh`](scripts/make-repo.sh)).

## License

The scripts in this repository are GPL-2.0-or-later, see [LICENSE](LICENSE).
The packages are built from strongSwan's sources (GPL-2.0-or-later) with
Fedora's packaging, and the psk-radius plugin is GPL-2.0-or-later.
