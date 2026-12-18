#!/usr/bin/env bash
set -eo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 -I scripts/verify_torch.py "$WHEEL_VERSION" "$TORCH_SHA"
if [[ -d torch-source/test-reports ]]; then
  while IFS= read -r summary; do
    cat "$summary" >> "$GITHUB_STEP_SUMMARY"
    printf '\n' >> "$GITHUB_STEP_SUMMARY"
  done < <(find torch-source/test-reports -name summary.md -type f | sort)
fi
