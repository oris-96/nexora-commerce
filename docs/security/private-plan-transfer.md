# Development plan transfer acceptance

Keep Terraform Development disabled until the owner approves the fix,
the protected merge and private bootstrap provisioning. Keep the PR
validation workflow running. Do not rerun pre-migration deployment jobs.

## Bootstrap gate

1. Review a fresh full bootstrap plan from protected main in a private
   session. The intended delta is 14 additions and only the audit log
   destination policy update. Verify all previous statements remain.
   Keep monitoring and deferred admission changes out of this approval.
2. After separate approval, provision via the existing bootstrap process.
   Record plan_kms_key_arn in the PLAN_KMS_KEY_ARN repository variable.
   Confirm ownership, all four public blocks, versioning, rotation, TLS,
   encryption and both lifecycle rules. Wait for versioning propagation.
3. Inspect the real role grants, key and bucket policies. Confirm upload
   only on the planning prefix with the specified CMK and If-None-Match.
   Require GetObjectVersion on deployment. Test both roles against other
   prefixes, bucket administration, deletions, IAM edits, direct KMS use
   and the opposite transfer direction. No standing reviewer permission
   is added. Require an approved private operator session for full review.

## Protected verification

After owner authorization, enable the migrated workflow from main. Run a
fresh dispatch with verify_transfer=true and deploy=false against a clean
development root. Refuse to proceed if the plan has changes. Inspect the
summary and use an approved private session to review the exact S3 version
and checksum before approving dev. Verification mode must never apply.
Confirm the object encryption key, access logs, exact version, digest and
zero-change result. Verify no public artifacts, raw logs, state or outputs.
Test stale or missing downloads, checksum and version mismatches, a different
repository, commit, root, run or attempt and substituted bytes in isolation.
Never approve a different plan based on matching action counts.

For normal changes deploy=true still requires dev approval. Both switches
false performs private planning without transfer. Both true fails. The
deployment job checks the current main commit again. The key binds the
repository, dev root, commit, run and attempt. Each attempt writes once.
A mismatched attempt or an age of one hour or more requires a new plan and
review. S3 expiration runs asynchronously. Current and noncurrent versions
each expire after one day in their respective lifecycle states.

GitHub job outputs carry the immutable review coordinates. Approval is
enforced by the GitHub environment, not independently validated by S3.
Keep workflow, main and OIDC governance under review. Only the approved
workflow should use these roles. Investigate failures privately. Do not
publish debug logs or reintroduce GitHub plan artifacts as a fallback.
If verification fails, stop and disable dispatch. Preserve evidence and
repeat from a fresh trusted plan after remediation.
