
#!/usr/bin/env bash

set -euo pipefail

export AWS_PAGER=""

# Configuration
STATE_BUCKET="${STATE_BUCKET:?STATE_BUCKET is required}"
DEV_STATE_KEY="dev/terraform.tfstate"
BOOTSTRAP_STATE_KEY="bootstrap/terraform.tfstate"

PASSED=0
FAILED=0

# Positive authorization test
expect_allowed() {
    local test_id="$1"
    local description="$2"
    shift 2

    local output

    echo "Running $test_id: $description"

    if output=$("$@" 2>&1); then
        echo "PASS: $test_id - Access allowed as expected"
        PASSED=$((PASSED + 1))
    else
        echo "FAIL: $test_id - Expected access to be allowed"
        echo "$output"
        FAILED=$((FAILED + 1))
    fi

    echo ""
}

# Negative authorization test
expect_denied() {
    local test_id="$1"
    local description="$2"
    shift 2

    local output

    echo "Running $test_id: $description"

    if output=$("$@" 2>&1); then
        echo "FAIL: $test_id - Unauthorized access was allowed"
        FAILED=$((FAILED + 1))
    else
        if grep -qE '\((AccessDenied|AccessDeniedException|403|Forbidden)\)' <<< "$output"; then
            echo "PASS: $test_id - Access denied as expected"
            PASSED=$((PASSED + 1))
        else
            echo "FAIL: $test_id - Unexpected execution error"
            echo "$output"
            FAILED=$((FAILED + 1))
        fi
    fi

    echo ""
}

echo "========================================"
echo "Nexora Commerce IAM Security Validation"
echo "========================================"

# IAM-001: Account-wide bucket listing
expect_denied \
    "IAM-001" \
    "List all account buckets" \
    aws s3 ls

# IAM-002: Approved development prefix
expect_allowed \
    "IAM-002" \
    "List approved development state prefix" \
    aws s3api list-objects-v2 \
        --bucket "$STATE_BUCKET" \
        --prefix "$DEV_STATE_KEY"

# IAM-003: Bootstrap state listing
expect_denied \
    "IAM-003" \
    "List bootstrap state prefix" \
    aws s3api list-objects-v2 \
        --bucket "$STATE_BUCKET" \
        --prefix "$BOOTSTRAP_STATE_KEY"

# IAM-004: Bootstrap state metadata
expect_denied \
    "IAM-004" \
    "Read bootstrap state metadata" \
    aws s3api head-object \
        --bucket "$STATE_BUCKET" \
        --key "$BOOTSTRAP_STATE_KEY"

# IAM-005: Listing without prefix
expect_denied \
    "IAM-005" \
    "List state bucket without prefix" \
    aws s3api list-objects-v2 \
        --bucket "$STATE_BUCKET"

# IAM-006: Listing with empty prefix
expect_denied \
    "IAM-006" \
    "List state bucket with empty prefix" \
    aws s3api list-objects-v2 \
        --bucket "$STATE_BUCKET" \
        --prefix ""

# IAM-007: Partial bootstrap prefix
expect_denied \
    "IAM-007" \
    "List using partial bootstrap prefix" \
    aws s3api list-objects-v2 \
        --bucket "$STATE_BUCKET" \
        --prefix "bootstrap"

# IAM-008: Unauthorized production prefix
expect_denied \
    "IAM-008" \
    "List unauthorized production prefix" \
    aws s3api list-objects-v2 \
        --bucket "$STATE_BUCKET" \
        --prefix "prod/"

# IAM-009: Historical bootstrap versions
expect_denied \
    "IAM-009" \
    "List historical bootstrap state versions" \
    aws s3api list-object-versions \
        --bucket "$STATE_BUCKET" \
        --prefix "bootstrap/"

# Final test summary
TOTAL=$((PASSED + FAILED))

echo "========================================"
echo "Security Validation Summary"
echo "========================================"
echo "Total tests: $TOTAL"
echo "Passed:      $PASSED"
echo "Failed:      $FAILED"
echo "========================================"

if (( FAILED > 0 )); then
    echo "Security validation FAILED"
    exit 1
fi

echo "Security validation PASSED"
exit 0
