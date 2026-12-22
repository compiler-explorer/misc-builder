#!/usr/bin/env bash

## $1 : version
## $2 : destination: a directory or S3 path (eg. s3://...)
## $3 : last revision successfully build

set -ex

ROOT=$PWD
VERSION="${1}"
LAST_REVISION="${3}"

if [[ "${VERSION}" != "main" ]]; then
    echo "Only support building main"
    exit 1
fi

URL="https://github.com/KhronosGroup/SPIRV-Tools.git"
BRANCH="main"

FULLNAME=SPIRV-Tools-${VERSION}-$(date +%Y%m%d)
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

REVISION=$(git ls-remote --heads "${URL}" "refs/heads/${BRANCH}" | cut -f 1)
echo "ce-build-revision:${REVISION}"
echo "ce-build-output:${OUTPUT}"

if [[ "${REVISION}" == "${LAST_REVISION}" ]]; then
    echo "ce-build-status:SKIPPED"
    exit
fi

## From now, no unset variable
set -u

OUTPUT=$(realpath "${OUTPUT}")

export PATH=${PATH}:/cmake/bin

git clone "${URL}" --branch "${BRANCH}"
pushd SPIRV-Tools

./utils/git-sync-deps

# git-sync-deps checks out Chromium's build files, which CMake doesn't need, into build/
rm -rf build
# The tests don't build with this image's GCC 9, and it gives warnings that are errors by default
cmake -S . -B build -G "Unix Makefiles" -DSPIRV_SKIP_TESTS=ON -DSPIRV_WERROR=OFF
cmake --build build --parallel $(nproc)

export XZ_DEFAULTS="-T 0"
# The site only uses the binaries in build/tools. The rest is gigabytes of sources and objects.
tar Jcf "${OUTPUT}" --exclude=CMakeFiles --transform "s,^./,./${FULLNAME}/," ./LICENSE ./build/tools

if [[ -n "${S3OUTPUT}" ]]; then
    aws s3 cp "${OUTPUT}" "${S3OUTPUT}"
fi

popd

echo "ce-build-status:OK"
