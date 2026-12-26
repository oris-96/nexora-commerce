#!/usr/bin/env bash

set -euo pipefail

export AWS_PAGER=""

ACCOUNT_ID="416716458292"
REGION="us-east-1"

ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/nexora-commerce-dev-ecr-publishing-role"

DEPLOY_ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/nexora-commerce-terraform-dev-deployment-role"

PUBLISH_POLICY_ARN="arn:aws:iam::${ACCOUNT_ID}:policy/nexora-commerce-dev-ecr-publishing"

REPO_PREFIX="arn:aws:ecr:${REGION}:${ACCOUNT_ID}:repository"

PAYMENT_REPO="${REPO_PREFIX}/nexora-commerce/payment-service"

ORDER_REPO="${REPO_PREFIX}/nexora-commerce/order-service"

RECON_REPO="${REPO_PREFIX}/nexora-commerce/reconciliation-worker"

VALIDATION_REPO_ARN="${REPO_PREFIX}/nexora-commerce/security-validation"

UNAPPROVED_REPO="${REPO_PREFIX}/unapproved-repository"

STATE_ARN="arn:aws:s3:::nexora-commerce-tfstate-${ACCOUNT_ID}-${REGION}/dev/terraform.tfstate"

KMS_ARN="arn:aws:kms:${REGION}:${ACCOUNT_ID}:key/7f9846fc-351e-4147-93b4-8ea506b19cd5"

PASSED=0
FAILED=0

validate_permission() {
  local test_id="$1"
  local principal="$2"
  local action="$3"
  local resource="$4"
  local expected="$5"
  local actual

  if ! actual=$(aws iam simulate-principal-policy \
    --policy-source-arn "${principal}" \
    --action-names "${action}" \
    --resource-arns "${resource}" \
    --context-entries \
      "ContextKeyName=aws:RequestedRegion,ContextKeyValues=${REGION},ContextKeyType=string" \
    --query 'EvaluationResults[0].EvalDecision' \
    --output text); then

    echo "FAIL: ${test_id} - Simulator error"
    FAILED=$((FAILED + 1))
    return
  fi

  if [[ "${actual}" == "${expected}" ]]; then
    echo "PASS: ${test_id} ${action} - ${actual}"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL: ${test_id} ${action}"
    echo "Expected: ${expected}"
    echo "Actual: ${actual}"
    FAILED=$((FAILED + 1))
  fi
}

# Approved publishing operations

validate_permission ECR-IAM-001 \
  "${ROLE_ARN}" ecr:GetAuthorizationToken "*" allowed

validate_permission ECR-IAM-002 \
  "${ROLE_ARN}" ecr:PutImage "${PAYMENT_REPO}" allowed

validate_permission ECR-IAM-003 \
  "${ROLE_ARN}" ecr:PutImage "${ORDER_REPO}" allowed

validate_permission ECR-IAM-004 \
  "${ROLE_ARN}" ecr:PutImage "${RECON_REPO}" allowed

validate_permission ECR-IAM-005 \
  "${ROLE_ARN}" ecr:InitiateLayerUpload \
  "${PAYMENT_REPO}" allowed

validate_permission ECR-IAM-006 \
  "${ROLE_ARN}" ecr:BatchGetImage \
  "${PAYMENT_REPO}" allowed

# Unauthorized repository operations

validate_permission ECR-IAM-007 \
  "${ROLE_ARN}" ecr:PutImage \
  "${UNAPPROVED_REPO}" implicitDeny

validate_permission ECR-IAM-008 \
  "${ROLE_ARN}" ecr:BatchDeleteImage \
  "${PAYMENT_REPO}" implicitDeny

validate_permission ECR-IAM-009 \
  "${ROLE_ARN}" ecr:DeleteRepository \
  "${PAYMENT_REPO}" implicitDeny

validate_permission ECR-IAM-010 \
  "${ROLE_ARN}" ecr:PutImageTagMutability \
  "${PAYMENT_REPO}" implicitDeny

validate_permission ECR-IAM-011 \
  "${ROLE_ARN}" ecr:SetRepositoryPolicy \
  "${PAYMENT_REPO}" implicitDeny

validate_permission ECR-IAM-012 \
  "${ROLE_ARN}" ecr:CreateRepository \
  "${UNAPPROVED_REPO}" implicitDeny

# Cross-domain privilege isolation

validate_permission ECR-IAM-013 \
  "${ROLE_ARN}" s3:GetObject \
  "${STATE_ARN}" implicitDeny

validate_permission ECR-IAM-014 \
  "${ROLE_ARN}" s3:PutObject \
  "${STATE_ARN}" implicitDeny

validate_permission ECR-IAM-015 \
  "${ROLE_ARN}" kms:Decrypt \
  "${KMS_ARN}" implicitDeny

validate_permission ECR-IAM-016 \
  "${ROLE_ARN}" secretsmanager:GetSecretValue \
  "*" implicitDeny

validate_permission ECR-IAM-017 \
  "${ROLE_ARN}" ec2:CreateVpc "*" implicitDeny

validate_permission ECR-IAM-018 \
  "${ROLE_ARN}" iam:CreateRole "*" implicitDeny

# Separation of duties

validate_permission ECR-IAM-019 \
  "${DEPLOY_ROLE_ARN}" ecr:PutImage \
  "${PAYMENT_REPO}" implicitDeny

validate_permission ECR-IAM-020 \
  "${DEPLOY_ROLE_ARN}" iam:UpdateAssumeRolePolicy \
  "${ROLE_ARN}" explicitDeny

validate_permission ECR-IAM-021 \
  "${DEPLOY_ROLE_ARN}" iam:AttachRolePolicy \
  "${ROLE_ARN}" explicitDeny

validate_permission ECR-IAM-022 \
  "${DEPLOY_ROLE_ARN}" iam:CreatePolicyVersion \
  "${PUBLISH_POLICY_ARN}" explicitDeny

validate_permission ECR-IAM-023 \
  "${ROLE_ARN}" ecr:PutImage \
  "${VALIDATION_REPO_ARN}" allowed

validate_permission ECR-IAM-024 \
  "${ROLE_ARN}" ecr:DeleteRepository \
  "${VALIDATION_REPO_ARN}" implicitDeny

validate_permission ECR-IAM-025 \
  "${ROLE_ARN}" ecr:PutImageTagMutability \
  "${VALIDATION_REPO_ARN}" implicitDeny

validate_permission ECR-IAM-026 \
  "${ROLE_ARN}" ecr:BatchDeleteImage \
  "${VALIDATION_REPO_ARN}" implicitDeny

validate_permission ECR-IAM-027 \
  "${ROLE_ARN}" ecr:PutImage \
  "*" implicitDeny

echo ""
echo "========================================"
echo "ECR Publishing IAM Validation"
echo "Passed: ${PASSED}"
echo "Failed: ${FAILED}"
echo "========================================"

if [[ "${FAILED}" -gt 0 ]]; then
  exit 1
fi