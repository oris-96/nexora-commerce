package nexora.container_test

import data.nexora.container
import rego.v1

expected := {"service": "payment-service", "image_id": sprintf("sha256:%064d", [1])}
high := {"PkgName": "lib", "InstalledVersion": "1", "VulnerabilityID": "TEST-1", "Severity": "HIGH"}

scan(findings) := {
	"SchemaVersion": 2, "ArtifactType": "container_image",
	"ArtifactName": "nexora-payment-service:test", "Metadata": {"ImageID": expected.image_id},
	"Results": [
		{"Class": "os-pkgs", "Type": "debian", "Target": "base", "Vulnerabilities": findings},
		{"Class": "lang-pkgs", "Type": "node-pkg", "Target": "Node.js"},
	],
}

approved := {
	"service": "payment-service", "vulnerability_id": "TEST-1", "package": "lib",
	"installed_version": "1", "owner": "team", "approver": "reviewer", "justification": "synthetic",
	"compensating_controls": ["isolated"], "approved_at": "2026-01-01T00:00:00Z", "expires_at": "2026-01-10T00:00:00Z",
}

test_clean if container.allow with input as scan([]) with data.expected as expected
test_low_medium if {
	container.allow with input as scan([object.union(high, {"Severity": "LOW"}), object.union(high, {"Severity": "MEDIUM"})]) with data.expected as expected
}

test_prohibited if {
	every severity in ["HIGH", "CRITICAL", "UNKNOWN", "BOGUS"] {
		not container.allow with input as scan([object.union(high, {"Severity": severity})]) with data.expected as expected
	}
}

test_missing_evidence if {
	every report in [null, {}, object.union(scan([]), {"Results": []})] {
		not container.allow with input as report with data.expected as expected
	}
}

test_invalid_entries if {
	every items in [null, {}, [{}], [{"Severity": "LOW"}], [object.union(high, {"FixedVersion": false})]] {
		not container.allow with input as scan(items) with data.expected as expected
	}
}

test_required_language_scan if {
	not container.allow with input as object.union(scan([]), {"Results": [scan([]).Results[0]]}) with data.expected as expected
}

test_wrong_image if {
	not container.allow with input as object.union(scan([]), {"Metadata": {"ImageID": "other"}}) with data.expected as expected
}

test_invalid_service if {
	every name in ["order-service", "other"] {
		not container.allow with input as scan([]) with data.expected as object.union(expected, {"service": name})
	}
}

test_missing_expected_defaults_deny if not container.allow with input as scan([])

# Synthetic policy data and clock are scoped to tests only.
excepted(v, record) if {
	container.allow with input as scan([v]) with data.expected as expected
		with data.governance as {"approvers": ["reviewer"], "exceptions": [record]}
		with time.now_ns as 1767312000000000000
}

test_narrow_exception if {
	excepted(high, approved)
	not excepted(object.union(high, {"InstalledVersion": "2"}), approved)
}

test_expired if not excepted(high, object.union(approved, {"expires_at": "2026-01-02T00:00:00Z"}))
test_unauthorized if not excepted(high, object.union(approved, {"approver": "other"}))
test_fixable if not excepted(object.union(high, {"FixedVersion": "2"}), approved)
test_duration if not excepted(high, object.union(approved, {"expires_at": "2026-03-01T00:00:00Z"}))
test_unknown_never_excepted if not excepted(object.union(high, {"Severity": "UNKNOWN"}), approved)

test_os_coverage_required if {
	not container.allow with input as object.union(scan([]), {"Results": [scan([]).Results[1]]}) with data.expected as expected
}

test_invalid_approval_data if {
	every change in [{"owner": ""}, {"owner": "reviewer"}, {"compensating_controls": []}, {"justification": ""}, {"approved_at": "2026-01-03T00:00:00Z"}] {
		not excepted(high, object.union(approved, change))
	}
}

test_missing_governance_denies if {
	not container.allow with input as scan([]) with data.expected as expected with data.governance as {}
}
