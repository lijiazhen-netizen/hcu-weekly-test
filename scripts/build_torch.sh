#!/usr/bin/env bash
set -eo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../torch-source"

export DTK_ROOT=/opt/dtk
export DTK_PKG_URL="${RESOURCE_SERVER_URL%/}/dtk-pkg/dtk26.10/DTK-26.10-CentOS8.5-x86_64.tar.gz"
export MAGMA_URL="${RESOURCE_SERVER_URL%/}/thirdparty/pytorch/magma_v2.8.0-hip_DTK26.10/MAGMA-v2.8.0_hip.dtk26.10-16Oct2026.tar.gz"
export BUILD_PIP_INDEX_URL="${PYPI_URL%/}/nightly/dtk2610/+simple/"
export PIP_INDEX_URL="$BUILD_PIP_INDEX_URL"
host="${PIP_INDEX_URL#*://}"
export PIP_TRUSTED_HOST="${host%%[:/]*}"
export BUILD_PIP_TRUSTED_HOST="$PIP_TRUSTED_HOST"
export USE_GLOG=1
export MAX_JOBS=32

# Install the DTK package used by the existing Torch 2.13 CI.
install_dtk() (
  stage=$(mktemp -d)
  trap 'rm -rf -- "$stage"' EXIT
  wget --quiet --output-document="$stage/dtk.tar.gz" -- "$DTK_PKG_URL"
  mkdir -p "$stage/extract"
  tar -xzf "$stage/dtk.tar.gz" -C "$stage/extract"
  version_file=$(find "$stage/extract" -type f -path '*/.info/rocm_version' -print -quit)
  test -n "$version_file"
  mkdir -p "$DTK_ROOT"
  cp -a "${version_file%/.info/rocm_version}/." "$DTK_ROOT/"
)
install_dtk

bash scripts/build_hcu.sh
MANYLINUX_OUTPUT_DIR="$PWD/dist" bash scripts/build_hcu_manylinux.sh

shopt -s nullglob
wheels=(dist/torch-*-cp312-cp312-*manylinux*.whl)
if (( ${#wheels[@]} != 1 )); then
  echo "Expected exactly one Torch Python 3.12 manylinux wheel, found ${#wheels[@]}" >&2
  exit 1
fi
wheel_version=$(basename "${wheels[0]}" | cut -d- -f2)
torch_version=$(head -n 1 version.txt | tr -d '\r')
[[ "$torch_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ "$wheel_version" == "$torch_version" || "$wheel_version" == "$torch_version+"* ]]
echo "wheel_version=$wheel_version" >> "$GITHUB_OUTPUT"
echo "torch_version=$torch_version" >> "$GITHUB_OUTPUT"
echo "Wheel: ${wheels[0]}" >> "$GITHUB_STEP_SUMMARY"
