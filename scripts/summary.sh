#!/usr/bin/env bash
set -eo pipefail

{
  echo '## HCU weekly results'
  echo "- Plan: ${PLAN_RESULT}"
  echo "- Torch build: ${BUILD_RESULT}"
  echo "- Megatron image build: ${IMAGE_RESULT}"
  echo "- Image: ${IMAGE:-unavailable}"
  echo "- Torch commit: ${TORCH_SHA:-unavailable}"
  echo "- Megatron commit: ${MEGATRON_SHA:-unavailable}"
  echo "- Torch wheel version: ${WHEEL_VERSION:-unavailable}"
  echo "- Torch full job: ${TORCH_RESULT} (report-only policy; see test reports for case failures)"
  echo "- Megatron unit job: ${MEGATRON_RESULT} (bucket: ${BUCKET:-not configured})"
} >> "$GITHUB_STEP_SUMMARY"
[[ "$PLAN_RESULT" == success && "$BUILD_RESULT" == success && "$IMAGE_RESULT" == success && "$TORCH_RESULT" == success ]]
if [[ -n "$BUCKET" ]]; then
  [[ "$MEGATRON_RESULT" == success ]]
fi
