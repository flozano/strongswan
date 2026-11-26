#!/bin/bash
#
# Build the strongSwan RPMs and the plugin against them, in local AlmaLinux 9
# containers, as the CI does. scripts/test.sh then tests them.
#
# Usage:
#     scripts/build-el9.sh
#     -> out/strongswan-*.rpm, out/strongswan-psk-radius-*.rpm
#
# Uses podman, or docker if podman is not installed.
#
set -euo pipefail

cd "$(dirname "$0")/.."
ENGINE=$(command -v podman || command -v docker)
IMAGE=docker.io/library/almalinux:9

"$ENGINE" run --rm -v "$PWD:/src:Z" "$IMAGE" /src/scripts/build-strongswan.sh
"$ENGINE" run --rm -v "$PWD:/src:Z" "$IMAGE" /src/scripts/build-plugin.sh
