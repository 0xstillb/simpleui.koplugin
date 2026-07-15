#!/usr/bin/env python3
"""Require evidence that manual release gates passed on the exact tagged commit."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = json.loads((ROOT / "fork" / "manifest.json").read_text(encoding="utf-8"))
REQUIRED_GATES = {
    "upgrade_from_v1_5_0",
    "settings_and_user_data_preserved",
    "home_library_collections_folder_covers",
    "grimmlink_add_delete_quick_actions",
    "all_books_and_default_route",
    "thai_and_mixed_thai_latin",
    "suspend_resume_rotation_eink",
    "ota_install_and_restart",
    "emulator",
    "physical_device",
}


def fail(message: str) -> None:
    raise SystemExit(f"release signoff failed: {message}")


def git(*args: str) -> str:
    result = subprocess.run(
        ["git", *args], cwd=ROOT, text=True, capture_output=True, check=False
    )
    if result.returncode:
        fail(result.stderr.strip() or "git command failed")
    return result.stdout.strip()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", required=True)
    args = parser.parse_args()

    expected_tag = "v" + MANIFEST["version"]
    if args.tag != expected_tag:
        fail(f"expected {expected_tag}, got {args.tag}")

    path = ROOT / "release" / "signoffs" / f"{args.tag}.json"
    if not path.is_file():
        fail(f"missing {path.relative_to(ROOT)}")

    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("tag") != args.tag:
        fail("signoff tag does not match filename")
    tested_commit = str(data.get("tested_commit", ""))
    if not re.fullmatch(r"[0-9a-f]{40}", tested_commit):
        fail("tested_commit must be a full lowercase commit hash")

    tag_commit = git("rev-parse", f"{args.tag}^{{commit}}")
    parents = git("rev-list", "--parents", "-n", "1", tag_commit).split()
    if len(parents) != 2:
        fail("tag must resolve to a non-merge signoff commit")
    if parents[1] != tested_commit:
        fail("tested_commit must be the sole parent of the tagged signoff commit")

    signoff_rel = path.relative_to(ROOT).as_posix()
    changed = {
        line for line in git("diff", "--name-only", tested_commit, tag_commit).splitlines()
        if line
    }
    if changed != {signoff_rel}:
        fail(f"tagged signoff commit must change only {signoff_rel}; changed={sorted(changed)}")

    for key in ("tested_at", "tester", "koreader_version"):
        if len(str(data.get(key, "")).strip()) < 3:
            fail(f"missing {key}")
    devices = data.get("devices")
    if not isinstance(devices, list) or len(devices) < 2:
        fail("devices must name an emulator and a physical device")

    gates = data.get("gates")
    if not isinstance(gates, dict):
        fail("missing gates object")
    missing = sorted(REQUIRED_GATES - set(gates))
    extra = sorted(set(gates) - REQUIRED_GATES)
    if missing or extra:
        fail(f"gate set mismatch; missing={missing}, extra={extra}")

    for name in sorted(REQUIRED_GATES):
        result = gates[name]
        if not isinstance(result, dict) or result.get("status") != "pass":
            fail(f"{name} is not pass")
        if len(str(result.get("evidence", "")).strip()) < 12:
            fail(f"{name} needs concrete evidence")

    print(
        f"release signoff passed for {args.tag}; tested source {tested_commit}, signoff {tag_commit}"
    )


if __name__ == "__main__":
    main()
