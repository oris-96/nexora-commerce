# DEVSEC-104 monitoring review

These reduced synthetic fixtures follow the [AWS enhanced scan events](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-scanning-enhanced-events.html).
Run from the repository root with an absolute path in PLAN pointing to a
private, full development plan. Use the existing dev profile in us-east-1.

```bash
pattern=$(terraform -chdir=infra/environments/dev show -json "$PLAN" |
  jq -cer '.resource_changes[] | select(.type=="aws_cloudwatch_event_rule" and .index=="urgent") | .change.after.event_pattern')
aws events test-event-pattern --event-pattern "$pattern" \
  --event file://tests/security/inspector/finding.json
```

The default fixture matches urgent. Repeat with CRITICAL, UNTRIAGED and
missing severity, then expect false for MEDIUM, CLOSED, unrelated repository,
wrong account or wrong region. Routine handles MEDIUM and LOW. Closed matches
CLOSED only. Check scan.json against scan and coverage.json against coverage.
Empty scan resources and unrelated repositories must not match.
This tests matching only. Never use PutEvents or publish test images here.

## Activation gates

- Resolve the independent pending admission changes in both full plans before
  authorizing any apply. Never target individual resources to hide changes.
- Bootstrap requires sensitive TF_VAR_monitoring_email via private input.
  Keep saved plans and state confidential. Confirm the SNS subscription and
  verify the regional service-linked role, rotated KMS key, alarm and target
  authorization before the development rollout. The planning and deployment
  roles receive no subscription management. Restrict operator access to the DLQ.
- Development owns regional registry scanning. Review all repositories and
  organization policy first. Four continuous filters override scan-on-push
  fallback. AWS filters without wildcards use substring matching. Audit future
  overlapping names. Monitor initial eligibility for older images.
- The locked AWS provider lacks Inspector rescan configuration. A Terraform
  creation provisioner invokes AWS CLI UpdateConfiguration for ECR only and
  checks the result. It requires the existing deployment session. Recheck
  GetConfiguration during release reviews since plan cannot detect that drift.
  Enable and UpdateConfiguration are regional IAM permissions. Restrict
  changes through reviewed plans because IAM cannot isolate every API field.
- Verify Inspector coverage, DB freshness, SNS receipt for each route, target
  retries, alarm delivery and dead letters before acceptance. The 14-day
  queue covers EventBridge target failures only. Inspect SNS delivery metrics
  independently. Alarms share the topic, so check CloudWatch directly on outages.
  Reconcile Inspector inventory even when events are silent.

## Deployment remains blocked

For each proposed digest verify repository, manifest hash, config continuity,
trusted main revision, Cosign identity, issuer, transparency, provenance and
original CycloneDX attestation. Require current successful Inspector ECR
coverage for that exact digest, supported package inventory and all pages
of current findings. Reject missing, stale, expired, failed or incomplete
evidence and HIGH, CRITICAL, untriaged or unknown risk. Review suppressions
explicitly. Keep strict Trivy and OPA qualification independently mandatory.
Do not feed Inspector JSON into the Trivy policy. No deployment gate is
implemented here. Recheck eligibility immediately before deployment.
CLOSED requires investigation of closure reason, retention and coverage
before claiming remediation. An event never authorizes deployment.

Triage by digest and source provenance. Identify affected packages, available
fixes and Renovate proposals. Review, retest, requalify and sign a new release.
No direct Inspector-to-Renovate link, automatic merge or deployment.
Event-driven remediation belongs to DEVSEC-106B.
