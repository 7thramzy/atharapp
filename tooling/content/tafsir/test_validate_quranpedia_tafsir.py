import gzip
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(
    0,
    str(Path(__file__).resolve().parents[3] / "tooling" / "content" / "tafsir"),
)

import validate_quranpedia_tafsir as validator


BOOK_ID = 272
DUMP_VERSION = "2026-12-01"


def complete_payload():
    content = [
        {
            "text": f"شرح تجريبي للسورة {surah}",
            "part": 1,
            "page": 1,
            "ayahs": f"{surah}:1-{count}",
        }
        for surah, count in enumerate(validator.AYAH_COUNTS, start=1)
    ]
    return {
        "license": {"version": DUMP_VERSION},
        "book": {"id": BOOK_ID, "name": "تفسير اختباري"},
        "content": content,
    }


class QuranpediaTafsirValidatorTests(unittest.TestCase):
    def test_canonical_hafs_coordinate_count_is_6236(self):
        self.assertEqual(len(validator.AYAH_COUNTS), 114)
        self.assertEqual(sum(validator.AYAH_COUNTS), 6236)

    def test_expands_single_references_and_ranges(self):
        self.assertEqual(
            validator.expand_ayah_references("1:1-1:3,2:1-2:2,114:6"),
            [(1, 1), (1, 2), (1, 3), (2, 1), (2, 2), (114, 6)],
        )

    def test_expands_a_range_crossing_a_surah_boundary(self):
        self.assertEqual(
            validator.expand_ayah_references("1:7-2:2"),
            [(1, 7), (2, 1), (2, 2)],
        )

    def test_rejects_malformed_out_of_range_and_reversed_references(self):
        for value in ("1", "1:0", "115:1", "1:1-1:0", "2:1-1:7", "x:y"):
            with self.subTest(value=value):
                with self.assertRaises(ValueError):
                    validator.expand_ayah_references(value)

    def test_complete_dataset_passes_with_all_6236_ayahs_covered(self):
        report = validator.validate_payload(
            complete_payload(),
            book_id=BOOK_ID,
            dump_version=DUMP_VERSION,
        )
        self.assertTrue(report.passed, report)
        self.assertEqual(report.covered_ayahs, 6236)
        self.assertEqual(report.content_segments, 114)
        self.assertEqual(report.missing_references, [])

    def test_missing_ayahs_are_reported_and_fail_strict_validation(self):
        payload = complete_payload()
        payload["content"].pop()
        report = validator.validate_payload(
            payload,
            book_id=BOOK_ID,
            dump_version=DUMP_VERSION,
        )
        self.assertFalse(report.passed)
        self.assertEqual(report.covered_ayahs, 6230)
        self.assertEqual(
            report.missing_references,
            [f"114:{ayah}" for ayah in range(1, 7)],
        )

    def test_overlapping_ranges_are_reported_as_duplicates(self):
        payload = complete_payload()
        payload["content"].append(
            {"text": "تكرار", "ayahs": "1:1-1:2"}
        )
        report = validator.validate_payload(
            payload,
            book_id=BOOK_ID,
            dump_version=DUMP_VERSION,
        )
        self.assertFalse(report.passed)
        self.assertEqual(report.duplicate_references, ["1:1", "1:2"])

    def test_empty_text_is_not_counted_as_valid_coverage(self):
        payload = complete_payload()
        payload["content"][0]["text"] = "   "
        report = validator.validate_payload(
            payload,
            book_id=BOOK_ID,
            dump_version=DUMP_VERSION,
        )
        self.assertFalse(report.passed)
        self.assertEqual(
            report.empty_text_references,
            [f"1:{ayah}" for ayah in range(1, 8)],
        )

    def test_wrong_book_id_and_dump_version_fail(self):
        payload = complete_payload()
        payload["book"]["id"] = 2012
        wrong_book = validator.validate_payload(
            payload,
            book_id=BOOK_ID,
            dump_version=DUMP_VERSION,
        )
        self.assertFalse(wrong_book.passed)
        self.assertIn("book ID mismatch", wrong_book.errors[0])

        payload = complete_payload()
        payload["license"]["version"] = "2026-11-30"
        wrong_version = validator.validate_payload(
            payload,
            book_id=BOOK_ID,
            dump_version=DUMP_VERSION,
        )
        self.assertFalse(wrong_version.passed)
        self.assertIn("license.version mismatch", wrong_version.errors[0])

    def test_file_sha256_and_gzip_are_verified(self):
        payload_bytes = json.dumps(
            complete_payload(), ensure_ascii=False
        ).encode("utf-8")
        compressed = gzip.compress(payload_bytes)
        with tempfile.TemporaryDirectory() as directory:
            file_path = Path(directory) / "tafsir-book-272.json.gz"
            file_path.write_bytes(compressed)
            digest = hashlib.sha256(compressed).hexdigest()

            report = validator.validate_file(
                file_path,
                book_id=BOOK_ID,
                dump_version=DUMP_VERSION,
                expected_sha256=digest,
            )
            self.assertTrue(report.passed, report)
            self.assertEqual(report.sha256, digest)

            wrong_hash = validator.validate_file(
                file_path,
                book_id=BOOK_ID,
                dump_version=DUMP_VERSION,
                expected_sha256="0" * 64,
            )
            self.assertFalse(wrong_hash.passed)
            self.assertIn("SHA-256 mismatch", wrong_hash.errors[0])

            file_path.write_bytes(b"not a gzip archive")
            corrupt = validator.validate_file(
                file_path,
                book_id=BOOK_ID,
                dump_version=DUMP_VERSION,
                expected_sha256=hashlib.sha256(
                    b"not a gzip archive"
                ).hexdigest(),
            )
            self.assertFalse(corrupt.passed)
            self.assertIn("invalid gzip/JSON", corrupt.errors[0])


if __name__ == "__main__":
    unittest.main()
