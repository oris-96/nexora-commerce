# KSEC-101 private admission pilot

Local validation only, 2026-12-27. No EKS installation or mirror publication.
The private EKS API reports 1.36 and Pod Identity Agent installed. Local
kind v0.33.0 used Kubernetes 1.36.4. This demonstrates API and controller
interoperability on that patch, without claiming vendor certification or
live EKS connectivity.

## Decision and scope

The nine deny constraints use eight whitespace-normalized templates from
[Gatekeeper Library](https://github.com/open-policy-agent/gatekeeper-library/tree/ed70ef090927582c0814f568587f55d1ab2a1a53/library).
Sources are general/allowedreposv2, general/containerresources and the six
same-named pod-security-policy directories. See LICENSE.gatekeeper-library.
Protect Pods in nexora-validation and nexora-apps including ephemeral
container updates. The exact image allowlist covers regular, init and
ephemeral containers. CPU and memory requests and limits use library
semantics. Pod Security Admission restricted v1.36 adds hostPath, seccomp
and other baseline protections. Gatekeeper checks Pods at creation even
when a parent object is accepted. Sigstore also checks supported parents.
Only the fixture in nexora-validation may pass. The additional empty app
allowlist blocks all application Pods until approved app digests, IAM and
signature rules are reviewed. No system namespace is enrolled.

Sigstore validates the Cosign v3 in-toto signature bundle by its exact
predicate, certificate identity and issuer. The underlying bundle verifier
uses the full trusted root, including CT and Rekor keys. No TSA replacement,
ignore flags, keyless fallback or tag substitution. The controller's plain
signature path reported "bundle support for image signatures is not yet
implemented". Its native attestation path accepted the original signed
manifest and rejected a mismatched certificate. The Sigstore policy matches
the repository's digest references so even an unsigned digest is checked.
Gatekeeper independently pins the one authorized digest.

GitHub SLSA and CycloneDX bundles are separate from ECR's Cosign referrer.
Keep application-release.yml's native verification mandatory. Before
promoting any digest, verify both GitHub bundles against the raw ECR
manifest, exact approved main SHA, run attempt, signer, subject and original
SBOM as in DEVSEC-103. Require a successful release run. No Kubernetes
deployment pipeline or GitHub attestation fetcher is introduced here.
A signature alone does not establish the two GitHub predicates. Never add
a digest to the allowlist merely because it was pushed or signed.

## Private dependencies and approval blockers

* KSEC-101B bootstrap owns two roles, their dedicated managed policies
  and attachments. Each policy also bounds its role. The deployment role
  gains PassRole for the verifier ARN only to pods.eks.amazonaws.com and
  repository provisioning on five explicit mirror paths. Existing EKS
  association permissions cover the approved cluster. The service trust
  checks the cluster ARN, cosign-system and sigstore-verifier session tags.
  No dev CreateRole or PutRolePolicy grant. Rendering the existing protected
  ECR policy ARN directly keeps the anti-escalation deny list known at plan
  time. Bootstrap proposes six additions and two policy edits.
* Dev proposes 12 additions and two in-place updates. Five immutable KMS ECR
  repositories under nexora-commerce/admission and five lifecycle policies,
  the Pod Identity association and TCP 8443 from the EKS control-plane SG
  to workers. Both webhooks listen there. ECR API and DKR endpoint policies
  gain authentication and fixture reads for the verifier. No internet
  routes or new control-plane egress rules.
* Require private DNS, CoreDNS, EKS Auth, ECR API and DKR interface endpoints
  and regional S3 starport layer downloads via the existing gateway. The
  verifier uses the built-in Amazon keychain and AWS SDK v2 with Pod Identity
  for cosign-system/sigstore-verifier. Disable IMDS fallback. No credentials
  in Helm or pull secrets. Only GetAuthorizationToken requires Resource "*".
  BatchGetImage and GetDownloadUrlForLayer target security-validation only.
  Nodes pull controller images independently. Simulated node reads passed
  for the proposed Gatekeeper repository. Confirm node and verifier access
  through actual endpoints and that unrelated repository reads are denied.
* Planned-policy simulations allowed passing only the reader to Pod
  Identity and denied EC2 and the mirror role. Existing cluster lifecycle
  permissions remain broader than this one association. Restrict control
  of the service account and verify session tags on live rollout. Retain
  separation of duties between platform mirror and application publishing.

## Distribution is blocked for the full chart set

Original AMD64 Trivy 0.77.0 results with all severities and unfixed findings
included. Each scan produced a CycloneDX inventory. Platform OPA requires
digest identity, OS inventory for packaged images, Go standard library
inventory for Go binaries, nonempty coverage and zero HIGH, CRITICAL and
UNKNOWN findings. The scratch CRD image uses Go coverage. Wolfi kubectl
uses distro package coverage and must be within one minor of EKS 1.36.

| Original image | HIGH | CRITICAL | UNKNOWN | Disposition |
|---|---:|---:|---:|---|
| Gatekeeper 3.24.0 | 6 | 0 | 0 | Blocked |
| Gatekeeper CRDs 3.24.0 | 5 | 0 | 0 | Blocked |
| Curl 8.23.0 | 49 | 0 | 2 | Replaced in candidate values |
| Policy Controller 0.15.1 | 61 | 2 | 1 | Blocked |
| Kubectl 1.38 | 0 | 0 | 0 | Blocked by version skew |

The four unresolved references are candidate pins only. Do not deploy.
No Cosign or GitHub release signature was established for either Gatekeeper
index. BuildKit metadata alone is insufficient. Cosign verified the original
curl with the upstream release public key and verified the Sigstore and
Chainguard images against exact GitHub release identities. Recheck newer
signed releases with fresh scans. Official curl 8.24.0 still had 7 HIGH
and 2 UNKNOWN. Compatible Chainguard kubectl dev tags were unavailable.
The Sigstore cleanup hook needs /bin/sh. Preserve this during upgrades.

Only the signed Chainguard curl index and its verified Linux AMD64 child
are wired for promotion. The child passed Trivy, CycloneDX, OPA and a
network-isolated curl version check. The package is 8.24.0-r0 and the
binary reports 8.24.0-DEV. Confirm the complete hook before rollout.
helm/upstream-images.txt records original inputs. helm/qualified-curl.txt
records the replacement index and child. Other images require reviewed
pins and upstream verification changes before being added to the workflow.

Keep mirror trust disabled until platform-mirror-dev exists with main-only
deployment, required owner review and no bypass. Review a separate bootstrap
plan to enable trust and separately set PLATFORM_MIRROR_ENABLED only after
those protections are verified. The manual mirror input defaults off.
The protected workflow uses a 900-second session scoped to admission/curl.
Only the verified child can be copied, never a caller-supplied image or
unscanned sibling manifest. Verify ECR scan results before installation.
The application publishing role remains unchanged.

* Restrict writes to controller namespaces, webhooks, CRDs, policies,
  service accounts, bindings, namespace labels and trust maps to trusted
  administrators. Deny application users namespace creation, exemption
  labels (including webhooks.knative.dev/exclude and admission.gatekeeper.sh/ignore),
  and access to the verifier service account. Check existing RBAC before
  onboarding. Prevent workload imagePullSecrets from overriding verifier
  authentication. A privileged administrator or a deleted webhook remains
  outside failurePolicy protection.

## Governed offline roots

The daily platform-mirror workflow checks staged expiry with a 72-hour
threshold and compares targets and trust material against Cosign's fresh
TUF view. Route failures to the repository owner through Actions notifications.
Review the daily run and refresh through protected PR on change or warning.
The schedule does not request AWS credentials. Never auto-commit new trust.
Cosign initialization on 2026-12-27 returned byte-identical metadata and
all eleven targets. The original release bundle verified with this root.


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

## Installation order after separate approval

Stop until every chart image qualifies and private distribution is approved.
Use a trusted private admin runner. Keep tenant access frozen throughout.
Run from this directory with explicit approved kubeconfig. Inspect existing
cluster-scoped resources for ownership conflicts first. Fetch Gatekeeper
3.24.0 from open-policy-agent.github.io/gatekeeper/charts and policy-controller
0.10.8 from sigstore.github.io/helm-charts over HTTPS. Helm values override
the latter's default 0.13.1 controller with v0.15.1. Pin Helm 4.3.3.
Confirm capacity, distribute replicas and verify healthy webhook endpoints
and populated CA bundles. Apply templates and wait for their constraint
CRDs before constraints. Do not grant access until all checks succeed.

```sh
shasum -a 256 -c helm/SHA256SUMS
kubectl create namespace cosign-system
kubectl apply -f trust/
helm install gatekeeper ./gatekeeper-3.24.0.tgz -n gatekeeper-system --create-namespace -f helm/gatekeeper.yaml
kubectl apply -f templates/
kubectl wait --for=condition=Established --timeout=120s crd/k8sallowedreposv2.constraints.gatekeeper.sh
kubectl get constrainttemplates
kubectl apply -f constraints/
helm install policy-controller ./policy-controller-0.10.8.tgz -n cosign-system -f helm/sigstore.yaml
kubectl rollout status -n cosign-system deploy/policy-controller-webhook
kubectl apply -f sigstore/release.yaml
kubectl patch mutatingwebhookconfiguration policy.sigstore.dev --type=json --patch-file sigstore/require-explicit-digests.patch.yaml
kubectl get validatingwebhookconfiguration policy.sigstore.dev gatekeeper-validating-webhook-configuration -o yaml
kubectl apply -f namespaces.yaml
```

The mandatory patch prevents the tag resolver from silently converting a
mutable input before validation. The validating webhook remains Fail.
Recheck the patch after reconciliation and every upgrade. Helm 4 server-side
upgrade encountered ownership conflicts on the controller-managed namespace
selector. Client-side upgrade with --server-side=false worked locally.
Never force ownership or relax failure policy. Confirm all templates and
constraints report no errors, both selectors match, and the signed and
negative server dry runs match expectations before granting tenant access.

## Tests and rollback

Run gator v3.24.0 verify -v suite.yaml. All 20 cases passed. Run
kubectl create --dry-run=server -f tests/signed.yaml individually, then
each negative workload. Never apply the tests directory. Wrong-signer-policy
is an additional restrictive ClusterImagePolicy for isolated testing only.
Require a certificate mismatch and remove only that extra test policy.
The unsigned Deployment isolates Sigstore denial from Gatekeeper's Pod
allowlist. Denial must say no valid bundles, rather than a network error.

Local testing used upstream pinned images, a disposable TLS registry on the
kind network and ORAS 1.5.0 recursive copies of the two fixture digests from
ECR including the signed OCI referrer. Only the registry authority was
substituted in test manifests and policies. No AWS credentials entered kind.
With both replicas ready the signed Pod passed. The unsigned Deployment,
wrong identity, tag, foreign registry, fixture in apps, root, privileged,
capabilities, escalation, host namespaces, missing limits and writable root
were denied. Stopping the registry caused the signed Pod request to fail
on the webhook timeout. Use server dry runs only. Recheck on EKS with
unmodified references. Local evidence is under ~/Nexora-Recovery/KSEC-101.

If a rollout fails, freeze workload changes and revoke tenant write access.
Restore the previous tested policy set, chart revision and unexpired roots
together. Retain fail-closed validation while restoring healthy endpoints.
Repeat positive and negative probes before reopening. For first installation
failure leave namespaces quarantined. Remove controllers only after protected
workloads are drained and a separately approved decommission plan prevents
unguarded admission. Review any Terraform reversal separately.
