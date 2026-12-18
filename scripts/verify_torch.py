"""Check the installed Torch wheel provenance and optionally its HCU runtime."""

import argparse
import ast
from importlib.metadata import distribution


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("commit")
    parser.add_argument("--check-devices", action="store_true")
    args = parser.parse_args()

    package = distribution("torch")
    if package.version != args.version:
        raise SystemExit(f"Expected torch {args.version}, found {package.version}")

    version_file = package.locate_file("torch/version.py")
    values = {}
    for node in ast.parse(version_file.read_text(encoding="utf-8")).body:
        if isinstance(node, ast.Assign):
            targets = node.targets
        elif isinstance(node, ast.AnnAssign):
            targets = [node.target]
        else:
            continue
        if isinstance(node.value, ast.Constant):
            for target in targets:
                if isinstance(target, ast.Name):
                    values[target.id] = node.value.value
    commit = values.get("git_version")
    if commit != args.commit:
        raise SystemExit(f"Expected Torch commit {args.commit}, found {commit}")
    print(f"Torch wheel: {package.version}; commit: {commit}")

    if args.check_devices:
        import torch

        if torch.version.git_version != args.commit:
            raise SystemExit(f"Imported unexpected Torch from {torch.__file__}")
        count = torch.cuda.device_count()
        if not torch.cuda.is_available() or count < 8:
            raise SystemExit(f"Expected at least 8 HCU devices, found {count}")
        print(f"Torch import: {torch.__file__}; HCU devices: {count}")


if __name__ == "__main__":
    main()
