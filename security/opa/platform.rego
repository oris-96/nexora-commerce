package nexora.platform

import rego.v1

# Third-party runtime coverage differs from the Nexora application images.
# The publication workflow separately verifies upstream signatures and SBOMs.
default allow := false

profile := {
	"openpolicyagent/gatekeeper": {"debian", "gobinary"},
	"openpolicyagent/gatekeeper-crds": {"gobinary"},
	"curlimages/curl": {"alpine"},
	"cgr.dev/chainguard/curl": {"wolfi"},
	"cgr.dev/chainguard/kubectl": {"wolfi"},
	"ghcr.io/sigstore/policy-controller/policy-controller": {"wolfi", "gobinary"},
}

nonempty(x) if {
	is_string(x)
	trim_space(x) != ""
}

compatible(repo) if repo != "cgr.dev/chainguard/kubectl"

compatible("cgr.dev/chainguard/kubectl") if {
	some result in input.Results
	some pkg in result.Packages
	regex.match("^kubectl-1[.](35|36|37)$", pkg.Name)
	regex.match("^1[.](35|36|37)[.]", pkg.Version)
}

covered(result) if {
	result.Class == "os-pkgs"
	result.Type == input.Metadata.OS.Family
	not input.Metadata.OS.EOSL
}

covered(result) if {
	result.Class == "lang-pkgs"
	result.Type == "gobinary"
	some pkg in result.Packages
	pkg.Name == "stdlib"
}

allow if {
	input.ArtifactType == "container_image"
	input.SchemaVersion == 2
	input.ArtifactName == data.expected.source
	parts := split(trim_prefix(input.ArtifactName, "docker.io/"), "@")
	count(parts) == 2
	repo := split(parts[0], ":")[0]
	regex.match("^sha256:[a-f0-9]{64}$", parts[1])
	sprintf("%s@%s", [repo, parts[1]]) in input.Metadata.RepoDigests
	regex.match("^sha256:[a-f0-9]{64}$", input.Metadata.ImageID)
	input.Metadata.ImageConfig.os == "linux"
	input.Metadata.ImageConfig.architecture == "amd64"
	is_array(input.Results)
	{r.Type | some r in input.Results} == profile[repo]
	compatible(repo)
	every result in input.Results {
		covered(result)
		nonempty(result.Target)
		is_array(result.Packages)
		count(result.Packages) > 0
		every pkg in result.Packages {
			nonempty(pkg.Name)
			nonempty(pkg.Version)
		}
		findings := object.get(result, "Vulnerabilities", [])
		is_array(findings)
		every v in findings {
			nonempty(v.VulnerabilityID)
			nonempty(v.PkgName)
			nonempty(v.InstalledVersion)
			v.Severity in {"LOW", "MEDIUM"}
		}
	}
}
