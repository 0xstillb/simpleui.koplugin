#!/usr/bin/env python3
"""Validate private-fork metadata, delta allowlist, tags, and release ZIPs."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "fork" / "manifest.json"
META_PATH = ROOT / "_meta.lua"


def fail(message: str) -> None:
    raise SystemExit(f"fork validation failed: {message}")


def git(*args: str) -> str:
    result = subprocess.run(
        ["git", *args], cwd=ROOT, text=True, capture_output=True, check=False
    )
    if result.returncode:
        fail(result.stderr.strip() or "git command failed")
    return result.stdout.strip()


def lua_string(text: str, key: str) -> str:
    match = re.search(rf'^\s*{re.escape(key)}\s*=\s*"([^"]+)"', text, re.M)
    if not match:
        fail(f"missing string metadata key {key}")
    return match.group(1)


def lua_int(text: str, key: str) -> int:
    match = re.search(rf"^\s*{re.escape(key)}\s*=\s*(\d+)", text, re.M)
    if not match:
        fail(f"missing integer metadata key {key}")
    return int(match.group(1))


def changed_paths(base: str) -> set[str]:
    tracked = set(filter(None, git("diff", "--name-only", base, "--").splitlines()))
    untracked = set(
        filter(None, git("ls-files", "--others", "--exclude-standard").splitlines())
    )
    normalized = {path.replace("\\", "/") for path in tracked | untracked}
    return {
        path for path in normalized
        if not path.startswith((".codex-tmp/", "dist/"))
        and not path.lower().endswith(".zip")
    }


def validate_zip(path: Path) -> None:
    if not path.is_file():
        fail(f"ZIP not found: {path}")
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if not names:
            fail("ZIP is empty")
        for raw in names:
            item = PurePosixPath(raw)
            if item.is_absolute() or ".." in item.parts:
                fail(f"unsafe ZIP path: {raw}")
            if not item.parts or item.parts[0] != "simpleui.koplugin":
                fail(f"ZIP entry outside simpleui.koplugin/: {raw}")
            if ".git" in item.parts or ".github" in item.parts or "scripts" in item.parts:
                fail(f"development-only path packaged: {raw}")
        required = {
            "simpleui.koplugin/_meta.lua",
            "simpleui.koplugin/main.lua",
            "simpleui.koplugin/fork/manifest.json",
        }
        missing = required.difference(names)
        if missing:
            fail(f"ZIP missing required files: {sorted(missing)}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", help="existing release tag to validate")
    parser.add_argument("--zip", dest="zip_path", type=Path)
    args = parser.parse_args()

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    meta = META_PATH.read_text(encoding="utf-8")
    expected_version = (
        f"{manifest['upstream_version']}-fork.{manifest['fork_revision']}"
    )
    if manifest["version"] != expected_version:
        fail("manifest version does not match upstream version and fork revision")

    for key in ("version", "upstream_version", "upstream_commit"):
        if lua_string(meta, key) != str(manifest[key]):
            fail(f"_meta.lua {key} differs from manifest")
    if lua_int(meta, "fork_revision") != manifest["fork_revision"]:
        fail("_meta.lua fork_revision differs from manifest")

    for key in ("owner", "repo", "asset"):
        if lua_string(meta, key) != manifest["update"][key]:
            fail(f"_meta.lua update.{key} differs from manifest")

    resolved = git("rev-parse", f"{manifest['upstream_tag']}^{{commit}}")
    if resolved != manifest["upstream_commit"]:
        fail("upstream tag does not resolve to manifest upstream_commit")

    allowed = set(manifest["allowed_paths"])
    changed = changed_paths(manifest["upstream_commit"])
    unexpected = sorted(changed - allowed)
    stale = sorted(allowed - changed)
    if unexpected:
        fail(f"unclassified fork delta: {unexpected}")
    if stale:
        fail(f"stale allowed_paths entries: {stale}")

    if git("tag", "--list", manifest["rollback_tag"]) != manifest["rollback_tag"]:
        fail(f"rollback tag {manifest['rollback_tag']} is missing")

    if args.tag:
        expected_tag = "v" + manifest["version"]
        if args.tag != expected_tag:
            fail(f"tag must be {expected_tag}, got {args.tag}")
        if git("tag", "--list", args.tag) != args.tag:
            fail(f"release tag does not exist: {args.tag}")
        if git("status", "--porcelain"):
            fail("tag validation requires a clean worktree")

    if args.zip_path:
        validate_zip(args.zip_path.resolve())

    print(f"fork validation passed ({manifest['version']}, {len(changed)} delta paths)")


if __name__ == "__main__":
    main()
