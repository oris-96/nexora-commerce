#!/usr/bin/env python3

import argparse
import json
import sys

from datetime import date, datetime, timezone
from pathlib import Path


def load_json(path):
    with Path(path).open(encoding="utf-8") as file:
        data = json.load(file)

    if not isinstance(data, dict):
        raise ValueError(f"Invalid JSON object: {path}")

    return data


def require_string(obj, key):
    value = obj.get(key)

    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"Missing or invalid field: {key}")

    return value


def validate_policy(policy):
    if not isinstance(policy.get("blocked_severities"), list):
        raise ValueError("Invalid blocked_severities")

    if not {"HIGH", "CRITICAL"}.issubset(
        policy["blocked_severities"]
    ):
        raise ValueError("HIGH and CRITICAL must be governed")

    if not isinstance(policy.get("approved_services"), list):
        raise ValueError("Invalid approved_services")

    config = policy["exceptions"]

    if type(config["enabled"]) is not bool:
        raise ValueError("Invalid exception configuration")

    if config["allow_fixable_vulnerabilities"] is not False:
        raise ValueError("Fixable exceptions are prohibited")

    if (
        type(config["max_duration_days"]) is not int
        or not 1 <= config["max_duration_days"] <= 30
    ):
        raise ValueError("Invalid maximum exception duration")


def validate_report(report, expected_image_id):
    if report.get("SchemaVersion") != 2:
        raise ValueError("Unsupported Trivy report schema")

    if report.get("ArtifactType") != "container_image":
        raise ValueError("Report is not a container image scan")

    metadata = report.get("Metadata")

    if not isinstance(metadata, dict):
        raise ValueError("Missing image metadata")

    if metadata.get("ImageID") != expected_image_id:
        raise ValueError("Scan report does not match expected image")

    results = report.get("Results")

    if not isinstance(results, list) or not results:
        raise ValueError("Missing or empty scan results")

    if not any(
        isinstance(result, dict)
        and result.get("Class") == "os-pkgs"
        for result in results
    ):
        raise ValueError("Expected operating system scan is missing")

    vulnerabilities = []

    for result in results:
        if not isinstance(result, dict):
            raise ValueError("Invalid scan result")

        require_string(result, "Target")
        require_string(result, "Type")

        findings = result.get("Vulnerabilities")

        # Trivy may omit this field when no findings exist.
        if findings is None:
            findings = []

        if not isinstance(findings, list):
            raise ValueError("Invalid vulnerability collection")

        for finding in findings:
            if not isinstance(finding, dict):
                raise ValueError("Invalid vulnerability finding")

            for field in (
                "VulnerabilityID",
                "PkgName",
                "InstalledVersion",
                "Severity",
            ):
                require_string(finding, field)

            if finding["Severity"] not in {
                "UNKNOWN",
                "LOW",
                "MEDIUM",
                "HIGH",
                "CRITICAL",
            }:
                raise ValueError("Unrecognized severity")

            fixed_version = finding.get("FixedVersion", "")

            if not isinstance(fixed_version, str):
                raise ValueError("Invalid fixed version")

            vulnerabilities.append(finding)

    return vulnerabilities


def validate_exceptions(registry, policy):
    exceptions = registry.get("exceptions")

    if not isinstance(exceptions, list):
        raise ValueError("Invalid exception registry")

    seen_ids = set()
    seen_scopes = set()

    for exception in exceptions:
        if not isinstance(exception, dict):
            raise ValueError("Invalid exception")

        for field in (
            "id",
            "service",
            "vulnerability_id",
            "package",
            "installed_version",
            "justification",
            "approved_by",
            "approved_at",
            "expires_at",
        ):
            require_string(exception, field)

        if exception["service"] not in policy["approved_services"]:
            raise ValueError("Exception references unknown service")

        controls = exception.get("compensating_controls")

        if (
            not isinstance(controls, list)
            or not controls
            or not all(
                isinstance(control, str) and control.strip()
                for control in controls
            )
        ):
            raise ValueError("Missing compensating controls")

        approved = date.fromisoformat(exception["approved_at"])
        expires = date.fromisoformat(exception["expires_at"])

        duration = (expires - approved).days

        if not 1 <= duration <= policy["exceptions"]["max_duration_days"]:
            raise ValueError("Invalid exception duration")

        scope = (
            exception["service"],
            exception["vulnerability_id"],
            exception["package"],
            exception["installed_version"],
        )

        if exception["id"] in seen_ids or scope in seen_scopes:
            raise ValueError("Duplicate exception")

        seen_ids.add(exception["id"])
        seen_scopes.add(scope)

    return exceptions


