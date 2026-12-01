#!/usr/bin/env python3
"""Validate an official Quranpedia per-book tafsir dump.

This tool is intentionally strict: it verifies the compressed artifact hash,
the pinned dump version, book identity, and all 6,236 canonical Hafs references.
It does not fetch data or call the live API.
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import re
import sys
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any

# Standard Hafs/Madinah ayah counts, indexed by surah number - 1.
AYAH_COUNTS = (
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99,
    128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 93, 88, 69, 60, 34, 30,
    73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18,
    45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12,
    30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36,
    25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8,
    3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
)
TOTAL_AYAHS = sum(AYAH_COUNTS)
PREFIX = [0]
for count in AYAH_COUNTS:
    PREFIX.append(PREFIX[-1] + count)

REFERENCE_RE = re.compile(
    r"^(?P<start_surah>\d{1,3}):(?P<start_ayah>\d{1,3})"
    r"(?:-(?:(?P<end_surah>\d{1,3}):)?(?P<end_ayah>\d{1,3}))?$"
)


@dataclass
class ValidationReport:
    book_id: int
    dump_version: str
    expected_ayahs: int = TOTAL_AYAHS
    covered_ayahs: int = 0
    missing_references: list[str] | None = None
    duplicate_references: list[str] | None = None
    empty_text_references: list[str] | None = None
    invalid_references: list[str] | None = None
    content_segments: int = 0
    compressed_bytes: int = 0
    sha256: str = ""
    errors: list[str] | None = None

    @property
    def passed(self) -> bool:
        return not any(
            (
                self.errors,
                self.missing_references,
                self.duplicate_references,
                self.empty_text_references,
                self.invalid_references,
            )
        )


def _as_int(value: Any) -> int | None:
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, str) and value.isdigit():
        return int(value)
    return None


def _to_global_index(surah: int, ayah: int) -> int:
    if surah < 1 or surah > len(AYAH_COUNTS):
        raise ValueError(f"surah number out of range: {surah}")
    if ayah < 1 or ayah > AYAH_COUNTS[surah - 1]:
        raise ValueError(f"ayah number out of range: {surah}:{ayah}")
    return PREFIX[surah - 1] + ayah - 1


def _from_global_index(index: int) -> tuple[int, int]:
    if index < 0 or index >= TOTAL_AYAHS:
        raise ValueError(f"global ayah index out of range: {index}")
    # There are only 114 surahs; a linear scan keeps this helper simple.
    for surah in range(1, len(PREFIX)):
        if index < PREFIX[surah]:
            return surah, index - PREFIX[surah - 1] + 1
    raise ValueError(f"global ayah index out of range: {index}")


def expand_ayah_references(value: str) -> list[tuple[int, int]]:
    """Expand Quranpedia 'ayahs' values such as 1:1,1:2-1:7."""
    if not isinstance(value, str) or not value.strip():
        raise ValueError("ayahs value must be a non-empty string")

    expanded: list[tuple[int, int]] = []
    for raw_part in value.split(","):
        part = raw_part.strip()
        match = REFERENCE_RE.fullmatch(part)
        if not match:
            raise ValueError(f"malformed ayah reference: {part!r}")

        start_surah = int(match.group("start_surah"))
        start_ayah = int(match.group("start_ayah"))
        end_surah_text = match.group("end_surah")
        end_ayah_text = match.group("end_ayah")
        start = _to_global_index(start_surah, start_ayah)

        if end_ayah_text is None:
            end = start
        else:
            end_surah = int(end_surah_text) if end_surah_text else start_surah
            end = _to_global_index(end_surah, int(end_ayah_text))

        if end < start:
            raise ValueError(f"reversed ayah range: {part!r}")
        expanded.extend(_from_global_index(index) for index in range(start, end + 1))

    return expanded


def _extract_book_responses(payload: Any, expected_book_id: int) -> list[dict[str, Any]]:
    if isinstance(payload, dict):
        responses = [payload]
    elif isinstance(payload, list):
        responses = payload
    else:
        raise ValueError("dump root must be a JSON object or array")

    normalized: list[dict[str, Any]] = []
    for index, response in enumerate(responses):
        if not isinstance(response, dict):
            raise ValueError(f"record {index} must be a JSON object")
        book = response.get("book")
        actual_id = _as_int(book.get("id")) if isinstance(book, dict) else None
        if actual_id != expected_book_id:
            raise ValueError(
                f"book ID mismatch in record {index}: "
                f"expected {expected_book_id}, got {actual_id}"
            )
        content = response.get("content")
        if not isinstance(content, list):
            raise ValueError(f"record {index} has no content array")
        normalized.append(response)

    if not normalized:
        raise ValueError("dump contains no book records")
    return normalized


def validate_payload(
    payload: Any,
    *,
    book_id: int,
    dump_version: str,
    compressed_bytes: int = 0,
    sha256: str = "",
) -> ValidationReport:
    report = ValidationReport(
        book_id=book_id,
        dump_version=dump_version,
        compressed_bytes=compressed_bytes,
        sha256=sha256,
        missing_references=[],
        duplicate_references=[],
        empty_text_references=[],
        invalid_references=[],
        errors=[],
    )

    if not isinstance(payload, (dict, list)):
        report.errors.append("dump root must be a JSON object or array")
        return report

    # The official per-file dump includes the licence object and its version.
    version_objects = []
    if isinstance(payload, dict):
        version_objects = [payload]
    elif isinstance(payload, list):
        version_objects = [item for item in payload if isinstance(item, dict)]
    for item in version_objects:
        license_data = item.get("license")
        actual_version = license_data.get("version") if isinstance(license_data, dict) else None
        if actual_version != dump_version:
            report.errors.append(
                f"dump license.version mismatch: expected {dump_version}, got {actual_version}"
            )
            break

    try:
        responses = _extract_book_responses(payload, book_id)
    except ValueError as error:
        report.errors.append(str(error))
        return report

    coverage: dict[tuple[int, int], int] = {}
    for response_index, response in enumerate(responses):
        content = response.get("content", [])
        for segment_index, segment in enumerate(content):
            report.content_segments += 1
            if not isinstance(segment, dict):
                report.invalid_references.append(
                    f"record[{response_index}].content[{segment_index}]: segment is not an object"
                )
                continue
            raw_refs = segment.get("ayahs")
            try:
                references = expand_ayah_references(raw_refs)
            except (TypeError, ValueError) as error:
                report.invalid_references.append(
                    f"record[{response_index}].content[{segment_index}]: {error}"
                )
                continue

            text = segment.get("text")
            text_is_empty = not isinstance(text, str) or not text.strip()
            for reference in references:
                coverage[reference] = coverage.get(reference, 0) + 1
                if text_is_empty:
                    report.empty_text_references.append(f"{reference[0]}:{reference[1]}")

    report.covered_ayahs = len(coverage)
    report.duplicate_references = [
        f"{surah}:{ayah}"
        for (surah, ayah), count in sorted(coverage.items())
        if count > 1
    ]
    report.missing_references = [
        f"{surah}:{ayah}"
        for index in range(TOTAL_AYAHS)
        if (surah := _from_global_index(index)) not in coverage
        for surah in [surah]
    ]
    # The comprehension above intentionally compares canonical coordinates;
    # normalize here for clarity and avoid accidentally omitting any source gaps.
    report.missing_references = [
        f"{surah}:{ayah}"
        for index in range(TOTAL_AYAHS)
        for surah, ayah in [_from_global_index(index)]
        if (surah, ayah) not in coverage
    ]
    return report


def validate_file(
    file_path: Path,
    *,
    book_id: int,
    dump_version: str,
    expected_sha256: str,
) -> ValidationReport:
    raw = file_path.read_bytes()
    actual_hash = hashlib.sha256(raw).hexdigest()
    if actual_hash.lower() != expected_sha256.lower():
        report = ValidationReport(
            book_id=book_id,
            dump_version=dump_version,
            compressed_bytes=len(raw),
            sha256=actual_hash,
            errors=[
                f"SHA-256 mismatch: expected {expected_sha256.lower()}, got {actual_hash}"
            ],
            missing_references=[],
            duplicate_references=[],
            empty_text_references=[],
            invalid_references=[],
        )
        return report

    try:
        decoded = gzip.decompress(raw)
        payload = json.loads(decoded.decode("utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        return ValidationReport(
            book_id=book_id,
            dump_version=dump_version,
            compressed_bytes=len(raw),
            sha256=actual_hash,
            errors=[f"invalid gzip/JSON payload: {error}"],
            missing_references=[],
            duplicate_references=[],
            empty_text_references=[],
            invalid_references=[],
        )

    return validate_payload(
        payload,
        book_id=book_id,
        dump_version=dump_version,
        compressed_bytes=len(raw),
        sha256=actual_hash,
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate a pinned Quranpedia tafsir gzip against all 6,236 Hafs ayahs."
    )
    parser.add_argument("--file", required=True, type=Path, help="Official tafsir-book-ID.json.gz")
    parser.add_argument("--book-id", required=True, type=int)
    parser.add_argument("--dump-version", required=True, help="Pinned version, e.g. 2026-12-01")
    parser.add_argument("--expected-sha256", required=True, help="SHA-256 from official manifest.json")
    args = parser.parse_args(argv)

    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.dump_version):
        parser.error("--dump-version must use YYYY-MM-DD")
    if not re.fullmatch(r"[a-fA-F0-9]{64}", args.expected_sha256):
        parser.error("--expected-sha256 must contain 64 hexadecimal characters")
    if sum(AYAH_COUNTS) != 6236 or len(AYAH_COUNTS) != 114:
        parser.error("internal canonical Hafs ayah-count table is invalid")

    report = validate_file(
        args.file,
        book_id=args.book_id,
        dump_version=args.dump_version,
        expected_sha256=args.expected_sha256,
    )
    print(json.dumps(asdict(report), ensure_ascii=False, indent=2))
    return 0 if report.passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
