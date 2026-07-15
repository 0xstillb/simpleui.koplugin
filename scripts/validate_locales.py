#!/usr/bin/env python3
"""Reject locale failures beyond the immutable-upstream baseline."""

from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = json.loads((ROOT / "fork" / "manifest.json").read_text(encoding="utf-8"))


def main() -> None:
    msgfmt = shutil.which("msgfmt")
    if not msgfmt:
        raise SystemExit("locale validation failed: msgfmt is not installed")

    actual: set[str] = set()
    with tempfile.TemporaryDirectory(prefix="simpleui-msgfmt-") as temp_dir:
        output = str(Path(temp_dir) / "messages.mo")
        for path in sorted((ROOT / "locale").glob("*.po")):
            result = subprocess.run(
                [msgfmt, "--check", "-o", output, str(path)],
                text=True,
                capture_output=True,
                check=False,
            )
            if result.returncode:
                actual.add(path.relative_to(ROOT).as_posix())

    expected = set(MANIFEST.get("locale_baseline_failures", []))
    added = sorted(actual - expected)
    resolved = sorted(expected - actual)
    if added:
        raise SystemExit(f"locale validation failed: new failures: {added}")
    if resolved:
        raise SystemExit(
            "locale baseline is stale; remove repaired files from manifest: "
            + repr(resolved)
        )
    print(
        f"locale validation passed (no failures beyond {len(expected)} "
        "immutable-upstream baseline files)"
    )


if __name__ == "__main__":
    main()
