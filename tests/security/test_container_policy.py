import copy
import importlib.util
import unittest

from datetime import datetime, timedelta, timezone
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]

SCRIPT = ROOT / "security/scripts/evaluate-container-policy.py"

spec = importlib.util.spec_from_file_location(
    "container_policy",
    SCRIPT,
)

engine = importlib.util.module_from_spec(spec)
spec.loader.exec_module(engine)


class ContainerPolicyTests(unittest.TestCase):

    def setUp(self):
        self.policy = engine.load_json(
            ROOT / "security/policies/container-vulnerability-policy.json"
        )

        engine.validate_policy(self.policy)

        self.service = "payment-service"

        self.finding = {
            "VulnerabilityID": "CVE-TEST-0001",
            "PkgName": "test-package",
            "InstalledVersion": "1.0.0",
            "Severity": "HIGH",
            "FixedVersion": "",
        }

        today = datetime.now(timezone.utc).date()

        self.exception = {
            "id": "TEST-EX-001",
            "service": self.service,
            "vulnerability_id": "CVE-TEST-0001",
            "package": "test-package",
            "installed_version": "1.0.0",
            "justification": "Synthetic policy test",
            "compensating_controls": ["Synthetic control"],
            "approved_by": "Synthetic test reviewer",
            "approved_at": today.isoformat(),
            "expires_at": (
                today + timedelta(days=7)
            ).isoformat(),
        }

        self.report = {
            "SchemaVersion": 2,
            "ArtifactType": "container_image",
            "Metadata": {
                "ImageID": "sha256:test-image"
            },
            "Results": [
                {
                    "Target": "test-image",
                    "Class": "os-pkgs",
                    "Type": "debian",
                    "Vulnerabilities": [],
                }
            ],
        }

    def evaluate(self, findings, exceptions=None):
        validated = engine.validate_exceptions(
            {"exceptions": exceptions or []},
            self.policy,
        )

        return engine.evaluate(
            self.service,
            findings,
            self.policy,
            validated,
        )

    def test_clean_image_allowed(self):
        self.assertEqual(
            self.evaluate([])["decision"],
            "ALLOW",
        )

    def test_medium_finding_allowed(self):
        self.finding["Severity"] = "MEDIUM"

        self.assertEqual(
            self.evaluate([self.finding])["decision"],
            "ALLOW",
        )

    def test_unfixed_high_blocked(self):
        self.assertEqual(
            self.evaluate([self.finding])["decision"],
            "BLOCK",
        )

    def test_fixable_high_blocked(self):
        self.finding["FixedVersion"] = "1.0.1"

        self.assertEqual(
            self.evaluate([self.finding])["decision"],
            "BLOCK",
        )

    def test_fixable_critical_blocked(self):
        self.finding["Severity"] = "CRITICAL"
        self.finding["FixedVersion"] = "1.0.1"

        self.assertEqual(
            self.evaluate([self.finding])["decision"],
            "BLOCK",
        )

    def test_valid_exception_allowed(self):
        result = self.evaluate(
            [self.finding],
            [self.exception],
        )

        self.assertEqual(result["decision"], "ALLOW")
        self.assertEqual(result["summary"]["accepted"], 1)

    def test_expired_exception_blocked(self):
        today = datetime.now(timezone.utc).date()

        self.exception["approved_at"] = (
            today - timedelta(days=10)
        ).isoformat()

        self.exception["expires_at"] = (
            today - timedelta(days=1)
        ).isoformat()

        self.assertEqual(
            self.evaluate(
                [self.finding],
                [self.exception],
            )["decision"],
            "BLOCK",
        )

    def test_wrong_service_blocked(self):
        self.exception["service"] = "order-service"

        self.assertEqual(
            self.evaluate(
                [self.finding],
                [self.exception],
            )["decision"],
            "BLOCK",
        )

    def test_wrong_version_blocked(self):
        self.exception["installed_version"] = "2.0.0"

        self.assertEqual(
            self.evaluate(
                [self.finding],
                [self.exception],
            )["decision"],
            "BLOCK",
        )

    def test_fixable_finding_overrides_exception(self):
        self.finding["FixedVersion"] = "1.0.1"

        self.assertEqual(
            self.evaluate(
                [self.finding],
                [self.exception],
            )["decision"],
            "BLOCK",
        )

    def test_invalid_exception_duration(self):
        today = datetime.now(timezone.utc).date()

        self.exception["expires_at"] = (
            today + timedelta(days=90)
        ).isoformat()

        with self.assertRaises(ValueError):
            self.evaluate(
                [self.finding],
                [self.exception],
            )

    def test_unknown_severity_blocked(self):
        self.finding["Severity"] = "UNKNOWN"

        self.assertEqual(
            self.evaluate([self.finding])["decision"],
            "BLOCK",
        )

    def test_missing_results_rejected(self):
        report = copy.deepcopy(self.report)
        del report["Results"]

        with self.assertRaises(ValueError):
            engine.validate_report(
                report,
                "sha256:test-image",
            )

    def test_wrong_image_id_rejected(self):
        with self.assertRaises(ValueError):
            engine.validate_report(
                self.report,
                "sha256:different-image",
            )

    def test_clean_report_validated(self):
        self.assertEqual(
            engine.validate_report(
                self.report,
                "sha256:test-image",
            ),
            [],
        )

    def test_malformed_finding_rejected(self):
        report = copy.deepcopy(self.report)

        report["Results"][0]["Vulnerabilities"] = [
            {"Severity": "HIGH"}
        ]

        with self.assertRaises(ValueError):
            engine.validate_report(
                report,
                "sha256:test-image",
            )

    def test_duplicate_exception_rejected(self):
        with self.assertRaises(ValueError):
            self.evaluate(
                [self.finding],
                [self.exception, self.exception],
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)