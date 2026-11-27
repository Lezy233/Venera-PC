#!/usr/bin/env python3
"""Fail when a release payload carries application user data."""

import argparse
import sys
import zipfile
from pathlib import Path, PurePosixPath

FORBIDDEN_FILES = frozenset(
    {
        "appdata.json",
        "implicitData.json",
        "syncdata.json",
        "history.db",
        "favorites.db",
        "local.db",
        "cache.db",
        "cookie.db",
        "local_favorite.db",
        "logs.txt",
    }
)
FORBIDDEN_DIRECTORIES = frozenset(
    {"sources", "comic_source", "local", "window_placement"}
)


def is_violation(name: str, *, is_directory: bool) -> bool:
    return name in FORBIDDEN_FILES or (
        is_directory and name in FORBIDDEN_DIRECTORIES
    )


def scan_directory(root: Path) -> list[str]:
    violations = set()
    for path in root.rglob("*"):
        if is_violation(path.name, is_directory=path.is_dir()):
            violations.add(str(path))
    return sorted(violations)


def scan_zip(path: Path) -> list[str]:
    violations = set()
    with zipfile.ZipFile(path) as archive:
        for entry in archive.infolist():
            parts = PurePosixPath(entry.filename).parts
            if not parts:
                continue
            # An implicit directory still counts: entries may omit the
            # trailing slash that marks a directory record.
            if any(
                is_violation(part, is_directory=True) for part in parts[:-1]
            ) or is_violation(parts[-1], is_directory=entry.is_dir()):
                violations.add(f"{path}!{entry.filename}")
    return sorted(violations)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Scan release payloads for application user data.",
    )
    parser.add_argument("--app", type=Path, help="macOS .app bundle directory")
    parser.add_argument("--zip", type=Path, help="Windows portable zip")
    parser.add_argument("--dir", type=Path, help="Extracted AppImage directory")
    args = parser.parse_args(argv)

    if args.app is None and args.zip is None and args.dir is None:
        parser.error("one of --app, --zip or --dir is required")

    targets = [target for target in (args.app, args.zip, args.dir) if target]
    violations: list[str] = []
    for target in targets:
        if not target.exists():
            print(
                f"::error::release artifact does not exist: {target}",
                file=sys.stderr,
            )
            return 1
        if target == args.zip:
            violations.extend(scan_zip(target))
        elif target.is_dir():
            violations.extend(scan_directory(target))
        else:
            print(
                f"::error::--dir and --app require a directory: {target}",
                file=sys.stderr,
            )
            return 1

    if violations:
        for violation in sorted(set(violations)):
            print(f"::error::user data in release artifact: {violation}")
        return 1

    print(
        "release artifacts clean: "
        + ", ".join(str(target) for target in targets)
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
