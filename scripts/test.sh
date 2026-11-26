#!/bin/bash
#
# Run the plugin's integration test with the RPMs in out/: the gateway
# installs this repository's strongswan package and the plugin built against
# it, and a client connects with a pre-shared key that RADIUS returns.
#
# Usage: scripts/test.sh           # after scripts/build-el9.sh
#        KEEP=1 scripts/test.sh    # leave the containers running, to debug
#
# Uses podman, or docker if podman is not installed.
#
set -euo pipefail

cd "$(dirname "$0")/.."
scripts/checkout-plugin.sh
mkdir -p psk-radius/out
rm -f psk-radius/out/*.rpm
cp out/strongswan-[0-9]*.x86_64.rpm out/strongswan-psk-radius-[0-9]*.x86_64.rpm psk-radius/out/
psk-radius/test/run.sh
