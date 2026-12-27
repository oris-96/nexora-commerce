ID	        Control	    Scope	                            Review trigger
SEC-EX-001	CKV2_AWS_5	Four development security groups	ALB, EKS and RDS integration
SEC-EX-002	CKV_AWS_338	Development Flow Logs	            Production design and retention review
SEC-EX-003	CKV_AWS_144	Two development S3 buckets	        Disaster recovery implementation
SEC-EX-011	CKV_AWS_144	infra/bootstrap aws_s3_bucket.plans only	2027-03-15 or earlier scope change

## SEC-EX-011 — temporary development plan recovery

The project owner approved this exception on 2026-12-27 for the temporary
development Terraform plan-transfer bucket in PR #26. Review by 2027-03-15
or before any change to retention, region, workload, or recovery objectives.
The exception authorizes omission of cross-region replication on this
resource only. It does not cover state storage or any other bucket.

Regional outage or plan loss may delay a deployment. Fail closed while the
region is unavailable. After recovery, loss or one-hour authorization expiry,
start a fresh protected planning run and repeat review and approval. Never
reuse an old plan. These plans are reproducible and require no secondary
regional copy. State protection and its recovery requirements are unchanged.

Keep public access blocked, owner-enforced ownership, TLS, rotating customer
KMS key, one-day current and noncurrent expiration, versioning, conditional
writes, access logging, separate OIDC roles, exact version and SHA-256
verification and the protected dev approval. Remove the annotation if the
exception is withdrawn or not renewed at review.
