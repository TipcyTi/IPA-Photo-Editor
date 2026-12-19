#!/usr/bin/env python3
"""Read models.lock.json and verify downloaded third-party model bytes."""
import hashlib
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOCK = json.loads((ROOT / "models.lock.json").read_text(encoding="utf-8"))["model"]


def digest(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        while chunk := handle.read(1024 * 1024):
            h.update(chunk)
    return h.hexdigest()


def verify_archive(path: pathlib.Path) -> None:
    actual = digest(path)
    expected = LOCK["archive_sha256"]
    print(f"archive bytes={path.stat().st_size} sha256={actual}")
    if path.stat().st_size != LOCK["archive_bytes"] or actual != expected:
        raise SystemExit(f"Model archive integrity check failed: expected {expected}")


def verify_directory(directory: pathlib.Path) -> None:
    package = directory / "LaMa.mlpackage"
    if not package.is_dir():
        raise SystemExit(f"Missing LaMa.mlpackage under {directory}")
    for relative, expected in LOCK["files"].items():
        target = directory / relative
        if not target.is_file():
            raise SystemExit(f"Missing model file: {relative}")
        actual = digest(target)
        size = target.stat().st_size
        print(f"{relative}: bytes={size} sha256={actual}")
        if size != expected["bytes"] or actual != expected["sha256"]:
            raise SystemExit(f"Hash/size mismatch for {relative}")
    print(f"Verified pinned {LOCK['name']} Core ML package ({LOCK['license']}).")


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "github-url":
        print(LOCK["github_download"])
    elif mode == "archive":
        verify_archive(pathlib.Path(sys.argv[2]))
    elif mode == "directory":
        verify_directory(pathlib.Path(sys.argv[2]))
    else:
        raise SystemExit(f"Unknown mode: {mode}")
