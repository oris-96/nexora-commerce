# Private admission rollout — blocked

KSEC-101D replaces the proposal in #22. Nothing here authorizes installation,
mirroring, business workloads or changes to running Pods. OPA remains mandatory
in CI. Native admission checks effective Pod fields after defaulting, including
requests defaulted from limits. Parent objects may persist even when their Pods
are refused. There is no retroactive audit. Ephemeral containers are denied
outright, including through the debug subresource. The only permitted Pod
image is the signed validation fixture in nexora-validation. CEL checks the
literal reference. Only Sigstore can check the actual signature at admission.

## Review and local regression

Use a disposable Kubernetes 1.36 cluster. Confirm the context before writing.
Apply admission.yaml before namespaces.yaml. Wait for policy status to observe
the generation without expression warnings. Apply deployer.yaml only in the
sandbox for permission tests. Run kubectl create --dry-run=server -f against
each Pod in tests. Only signed.yaml should pass. Repeat with a copy of its
container named check under spec.initContainers. Reject a changed digest,
missing resources, UID zero or writable root in that container. Confirm the
writable fixture is outside policy scope in default. Reserve unsigned-deployment
and wrong-signer-policy for isolated webhook tests. A digest denial alone
cannot demonstrate cryptographic verification.

The validation-only RoleBinding references a reserved service account. Keep
it unapplied on EKS until approved. No business binding. Before granting access,
audit EKS access entries, all group grants, RoleBindings and ClusterRoleBindings
with effective kubectl auth can-i impersonation including actual groups.
RBAC is additive. Reject any namespace label, policy, binding, allowlist,
webhook, trust material, RBAC, impersonation or token issuance privileges.
Restrict service account creation and privileged service accounts in these
namespaces. The allowlist lives exclusively in the cluster policy.
No workload writers during bootstrap, policy changes or recovery.

## Supply chain

Renovate tracks upstream/Chart.yaml and upstream/values.yaml for review only.
Never install from that inventory. Recheck chart integrity, every rendered
image and hook, upstream signatures, AMD64 digest, Trivy package coverage,
CycloneDX and data.nexora.platform.allow before promoting private pins.
No mirror workflow is enabled. The bootstrap mirror trust defaults to deny.
The KSEC-101C controller v0.15.1 scan had 61 HIGH, 2 CRITICAL and 1 UNKNOWN.
The cleanup image contains kubectl 1.38 outside the 1.36 server skew range.
Both remain blocked. Repeat qualification with fresh intelligence.

## Offline trust


The trust directory contains public immutable ConfigMaps for TUF root 16,
timestamp 873, snapshot 166 and targets 14. Timestamp expires
**2027-01-03 13:19:49 UTC**. Refresh before approval and well before each
expiry. Never rely on expiry instantly evicting cached verification material.
Freeze new promotions if refresh or freshness checks fail.

Use an isolated connected staging host with the pinned Cosign TUF client
and its trusted bootstrap. Advance from previously trusted metadata,
verify root rotation, versions, expiry and signatures. Retain the complete
signed metadata and all 11 targets for this snapshot. Verify each target
against targets.json. Preserve consistent snapshot names N.snapshot.json,
N.targets.json, timestamp.json, root.json and HASH.target-name under targets.
Generate two new versioned ConfigMaps with kubectl create configmap
--from-file and --dry-run=client -o yaml, set immutable true, and update
both Helm references together. Review the diffs and test a cold startup
and admission before rollout. Keep a still-valid previous snapshot.
The file mirror initializes the native TUF client without public network
access. The separate TrustRoot reconciler in v0.15.1 rejected the current
Ed25519 Rekor key. Do not remove that key or edit signed metadata.

## Private EKS sequence after separate approvals

1. Replan both stacks. Review the exact IAM and network changes, then obtain
   separate infrastructure and image distribution approvals. Verify private
   ECR API and DKR, S3 layer access, EKS Auth, Pod Identity session tags,
   control-plane SG to TCP 8443 and no public fallback. Verify mirrored
   digests and valid trust material before proceeding.
2. From an approved private admin session verify account, cluster ARN,
   version, API discovery, vacant protected namespaces and authorization.
   Apply admission.yaml, verify binding and policy status, then namespaces.yaml.
   Repeat the native dry runs before granting any access.
3. Create cosign-system, apply trust/ and render the reviewed Sigstore
   policy-controller chart (baseline 0.10.8) using helm/sigstore.yaml.
   Verify every image, scope and failurePolicy before Helm installation.
   Install with the same reviewed values in cosign-system. Verify readiness,
   apply sigstore/release.yaml and patch the policy.sigstore.dev mutating
   webhook using --type=json and --patch-file sigstore/require-explicit-digests.patch.yaml
   to preserve submitted references. Recheck after every upgrade.
   Confirm validating hooks remain Fail and match both protected namespaces.
4. Verify cold offline startup, certificate chain, exact workflow SAN and
   issuer, transparency evidence and ECR bundle retrieval. In an isolated
   test environment exercise wrong signer, unsigned image and unavailable
   evidence including webhook outage. Require explicit webhook denials.
   Repeat native tests and validate ephemeral UPDATE on a disposable fixture
   under separate authorization. GitHub provenance and SBOM verification
   stay mandatory outside the cluster. No automatic application promotion.
5. On failure freeze writers, keep business denial, restore the last verified
   policy and valid trust pair, and repeat negative tests. Do not switch to
   Ignore, remove labels or uninstall enforcement while access is possible.
