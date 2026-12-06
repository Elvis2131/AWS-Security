"""Shared helpers for reading the control catalog and the module sources."""
from __future__ import annotations

import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
MODULES_DIR = ROOT / "modules"
SERVICE_MODULES = [
    "iam", "organizations", "storage", "logging", "monitoring",
    "networking", "compute", "security", "machine_learning",
]
EXPECTED_CONTROLS = 94

# Files maintained once in modules/_shared and copied into the listed
# directories (relative to the repository root) by scripts/sync_shared.py.
# Copies, not symlinks: module registries package the repository as an
# archive, and symlinks do not survive that reliably.
SHARED_FILES = {
    "context.tf": [f"modules/{m}" for m in SERVICE_MODULES + ["finops"]],
    "controls.tf": [f"modules/{m}" for m in SERVICE_MODULES],
    "versions.tf": ["."] + [f"modules/{m}" for m in SERVICE_MODULES + ["finops", "s3-secure-bucket"]],
    "vpcs.tf": [f"modules/{m}" for m in ["logging", "networking", "machine_learning"]],
}
GENERATED_HEADER = "# GENERATED COPY of modules/_shared/{name}. Edit that file, then run `make sync`.\n\n"


def shared_copies():
    """Yield (target path, expected content) for every shared-file copy."""
    for name, directories in SHARED_FILES.items():
        content = GENERATED_HEADER.format(name=name) + (MODULES_DIR / "_shared" / name).read_text()
        for directory in directories:
            yield ROOT / directory / name, content


def control_key(control_id: str) -> list[int]:
    return [int(part) for part in control_id.split(".")]


def load_catalog() -> dict:
    data = yaml.safe_load((ROOT / "controls.yaml").read_text())
    data["controls"] = dict(sorted(data["controls"].items(), key=lambda kv: control_key(kv[0])))
    return data


def owned_controls(module: str) -> set[str]:
    """Control IDs a module declares in `local.owned_controls`."""
    source = (MODULES_DIR / module / "main.tf").read_text()
    match = re.search(r"owned_controls\s*=\s*\[(.*?)\]\n", source, re.S)
    if not match:
        raise ValueError(f"modules/{module}/main.tf does not declare owned_controls")
    body = match.group(1)
    range_match = re.search(r'for n in range\((\d+), (\d+)\) : "(\d+)\.\$\{n\}"', body)
    if range_match:
        start, stop, section = (int(range_match.group(1)), int(range_match.group(2)), range_match.group(3))
        return {f"{section}.{n}" for n in range(start, stop)}
    return set(re.findall(r'"([\d.]+)"', body))
