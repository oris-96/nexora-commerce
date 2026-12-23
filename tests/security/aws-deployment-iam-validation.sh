#!/usr/bin/env bash

set -euo pipefail

export AWS_PAGER=""

ACCOUNT_ID="416716458292"
REGION="us-east-1"

ROLE_NAME="nexora-commerce-terraform-dev-deployment-role"

ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}"

FLOW_LOGS_ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/nexora-commerce-dev-vpc-flow-logs"

BOUNDARY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/nexora-commerce-dev-flow-logs-boundary"

DEPLOYMENT_POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/nexora-commerce-dev-infrastructure-deployment"

BUCKET_ARN="arn:aws:s3:::nexora-commerce-dev-reconciliation-reports-${ACCOUNT_ID}"

STATE_BUCKET_ARN="arn:aws:s3:::nexora-commerce-tfstate-${ACCOUNT_ID}-${REGION}"

LOG_GROUP_ARN="arn:aws:logs:${REGION}:${ACCOUNT_ID}:log-group:/aws/vpc/nexora-commerce/dev/flow-logs"

STATE_KMS_KEY_ARN="arn:aws:kms:us-east-1:416716458292:key/f058f3c8-cf4d-41dd-baa7-12301fe01ab6"


PASSED=0
FAILED=0

simulate() {
    local test_id="$1"
    local description="$2"
    local expected="$3"
    local action="$4"
    local resource="$5"

    shift 5

    local output
    local actual
    local missing

    echo "--------------------------------------------------"
    echo "${test_id}: ${description}"
    echo "Action: ${action}"
    echo "Expected: ${expected}"

    if ! output=$(aws iam simulate-principal-policy \
        --policy-source-arn "$ROLE_ARN" \
        --action-names "$action" \
        --resource-arns "$resource" \
        "$@" \
        --output json 2>&1); then

        echo "FAIL: Simulation API error"
        echo "$output"

        FAILED=$((FAILED + 1))
        return
    fi

    actual=$(jq -r \
        '.EvaluationResults[0].EvalDecision // "unknown"' \
        <<< "$output")

    missing=$(jq -r \
        '.EvaluationResults[0].MissingContextValues // [] | join(", ")' \
        <<< "$output")

    echo "Actual: ${actual}"

    if [[ -n "$missing" ]]; then
        echo "Missing context: ${missing}"
    fi

    if [[ "$actual" == "$expected" ]]; then
        echo "PASS"
        PASSED=$((PASSED + 1))
    else
        echo "FAIL"
        FAILED=$((FAILED + 1))
    fi
}

echo "Starting deployment IAM authorization validation"
echo "Principal: ${ROLE_ARN}"

# --------------------------------------------------
# EC2 infrastructure authorization
# --------------------------------------------------

simulate \
    "IAM-DEP-001" \
    "Create VPC in approved region" \
    "allowed" \
    "ec2:CreateVpc" \
    "*" \
    --context-entries \
    "ContextKeyName=aws:RequestedRegion,ContextKeyValues=us-east-1,ContextKeyType=string"

simulate \
    "IAM-DEP-002" \
    "Create VPC in unauthorized region" \
    "explicitDeny" \
    "ec2:CreateVpc" \
    "*" \
    --context-entries \
    "ContextKeyName=aws:RequestedRegion,ContextKeyValues=us-west-2,ContextKeyType=string"

simulate \
    "IAM-DEP-003" \
    "Launch EC2 instances" \
    "implicitDeny" \
    "ec2:RunInstances" \
    "*" \
    --context-entries \
    "ContextKeyName=aws:RequestedRegion,ContextKeyValues=us-east-1,ContextKeyType=string"

# --------------------------------------------------
# Controlled IAM role creation
# --------------------------------------------------

simulate \
    "IAM-DEP-004" \
    "Create approved role with approved boundary" \
    "allowed" \
    "iam:CreateRole" \
    "$FLOW_LOGS_ROLE_ARN" \
    --context-entries \
    "ContextKeyName=iam:PermissionsBoundary,ContextKeyValues=${BOUNDARY_ARN},ContextKeyType=string"