def find_exception(service, finding, exceptions, today):
    for exception in exceptions:
        matches = (
            exception["service"] == service
            and exception["vulnerability_id"]
            == finding["VulnerabilityID"]
            and exception["package"] == finding["PkgName"]
            and exception["installed_version"]
            == finding["InstalledVersion"]
        )

        if not matches:
            continue

        approved = date.fromisoformat(exception["approved_at"])
        expires = date.fromisoformat(exception["expires_at"])

        if approved <= today < expires:
            return exception

    return None


def evaluate(service, findings, policy, exceptions):
    today = datetime.now(timezone.utc).date()

    blocked = []
    accepted = []
    informational = []

    for finding in findings:
        record = {
            "vulnerability_id": finding["VulnerabilityID"],
            "package": finding["PkgName"],
            "installed_version": finding["InstalledVersion"],
            "severity": finding["Severity"],
            "fixed_version": finding.get("FixedVersion", ""),
        }

        if finding["Severity"] == "UNKNOWN":
            record["reason"] = "Unknown severity requires assessment"
            blocked.append(record)
            continue

        if finding["Severity"] not in policy["blocked_severities"]:
            informational.append(record)
            continue

        fix_available = bool(
            finding.get("FixedVersion", "").strip()
        )

        if fix_available:
            record["reason"] = "Remediation available"
            blocked.append(record)
            continue

        exception = None

        if policy["exceptions"]["enabled"]:
            exception = find_exception(
                service,
                finding,
                exceptions,
                today,
            )

        if exception:
            record["exception_id"] = exception["id"]
            record["expires_at"] = exception["expires_at"]
            accepted.append(record)
        else:
            record["reason"] = "No valid approved exception"
            blocked.append(record)

    return {
        "policy_id": policy["policy_id"],
        "policy_version": policy["version"],
        "service": service,
        "evaluated_at": datetime.now(timezone.utc).isoformat(),
        "decision": "BLOCK" if blocked else "ALLOW",
        "summary": {
            "total_findings": len(findings),
            "blocked": len(blocked),
            "accepted": len(accepted),
            "informational": len(informational),
        },
        "blocked_findings": blocked,
        "accepted_findings": accepted,
    }


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--service", required=True)
    parser.add_argument("--report", required=True)
    parser.add_argument("--expected-image-id", required=True)
    parser.add_argument("--policy", required=True)
    parser.add_argument("--exceptions", required=True)
    parser.add_argument("--output", required=True)

    args = parser.parse_args()

    try:
        policy = load_json(args.policy)
        validate_policy(policy)

        if args.service not in policy["approved_services"]:
            raise ValueError("Service is not approved")

        report = load_json(args.report)
        registry = load_json(args.exceptions)

        findings = validate_report(
            report,
            args.expected_image_id,
        )

        exceptions = validate_exceptions(registry, policy)

        decision = evaluate(
            args.service,
            findings,
            policy,
            exceptions,
        )

        decision["image_id"] = args.expected_image_id

        exit_code = 1 if decision["decision"] == "BLOCK" else 0

    except (OSError, ValueError, KeyError, TypeError) as error:
        decision = {
            "service": args.service,
            "decision": "ERROR",
            "reason": str(error),
        }

        exit_code = 2

    try:
        output = Path(args.output)
        output.parent.mkdir(parents=True, exist_ok=True)

        output.write_text(
            json.dumps(decision, indent=2) + "\n",
            encoding="utf-8",
        )

    except OSError as error:
        print(f"Unable to write decision: {error}", file=sys.stderr)
        return 2

    print(json.dumps(decision, indent=2))

    return exit_code


if __name__ == "__main__":
    sys.exit(main())