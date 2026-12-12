#!/usr/bin/env python3
"""Merge localization/parts/*.csv into localization/strings.csv.

Each agent or feature keeps its own strings in localization/parts/<name>.csv with the same header as
strings.csv ("keys,he"). This tool appends every key that strings.csv does not have yet, in order:
first the existing rows of strings.csv (unchanged, same order), then the parts sorted by file name,
each in its own row order.

Rules:
  - The same key with the same text twice is fine (dropped silently).
  - The same key with different text is a conflict: nothing is written and the exit code is 1.
  - Keys must be UPPER_SNAKE (A-Z, 0-9, _), starting with a letter.
  - All files must have the same header row.

Usage:
  python3 tools/merge_strings.py            merge and write strings.csv
  python3 tools/merge_strings.py --dry-run  print what would be added, write nothing
  python3 tools/merge_strings.py --check    exit 1 if strings.csv is missing keys from the parts

Run "godot --headless --path . --import" afterwards so Godot rebuilds strings.he.translation.
Standard library only.
"""

import argparse
import csv
import io
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAIN_CSV = ROOT / "localization" / "strings.csv"
PARTS_DIR = ROOT / "localization" / "parts"
KEY_PATTERN = re.compile(r"^[A-Z][A-Z0-9_]*$")


class MergeError(Exception):
    pass


def read_csv(path: Path) -> tuple[list[str], list[list[str]]]:
    """Returns (header, rows). Rows that are completely empty are skipped."""
    text = path.read_text(encoding="utf-8-sig")
    reader = csv.reader(io.StringIO(text))
    rows = [row for row in reader if any(cell.strip() for cell in row)]
    if not rows:
        raise MergeError(f"{path}: file is empty (expected a header row like 'keys,he')")
    header = [cell.strip() for cell in rows[0]]
    if not header or header[0] != "keys":
        raise MergeError(f"{path}: first header cell must be 'keys', found {header[:1]}")
    body = rows[1:]
    for line_number, row in enumerate(body, start=2):
        if len(row) != len(header):
            raise MergeError(
                f"{path}:{line_number}: expected {len(header)} columns, found {len(row)} "
                "(put text that has a comma inside double quotes)"
            )
        key = row[0].strip()
        if not KEY_PATTERN.match(key):
            raise MergeError(f"{path}:{line_number}: key '{key}' is not UPPER_SNAKE")
        row[0] = key
    return header, body


def merge(main_path: Path, parts_dir: Path) -> tuple[list[str], list[list[str]], list[tuple[str, list[str]]]]:
    """Returns (header, merged rows, added rows as (source file, row))."""
    header, main_rows = read_csv(main_path)
    seen: dict[str, tuple[list[str], str]] = {}
    merged: list[list[str]] = []
    errors: list[str] = []

    for row in main_rows:
        key = row[0]
        if key in seen:
            if seen[key][0] != row:
                errors.append(f"{main_path.name}: key {key} appears twice with different text")
            continue
        seen[key] = (row, main_path.name)
        merged.append(row)

    added: list[tuple[str, list[str]]] = []
    part_files = sorted(parts_dir.glob("*.csv")) if parts_dir.is_dir() else []
    for part in part_files:
        part_header, part_rows = read_csv(part)
        if part_header != header:
            errors.append(f"{part.name}: header {part_header} differs from strings.csv header {header}")
            continue
        for row in part_rows:
            key = row[0]
            if key in seen:
                if seen[key][0] != row:
                    errors.append(
                        f"conflict for {key}: {seen[key][1]} has {seen[key][0][1:]} "
                        f"but {part.name} has {row[1:]}"
                    )
                continue
            seen[key] = (row, part.name)
            merged.append(row)
            added.append((part.name, row))

    if errors:
        raise MergeError("\n".join(errors))
    return header, merged, added


def write_csv(path: Path, header: list[str], rows: list[list[str]]) -> None:
    buffer = io.StringIO()
    writer = csv.writer(buffer, lineterminator="\n")
    writer.writerow(header)
    writer.writerows(rows)
    path.write_text(buffer.getvalue(), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dry-run", action="store_true", help="print what would be added, write nothing")
    parser.add_argument("--check", action="store_true", help="exit 1 if strings.csv is missing keys from parts")
    parser.add_argument("--main", type=Path, default=MAIN_CSV, help="path of strings.csv")
    parser.add_argument("--parts", type=Path, default=PARTS_DIR, help="folder of part CSV files")
    args = parser.parse_args()

    try:
        header, merged, added = merge(args.main, args.parts)
    except MergeError as error:
        print(f"merge_strings: FAILED\n{error}", file=sys.stderr)
        return 1

    for source, row in added:
        print(f"+ {row[0]}  (from {source})")
    if args.check:
        if added:
            print(f"merge_strings: {len(added)} key(s) missing from strings.csv - run tools/merge_strings.py")
            return 1
        print("merge_strings: strings.csv is up to date")
        return 0
    if args.dry_run:
        print(f"merge_strings: dry run, {len(added)} key(s) would be added")
        return 0
    if added:
        write_csv(args.main, header, merged)
    print(f"merge_strings: {len(added)} key(s) added, {len(merged)} key(s) in strings.csv")
    return 0


if __name__ == "__main__":
    sys.exit(main())
