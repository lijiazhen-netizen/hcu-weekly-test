#!/usr/bin/env bash
set -eo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

source /opt/dtk/env.sh
python3 -I scripts/verify_torch.py "$WHEEL_VERSION" "$TORCH_SHA" --check-devices

cd megatron-source
export GPUS_PER_NODE=8
export MEGATRON_PATH="$PWD/3rdparty/Megatron-LM"
export DAS_HCU_CI_LOG_DIR="$PWD/ci-logs"
export DTK_ENV=/opt/dtk/env.sh
mkdir -p "$DAS_HCU_CI_LOG_DIR"
source tests/bw1100/ci/prepare_workspace.sh
bash tests/bw1100/pr/run_unit_tests.sh 2>&1 | tee "$DAS_HCU_CI_LOG_DIR/test.log"
