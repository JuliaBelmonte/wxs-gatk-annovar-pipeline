#!/usr/bin/env python3
"""Validate a cohort manifest TSV for the WXS GATK/ANNOVAR pipeline."""

from __future__ import annotations

import argparse
import csv
import sys
from collections import Counter
from pathlib import Path

EXPECTED_COLUMNS = ["group", "sample_id", "gvcf_path"]


def validate_manifest(manifest_path: Path, check_files: bool = False) -> list[str]:
    errors: list[str] = []

    if not manifest_path.exists():
        return [f"Manifest file not found: {manifest_path}"]

    with manifest_path.open("r", encoding="utf-8", newline="") as handle:
        reader = csv.reader(handle, delimiter="\t")
        rows = list(reader)

    if not rows:
        return ["Manifest file is empty."]

    header = rows[0]
    if header != EXPECTED_COLUMNS:
        return [
            f"Invalid header: {header}. Expected exact columns: {EXPECTED_COLUMNS}."
        ]

    seen_samples: set[str] = set()
    group_counts: Counter[str] = Counter()
    valid_rows = 0

    for line_num, row in enumerate(rows[1:], start=2):
        if not row or all(cell.strip() == "" for cell in row):
            errors.append(f"Line {line_num}: blank line is not allowed.")
            continue

        if len(row) != len(EXPECTED_COLUMNS):
            errors.append(
                f"Line {line_num}: expected {len(EXPECTED_COLUMNS)} columns, got {len(row)}."
            )
            continue

        group, sample_id, gvcf_path = [cell.strip() for cell in row]

        if not group:
            errors.append(f"Line {line_num}: 'group' cannot be empty.")
        if not sample_id:
            errors.append(f"Line {line_num}: 'sample_id' cannot be empty.")
        elif sample_id in seen_samples:
            errors.append(f"Line {line_num}: duplicate 'sample_id' '{sample_id}'.")
        else:
            seen_samples.add(sample_id)

        if not gvcf_path:
            errors.append(f"Line {line_num}: 'gvcf_path' cannot be empty.")
        elif not (gvcf_path.endswith(".g.vcf.gz") or gvcf_path.endswith(".vcf.gz")):
            errors.append(
                f"Line {line_num}: 'gvcf_path' should end with .g.vcf.gz or .vcf.gz ({gvcf_path})."
            )

        if check_files and gvcf_path:
            gvcf_file = Path(gvcf_path)
            tbi_file = Path(f"{gvcf_path}.tbi")
            if not gvcf_file.is_file():
                errors.append(f"Line {line_num}: missing GVCF file '{gvcf_file}'.")
            if not tbi_file.is_file():
                errors.append(f"Line {line_num}: missing TBI index '{tbi_file}'.")

        if group:
            group_counts[group] += 1
        valid_rows += 1

    if valid_rows == 0:
        errors.append("Manifest contains no sample rows.")
    elif not errors:
        summary = ", ".join(f"{grp}={cnt}" for grp, cnt in sorted(group_counts.items()))
        print(f"OK: {valid_rows} samples validated ({summary}).")

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Validate sample manifest TSV before running joint genotyping."
    )
    parser.add_argument(
        "manifest",
        nargs="?",
        default="config/samples.example.tsv",
        help="Path to TSV manifest (default: config/samples.example.tsv)",
    )
    parser.add_argument(
        "--check-files",
        action="store_true",
        help="Also verify that each GVCF and its .tbi index exist on disk.",
    )
    args = parser.parse_args()

    errors = validate_manifest(Path(args.manifest), check_files=args.check_files)
    if errors:
        print("Manifest validation failed:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    return 0

if __name__ == "__main__":
    sys.exit(main())
