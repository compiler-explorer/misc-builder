#!/usr/bin/env bash

## $1 : version, like v0.9 (tag) or master (branch)
## $2 : destination: a directory or S3 path (eg. s3://...)
## $3 : last revision successfully build (optional)
set -exu

ROOT=$PWD
VERSION=$1
LAST_REVISION=${3-}
FULLNAME=mrustc-${VERSION}-$(date +%Y%m%d)

OUTPUT=${ROOT}/${FULLNAME}.tar.xz
S3OUTPUT=
if [[ $2 =~ ^s3:// ]]; then
    S3OUTPUT=$2
else
    if [[ -d "${2}" ]]; then
        OUTPUT=$2/${FULLNAME}.tar.xz
    else
        OUTPUT=${2-$OUTPUT}
    fi
fi

if [[ "${VERSION}" != "master" ]]; then
    echo "Only support building master"
    exit 1
fi

URL="https://github.com/thepowersgang/mrustc.git"
BRANCH="${VERSION}"
REVISION=$(git ls-remote --heads "${URL}" "refs/heads/${BRANCH}" | cut -f 1)

echo "ce-build-revision:${REVISION}"
echo "ce-build-output:${OUTPUT}"

if [[ "${REVISION}" == "${LAST_REVISION}" ]]; then
    echo "ce-build-status:SKIPPED"
    exit
fi

OUTPUT=$(realpath "${OUTPUT}")

git clone --depth 1 --single-branch -b "${BRANCH}" "${URL}"
cd mrustc

# mrustc needs a newer libstdc++ than the system one. Link it statically, as minicargo and mrustc
# also run during this build, where the newer shared library isn't on the library path.
export CXX=/opt/compiler-explorer/gcc-12.1.0/bin/g++
export LINKFLAGS_EXTRA="-static-libstdc++ -static-libgcc"

# build mrustc
make RUSTCSRC

# build needed libs
make -f minicargo.mk LIBS

# don't need debug symbols, intermediate c or txt
rm -f bin/*.debug
find output/ \( -name '*_dbg.txt' -or -name '*.c' -or -name '*.txt' \) -exec rm {} \;

# Don't try to compress the binaries as they don't like it

export XZ_DEFAULTS="-T 0"
tar Jcf "${OUTPUT}" --transform "s,^./,./${FULLNAME}/," ./bin/ ./output/

if [[ -n "${S3OUTPUT}" ]]; then
    aws s3 cp "${OUTPUT}" "${S3OUTPUT}"
fi

echo "ce-build-status:OK"
