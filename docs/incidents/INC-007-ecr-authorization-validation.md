# INC-007 — ECR Authorization Test Failure

**Classification:** Security test configuration defect  
**Status:** Root cause identified; regression validation pending  
**Environment:** Development  
**Component:** DevSecOps IAM authorization testing

## Problem

The automated IAM authorization test ECR-IAM-023 returned an implicit deny when evaluating the publishing role's permission to publish to the security validation repository.

## Root Cause

The test supplied a wildcard resource instead of the approved ECR repository ARN. The deployed IAM policy correctly restricted publishing permissions to explicitly approved repositories.

Additionally, the negative authorization tests used wildcard resources, and ECR-IAM-026 duplicated the tag mutability test instead of testing image deletion.

## Investigation

- Inspected the deployed IAM policy and confirmed the approved repository ARN was present.
- Executed an independent IAM simulation against the exact repository ARN.
- Confirmed an allowed decision with no missing context.
- Inspected the automated test definitions and identified incorrect resource arguments.

## Remediation

- Correct the resource arguments in ECR-IAM-023 through ECR-IAM-026.
- Correct the duplicated action in ECR-IAM-026.
- Add a wildcard publishing denial regression test.
- Rerun the complete IAM publishing authorization suite.

## Security Impact

No unintended permission expansion was identified during the investigation. No IAM policy modification was required to resolve the test defect.

## Lessons Learned

Authorization tests must accurately represent the principal, action, resource and relevant request context. A passing negative test against an incorrect resource does not establish that the intended security control works.