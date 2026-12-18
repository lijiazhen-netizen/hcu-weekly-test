"""Adapt Megatron's existing Dockerfile to install the wheel from this run."""

import argparse
from pathlib import Path


def prepare(source: Path, destination: Path) -> None:
    dockerfile = source.read_text(encoding="utf-8")
    layer = 'RUN TORCH_TAG="torch${TORCH_VERSION//./}"'
    install = "pip install torch==${TORCH_VERSION} nvidia-resiliency-ext==0.7.0"
    if dockerfile.count(layer) != 1 or dockerfile.count(install) != 1:
        raise ValueError("Megatron Dockerfile Torch install changed; update weekly integration")

    replacement = (
        'ARG WEEKLY_TORCH_WHEEL_VERSION\n'
        'ENV PIP_CONSTRAINT=/opt/weekly-torch-constraint.txt\n'
        'RUN --mount=type=bind,from=weekly_torch_wheel,target=/tmp/weekly-torch-wheel,ro '
        'printf "torch==%s\\n" "${WEEKLY_TORCH_WHEEL_VERSION:?}" > "${PIP_CONSTRAINT}" \\\n'
        '    && python3 -m pip install --no-deps --force-reinstall /tmp/weekly-torch-wheel/*.whl \\\n'
        '    && TORCH_TAG="torch${TORCH_VERSION//./}"'
    )
    dockerfile = dockerfile.replace(layer, replacement).replace(
        install, "pip install /tmp/weekly-torch-wheel/*.whl nvidia-resiliency-ext==0.7.0"
    )
    destination.write_text(dockerfile, encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    prepare(args.source, args.destination)
