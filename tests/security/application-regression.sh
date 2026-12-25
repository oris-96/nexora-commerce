#!/usr/bin/env bash

set -euo pipefail

PAYMENT_URL="${PAYMENT_URL:-http://localhost:8081}"
ORDER_URL="${ORDER_URL:-http://localhost:8082}"

PASSED=0
FAILED=0

expect_status() {
  local name="$1"
  local expected="$2"

  shift 2

  local actual

  if ! actual=$(curl -sS \
    --connect-timeout 5 \
    --max-time 15 \
    -o /dev/null \
    -w '%{http_code}' "$@"); then

    echo "FAIL: ${name} - Request failed"
    FAILED=$((FAILED + 1))
    return
  fi

  if [[ "${actual}" == "${expected}" ]]; then
    echo "PASS: ${name} - HTTP ${actual}"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL: ${name} - Expected ${expected}, got ${actual}"
    FAILED=$((FAILED + 1))
  fi
}

expect_status \
  "APP-TEST-001 Payment health" \
  200 \
  "${PAYMENT_URL}/health"

expect_status \
  "APP-TEST-002 Order health" \
  200 \
  "${ORDER_URL}/health"

expect_status \
  "APP-TEST-003 Valid order" \
  201 \
  -X POST "${ORDER_URL}/orders" \
  -H "Content-Type: application/json" \
  -d '{"productId":"product-001","quantity":2}'

expect_status \
  "APP-TEST-004 Invalid order" \
  400 \
  -X POST "${ORDER_URL}/orders" \
  -H "Content-Type: application/json" \
  -d '{"productId":"product-001","quantity":-5}'

expect_status \
  "APP-TEST-005 Unconfigured payment" \
  503 \
  -X POST "${PAYMENT_URL}/payments" \
  -H "Content-Type: application/json" \
  -d '{"orderId":"order-001","amount":100}'

expect_status \
  "APP-TEST-006 Invalid payment" \
  400 \
  -X POST "${PAYMENT_URL}/payments" \
  -H "Content-Type: application/json" \
  -d '{"orderId":"order-001","amount":-100}'

echo ""
echo "Passed: ${PASSED}"
echo "Failed: ${FAILED}"

if [[ "${FAILED}" -gt 0 ]]; then
  exit 1
fi