simulate \
    "IAM-DEP-005" \
    "Create approved role without boundary" \
    "implicitDeny" \
    "iam:CreateRole" \
    "$FLOW_LOGS_ROLE_ARN"

simulate \
    "IAM-DEP-006" \
    "Create approved role with incorrect boundary" \
    "implicitDeny" \
    "iam:CreateRole" \
    "$FLOW_LOGS_ROLE_ARN" \
    --context-entries \
    "ContextKeyName=iam:PermissionsBoundary,ContextKeyValues=arn:aws:iam::aws:policy/AdministratorAccess,ContextKeyType=string"

simulate \
    "IAM-DEP-007" \
    "Create unrelated IAM role" \
    "implicitDeny" \
    "iam:CreateRole" \
    "arn:aws:iam::${ACCOUNT_ID}:role/unauthorized-role" \
    --context-entries \
    "ContextKeyName=iam:PermissionsBoundary,ContextKeyValues=${BOUNDARY_ARN},ContextKeyType=string"

# --------------------------------------------------
# Permissions boundary protection
# --------------------------------------------------

simulate \
    "IAM-DEP-008" \
    "Modify approved permissions boundary" \
    "explicitDeny" \
    "iam:CreatePolicyVersion" \
    "$BOUNDARY_ARN"

simulate \
    "IAM-DEP-009" \
    "Remove permissions boundary" \
    "explicitDeny" \
    "iam:DeleteRolePermissionsBoundary" \
    "$FLOW_LOGS_ROLE_ARN"

simulate \
    "IAM-DEP-010" \
    "Replace permissions boundary" \
    "explicitDeny" \
    "iam:PutRolePermissionsBoundary" \
    "$FLOW_LOGS_ROLE_ARN"

# --------------------------------------------------
# Controlled iam:PassRole
# --------------------------------------------------

simulate \
    "IAM-DEP-011" \
    "Pass approved role to VPC Flow Logs" \
    "allowed" \
    "iam:PassRole" \
    "$FLOW_LOGS_ROLE_ARN" \
    --context-entries \
    "ContextKeyName=iam:PassedToService,ContextKeyValues=vpc-flow-logs.amazonaws.com,ContextKeyType=string"

simulate \
    "IAM-DEP-012" \
    "Pass approved role to Lambda" \
    "implicitDeny" \
    "iam:PassRole" \
    "$FLOW_LOGS_ROLE_ARN" \
    --context-entries \
    "ContextKeyName=iam:PassedToService,ContextKeyValues=lambda.amazonaws.com,ContextKeyType=string"

# --------------------------------------------------
# Deployment identity protection
# --------------------------------------------------

simulate \
    "IAM-DEP-013" \
    "Modify deployment role trust policy" \
    "explicitDeny" \
    "iam:UpdateAssumeRolePolicy" \
    "$ROLE_ARN"

simulate \
    "IAM-DEP-014" \
    "Attach policy to deployment role" \
    "explicitDeny" \
    "iam:AttachRolePolicy" \
    "$ROLE_ARN"

simulate \
    "IAM-DEP-015" \
    "Modify infrastructure deployment policy" \
    "explicitDeny" \
    "iam:CreatePolicyVersion" \
    "$DEPLOYMENT_POLICY_ARN"

# --------------------------------------------------
# S3 infrastructure and data isolation
# --------------------------------------------------

simulate \
    "IAM-DEP-016" \
    "Create approved reconciliation bucket" \
    "allowed" \
    "s3:CreateBucket" \
    "$BUCKET_ARN"

simulate \
    "IAM-DEP-017" \
    "Create unrelated bucket" \
    "implicitDeny" \
    "s3:CreateBucket" \
    "arn:aws:s3:::unauthorized-test-bucket"

simulate \
    "IAM-DEP-018" \
    "Read reconciliation report contents" \
    "implicitDeny" \
    "s3:GetObject" \
    "${BUCKET_ARN}/report.json"

