#!/usr/bin/env bash

set -euo pipefail

SERVICE="${1:?Service name required}"
IMAGE="${2:?Container image required}"

EVIDENCE_DIR="${EVIDENCE_DIR:-artifacts/security}"

case "${SERVICE}" in
  payment-service|order-service|reconciliation-worker|security-validation)
    ;;
  *)
    echo "ERROR: Unapproved service ${SERVICE}"
    exit 2
    ;;
esac

mkdir -p "${EVIDENCE_DIR}"

IMAGE_ID=$(docker image inspect \
  "${IMAGE}" \
  --format '{{.Id}}')

echo "Qualifying ${SERVICE}"
echo "Image: ${IMAGE}"
echo "Image ID: ${IMAGE_ID}"

# Generate software component inventory.

trivy image \
  --image-src docker \
  --format cyclonedx \
  --output "${EVIDENCE_DIR}/${SERVICE}-sbom.json" \
  "${IMAGE}"

# Generate vulnerability evidence.
# Do not ignore unfixed vulnerabilities.

trivy image \
  --image-src docker \
  --scanners vuln \
  --severity UNKNOWN,LOW,MEDIUM,HIGH,CRITICAL \
  --exit-code 0 \
  --format json \
  --output "${EVIDENCE_DIR}/${SERVICE}-vulnerabilities.json" \
  "${IMAGE}"

# Ensure the local image has not changed.

CURRENT_IMAGE_ID=$(docker image inspect \
  "${IMAGE}" \
  --format '{{.Id}}')

if [[ "${IMAGE_ID}" != "${CURRENT_IMAGE_ID}" ]]; then
  echo "ERROR: Image identity changed during qualification"
  exit 2
fi

# Enforce organizational security policy.

python3 security/scripts/evaluate-container-policy.py \
  --service "${SERVICE}" \
  --report "${EVIDENCE_DIR}/${SERVICE}-vulnerabilities.json" \
  --expected-image-id "${IMAGE_ID}" \
  --policy security/policies/container-vulnerability-policy.json \
  --exceptions security/exceptions/container-vulnerability-exceptions.json \
  --output "${EVIDENCE_DIR}/${SERVICE}-decision.json"

echo "PASS: ${SERVICE} satisfies vulnerability policy"