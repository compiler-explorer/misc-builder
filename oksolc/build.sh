#!/usr/bin/env bash

## $1 : version, e.g. 0.2.5 (built from the matching v0.2.5 tag)
## $2 : destination directory
## $3 : last revision successfully built

set -ex
source common.sh

VERSION="${1}"
LAST_REVISION="${3:-}"

URL="https://github.com/okcontract/oksolc.git"
TAG="v${VERSION}"
REVISION=$(get_remote_revision "${URL}" "tags/${TAG}")

FULLNAME=oksolc-${VERSION}
OUTPUT=$(realpath "$2/${FULLNAME}.tar.xz")

initialise "${REVISION}" "${OUTPUT}" "${LAST_REVISION}"

git clone --depth 1 --branch "${TAG}" "${URL}"
cd oksolc

# Without -Dcpu=baseline Zig targets the build machine's own CPU, which CE hosts may not match.
zig build -Doptimize=ReleaseFast -Dcpu=baseline -Dstrip=true

# Only the command-line compiler is needed; leave out libsolc and its header.
mkdir -p /tmp/oksolc-install/bin
cp zig-out/bin/oksolc /tmp/oksolc-install/bin/

complete /tmp/oksolc-install "${FULLNAME}" "${OUTPUT}"
