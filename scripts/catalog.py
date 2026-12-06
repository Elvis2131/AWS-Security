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
