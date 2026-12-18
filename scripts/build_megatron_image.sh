#!/usr/bin/env bash
set -eo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

shopt -s nullglob
wheels=(torch-wheel/*.whl)
(( ${#wheels[@]} == 1 ))
[[ "$(basename "${wheels[0]}")" == "torch-${WHEEL_VERSION}-"* ]]
python3 scripts/prepare_megatron_dockerfile.py \
  megatron-source/docker/Dockerfile megatron-source/docker/Dockerfile.weekly

image="${HARBOR_SITE}/${HARBOR_NAMESPACE}/megatron-weekly:${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
log=$(mktemp)
cleanup() {
  rm -f -- "$log"
  docker image rm "$image" || true
}
trap cleanup EXIT

docker buildx build --load --no-cache --network=host \
  --build-context "weekly_torch_wheel=${PWD}/torch-wheel" \
  --build-arg "BASE_IMAGE=${HARBOR_SITE}/hcu/base/dtk:26.10-ubuntu22.04-py3.12" \
  --build-arg "PIP_INDEX_URL=${PYPI_URL%/}/nightly/dtk2610/+simple/" \
  --build-arg "RESOURCE_SERVER_URL=${RESOURCE_SERVER_URL}" \
  --build-arg "BUILD_TIME=$(date -u +%Y%m%d-%H%M)" \
  --build-arg "TORCH_VERSION=${TORCH_VERSION}" \
  --build-arg "WEEKLY_TORCH_WHEEL_VERSION=${WHEEL_VERSION}" \
  --build-arg "RCCL_TEST=${RCCL_TEST}" \
  --build-arg "RCCL_TESTS_COMMIT=155f4748e6de7ce3ab54a0bf09931d9316262260" \
  --build-arg "RCCL_GPU_TARGETS=gfx936 gfx938" \
  --build-arg "RUN_NHC=${RUN_NHC}" \
  --build-arg "RUN_NHC_COMMIT=3e0016b4a999ca43638ff2009d8a315ede8f2f7f" \
  --label "org.opencontainers.image.revision=${MEGATRON_SHA}" \
  --label "hcu.weekly.torch.commit=${TORCH_SHA}" \
  --label "hcu.weekly.torch.version=${WHEEL_VERSION}" \
  -t "$image" -f megatron-source/docker/Dockerfile.weekly megatron-source

docker run --rm -i --entrypoint python3 "$image" \
  -I - "$WHEEL_VERSION" "$TORCH_SHA" < scripts/verify_torch.py

docker push "$image" 2>&1 | tee "$log"
digest=$(sed -n 's/.*digest: \(sha256:[0-9a-f]\{64\}\).*/\1/p' "$log" | tail -1)
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
image_ref="${image%:*}@${digest}"
echo "image=${image_ref}" >> "$GITHUB_OUTPUT"
echo "Megatron weekly image: \`${image_ref}\`" >> "$GITHUB_STEP_SUMMARY"
