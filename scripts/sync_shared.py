#!/usr/bin/env python3
"""Copy the files in modules/_shared into every module that uses them.

    python3 scripts/sync_shared.py          # write the copies
    python3 scripts/sync_shared.py --check  # fail if a copy is missing or differs
"""
from __future__ import annotations

import sys

from catalog import ROOT, shared_copies


def main() -> int:
    check = "--check" in sys.argv
    stale = []
    for path, content in shared_copies():
        if path.is_symlink() or not path.exists() or path.read_text() != content:
            stale.append(str(path.relative_to(ROOT)))
            if not check:
                if path.is_symlink():
                    path.unlink()
                path.write_text(content)
    if check and stale:
        print("Shared files out of sync (run `make sync`): " + ", ".join(stale))
        return 1
    print("Shared files are in sync." if not stale else "Synced: " + ", ".join(stale))
    return 0


if __name__ == "__main__":
    sys.exit(main())
