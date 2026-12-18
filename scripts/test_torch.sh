#!/usr/bin/env bash
set -eo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

source /opt/dtk/env.sh
python3 -I scripts/verify_torch.py "$WHEEL_VERSION" "$TORCH_SHA" --check-devices

export HCU_BASELINE_TYPE=nmz
export HCU_BASELINE_DTK_VERSION=2610
export HCU_CI_INDEX_URL="${PYPI_URL%/}/nightly/dtk2610/+simple/"
export HCU_CI_INTERNAL_REQUIREMENTS_INDEX_URL="$HCU_CI_INDEX_URL"
host="${HCU_CI_INDEX_URL#*://}"
env -u GITLAB_TOKEN python3 -m pip install --no-deps --index-url "$HCU_CI_INDEX_URL" \
  --trusted-host "${host%%[:/]*}" "hcu-torch-ci==${HCU_TORCH_CI_VERSION:-0.5.10}"

hcu-torch-ci run --mode full --repo "$PWD/torch-source" \
  --skip-installed-dependencies --devices 0,1,2,3,4,5,6,7 \
  --report-dir test-reports/full --policy report-only