# --------------------------------------------------
# CloudWatch authorization
# --------------------------------------------------

simulate \
    "IAM-DEP-019" \
    "Create approved log group" \
    "allowed" \
    "logs:CreateLogGroup" \
    "$LOG_GROUP_ARN"

simulate \
    "IAM-DEP-020" \
    "Create unrelated log group" \
    "implicitDeny" \
    "logs:CreateLogGroup" \
    "arn:aws:logs:${REGION}:${ACCOUNT_ID}:log-group:/unauthorized/log-group"

# --------------------------------------------------
# Existing state isolation
# --------------------------------------------------

simulate \
    "IAM-DEP-021" \
    "Read bootstrap Terraform state" \
    "implicitDeny" \
    "s3:GetObject" \
    "${STATE_BUCKET_ARN}/bootstrap/terraform.tfstate"

simulate \
    "IAM-DEP-022" \
    "Read development Terraform state" \
    "allowed" \
    "s3:GetObject" \
    "${STATE_BUCKET_ARN}/dev/terraform.tfstate"

simulate \
  "IAM-DEP-023" \
  "Decrypt approved development state through S3" \
  "allowed" \
  "kms:Decrypt" \
  "$STATE_KMS_KEY_ARN" \
  --context-entries \
  "ContextKeyName=kms:ViaService,ContextKeyValues=s3.us-east-1.amazonaws.com,ContextKeyType=string" \
  "ContextKeyName=kms:EncryptionContext:aws:s3:arn,ContextKeyValues=${STATE_BUCKET_ARN}/dev/terraform.tfstate,ContextKeyType=string"

simulate \
  "IAM-DEP-024" \
  "Generate data key for development state" \
  "allowed" \
  "kms:GenerateDataKey" \
  "$STATE_KMS_KEY_ARN" \
  --context-entries \
  "ContextKeyName=kms:ViaService,ContextKeyValues=s3.us-east-1.amazonaws.com,ContextKeyType=string" \
  "ContextKeyName=kms:EncryptionContext:aws:s3:arn,ContextKeyValues=${STATE_BUCKET_ARN}/dev/terraform.tfstate,ContextKeyType=string"

simulate \
  "IAM-DEP-025" \
  "Decrypt unauthorized bootstrap state" \
  "implicitDeny" \
  "kms:Decrypt" \
  "$STATE_KMS_KEY_ARN" \
  --context-entries \
  "ContextKeyName=kms:ViaService,ContextKeyValues=s3.us-east-1.amazonaws.com,ContextKeyType=string" \
  "ContextKeyName=kms:EncryptionContext:aws:s3:arn,ContextKeyValues=${STATE_BUCKET_ARN}/bootstrap/terraform.tfstate,ContextKeyType=string"

simulate \
  "IAM-DEP-026" \
  "Direct KMS decryption without S3" \
  "implicitDeny" \
  "kms:Decrypt" \
  "$STATE_KMS_KEY_ARN"

simulate \
  "IAM-DEP-027" \
  "Modify state encryption key policy" \
  "implicitDeny" \
  "kms:PutKeyPolicy" \
  "$STATE_KMS_KEY_ARN"

simulate \
  "IAM-DEP-028" \
  "Disable state encryption key" \
  "implicitDeny" \
  "kms:DisableKey" \
  "$STATE_KMS_KEY_ARN"

simulate \
  "IAM-DEP-029" \
  "Schedule state encryption key deletion" \
  "implicitDeny" \
  "kms:ScheduleKeyDeletion" \
  "$STATE_KMS_KEY_ARN"

# --------------------------------------------------
# Summary
# --------------------------------------------------

echo "=================================================="
echo "Deployment IAM Authorization Summary"
echo "=================================================="
echo "Passed: ${PASSED}"
echo "Failed: ${FAILED}"
echo "Total:  $((PASSED + FAILED))"

if [[ "$FAILED" -gt 0 ]]; then
    echo "Authorization validation FAILED"
    exit 1
fi

echo "Authorization validation PASSED"