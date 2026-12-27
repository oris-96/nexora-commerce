package nexora.platform_test

import data.nexora.platform
import rego.v1

digest := "sha256:4e81f50fa1a896303eb0cf2727415302927ff59db7a2245beec281e0f6d7f192"
source := concat("", ["cgr.dev/chainguard/kubectl@", digest])
report := {
	"SchemaVersion": 2, "ArtifactType": "container_image", "ArtifactName": source,
	"Metadata": {"OS": {"Family": "wolfi"}, "ImageID": digest, "RepoDigests": [source], "ImageConfig": {"os": "linux", "architecture": "amd64"}},
	"Results": [{"Class": "os-pkgs", "Type": "wolfi", "Target": "kubectl-1.36", "Packages": [{"Name": "kubectl-1.36", "Version": "1.36.4-r0"}]}],
}

test_clean if platform.allow with input as report with data.expected as {"source": source}
test_wrong_source if not platform.allow with input as report with data.expected as {"source": "other"}
test_missing_coverage if not platform.allow with input as object.union(report, {"Results": []}) with data.expected as {"source": source}
test_prohibited if {
	every severity in ["HIGH", "CRITICAL", "UNKNOWN", ""] {
		result := object.union(report.Results[0], {"Vulnerabilities": [{"PkgName": "kubectl-1.36", "InstalledVersion": "1", "VulnerabilityID": "CVE-test", "Severity": severity}]})
		not platform.allow with input as object.union(report, {"Results": [result]}) with data.expected as {"source": source}
	}
}
