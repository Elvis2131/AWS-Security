#!/usr/bin/env python3
"""Contract tests that keep controls.yaml, the modules and the tests in step.

Run with: python3 scripts/check_catalog.py
"""
from __future__ import annotations

import re
import sys

from catalog import EXPECTED_CONTROLS, MODULES_DIR, ROOT, SERVICE_MODULES, load_catalog, owned_controls

errors: list[str] = []


def check(condition: bool, message: str) -> None:
    if not condition:
        errors.append(message)


catalog = load_catalog()["controls"]

# 1. The catalog is complete and well formed.
check(len(catalog) == EXPECTED_CONTROLS, f"controls.yaml lists {len(catalog)} controls, expected {EXPECTED_CONTROLS}")
for cid, control in catalog.items():
    check(re.fullmatch(r"[2-7](\.\d{1,2}){1,2}", cid) is not None, f"{cid}: malformed control ID")
    check(control["level"] in (1, 2), f"{cid}: level must be 1 or 2")
    check(control["assessment"] in ("Automated", "Manual"), f"{cid}: assessment must be Automated or Manual")
    check(control["implementation"] in ("enforced", "detected", "manual"), f"{cid}: unknown implementation")
    check((control["implementation"] == "manual") == (control["module"] is None), f"{cid}: manual controls have no module, others need one")
    check(control["module"] is None or control["module"] in SERVICE_MODULES, f"{cid}: unknown module {control['module']}")
    check(bool(control["title"]) and bool(control["how"]), f"{cid}: title and how are required")

# 2. Every module implements exactly the controls the catalog assigns to it.
#    The security module may additionally hold detective rules for controls
#    that another module enforces.
for module in SERVICE_MODULES:
    declared = owned_controls(module)
    assigned = {cid for cid, c in catalog.items() if c["module"] == module}
    check(assigned <= declared, f"modules/{module}: catalog assigns {sorted(assigned - declared)} but the module does not own them")
    extra = declared - assigned
    if module == "security":
        extra = {cid for cid in extra if catalog.get(cid, {}).get("implementation") != "enforced"}
    check(not extra, f"modules/{module}: owns {sorted(extra)} which the catalog does not assign to it")
    check(declared <= set(catalog), f"modules/{module}: owns controls missing from controls.yaml: {sorted(declared - set(catalog))}")

# 3. Shared files are symlinks, never copies.
shared = {
    "context.tf": SERVICE_MODULES + ["finops"],
    "controls.tf": SERVICE_MODULES,
    "versions.tf": SERVICE_MODULES + ["finops", "s3-secure-bucket"],
    "vpcs.tf": ["logging", "networking", "machine_learning"],
}
for filename, modules in shared.items():
    for module in modules:
        path = MODULES_DIR / module / filename
        check(path.is_symlink() and path.resolve() == (MODULES_DIR / "_shared" / filename).resolve(), f"modules/{module}/{filename} must be a symlink to modules/_shared/{filename}")

# 4. Every implemented control is exercised by at least one test.
test_text = "\n".join(p.read_text() for p in (ROOT / "tests").rglob("*") if p.suffix in (".hcl", ".feature"))
referenced = set(re.findall(r"(?<![\d.])([2-7](?:\.\d{1,2}){1,2})(?![\d.])", test_text))
for first, last in re.findall(r"(\d\.\d{1,2})\s*-\s*(\d\.\d{1,2})(?![\d.])", test_text):
    section, start = first.split(".")
    referenced |= {f"{section}.{n}" for n in range(int(start), int(last.split(".")[1]) + 1)}
untested = [cid for cid, c in catalog.items() if c["implementation"] != "manual" and cid not in referenced]
check(not untested, f"controls without a test reference: {untested}")

if errors:
    print("Catalog contract violations:")
    for error in errors:
        print(f"  - {error}")
    sys.exit(1)

implemented = sum(1 for c in catalog.values() if c["implementation"] != "manual")
print(f"OK: {len(catalog)} controls, {implemented} implemented, all owned, symlinked and tested.")
