#!/usr/bin/env bash

set -euo pipefail

PAYMENT_URL="${PAYMENT_URL:-http://localhost:8081}"
ORDER_URL="${ORDER_URL:-http://localhost:8082}"

PASSED=0
FAILED=0

wait_for_service() {
  local name="$1"
  local url="$2"
  local timeout=60
  local start_time="${SECONDS}"
  local status

  echo "Waiting for ${name} readiness..."

  while (( SECONDS - start_time < timeout )); do

    status=$(curl \
      --silent \
      --output /dev/null \
      --write-out "%{http_code}" \
      --connect-timeout 2 \
      --max-time 3 \
      "${url}") || status="000"

    if [[ "${status}" == "200" ]]; then
      echo "READY: ${name}"
      return 0
    fi

    sleep 2

  done

  echo "FAIL: ${name} did not become ready within ${timeout}s"

  return 1
}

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

service="${1-all}"
case "$service" in
  all|payment-service|order-service) ;;
  *) echo "Unsupported HTTP service" >&2; exit 2 ;;
esac

if [[ "$service" == all || "$service" == payment-service ]]; then
  wait_for_service \
    "Payment service" \
    "${PAYMENT_URL}/health" || exit 1

  expect_status \
    "APP-TEST-001 Payment health" \
    200 \
    "${PAYMENT_URL}/health"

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
fi

if [[ "$service" == all || "$service" == order-service ]]; then
  wait_for_service \
    "Order service" \
    "${ORDER_URL}/health" || exit 1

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
fi

echo ""
echo "Passed: ${PASSED}"
echo "Failed: ${FAILED}"

if [[ "${FAILED}" -gt 0 ]]; then
  exit 1
fi
