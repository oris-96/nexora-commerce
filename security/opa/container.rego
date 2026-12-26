package nexora.container

import rego.v1

default allow := false

coverage := {
	"payment-service": "node-pkg",
	"order-service": "node-pkg",
	"reconciliation-worker": "python-pkg",
	"security-validation": "os-only",
}

nonempty(s) if {
	is_string(s)
	trim_space(s) != ""
}

covered(service) if coverage[service] == "os-only"

covered(service) if {
	some result in input.Results
	result.Class == "lang-pkgs"
	result.Type == coverage[service]
}

allow if {
	service := data.expected.service
	covered(service)
	regex.match("^sha256:[0-9a-f]{64}$", data.expected.image_id)
	input.Metadata.ImageID == data.expected.image_id
	input.ArtifactType == "container_image"
	startswith(input.ArtifactName, sprintf("nexora-%s:", [service]))
	input.SchemaVersion == 2
	is_array(input.Results)
	some os in input.Results
	os.Class == "os-pkgs"
	is_array(data.governance.exceptions)
	every exception in data.governance.exceptions {
		authorized(exception)
	}
	every result in input.Results {
		result.Class in {"os-pkgs", "lang-pkgs"}
		nonempty(result.Type)
		nonempty(result.Target)
		findings := object.get(result, "Vulnerabilities", [])
		is_array(findings)
		every v in findings {
			nonempty(v.PkgName)
			nonempty(v.InstalledVersion)
			nonempty(v.VulnerabilityID)
			is_string(object.get(v, "FixedVersion", ""))
			permitted(v, service)
		}
	}
}

permitted(v, _) if v.Severity in {"LOW", "MEDIUM"}

permitted(v, service) if {
	v.Severity in {"HIGH", "CRITICAL"}
	object.get(v, "FixedVersion", "") == ""
	some e in data.governance.exceptions
	e.service == service
	e.vulnerability_id == v.VulnerabilityID
	e.package == v.PkgName
	e.installed_version == v.InstalledVersion
}

authorized(e) if {
	nonempty(coverage[e.service])
	every field in ["vulnerability_id", "package", "installed_version", "justification", "owner", "approver"] {
		nonempty(e[field])
	}
	e.approver in data.governance.approvers
	e.owner != e.approver
	is_array(e.compensating_controls)
	count(e.compensating_controls) > 0
	every control in e.compensating_controls {
		nonempty(control)
	}
	start := time.parse_rfc3339_ns(e.approved_at)
	end := time.parse_rfc3339_ns(e.expires_at)
	start <= time.now_ns()
	time.now_ns() < end
	end - start <= time.parse_duration_ns("720h")
}
