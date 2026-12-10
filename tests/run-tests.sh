#!/bin/bash
# Runs classifyDevice/getModel from src/90-smart-health against simulated drives.
# Usage: tests/run-tests.sh   (no root, no real disks needed)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/src/90-smart-health"
export MOCKDIR="$ROOT/tests/fixtures"
export PATH="$ROOT/tests/mock:$PATH"

# Load settings and functions only (not the main report body).
eval "$(sed -n '/^set -euo/,/^SLOW_HEALTH_MS/p' "$SCRIPT")"
for fn in getModel rawAttrValue appendReason classifyDevice; do
    eval "$(sed -n "/^${fn}()/,/^}\$/p" "$SCRIPT")"
done
set +e

# Shorter limits so the timeout cases run quickly (used by the eval-loaded functions).
# shellcheck disable=SC2034
{
    HEALTH_TIMEOUT_SECONDS=2
    WAKE_TIMEOUT_SECONDS=4
    SMART_DETAIL_TIMEOUT_SECONDS=2
    SLOW_HEALTH_MS=1000
    SLOW_WAKE_MS=3000
}

pass=0
fail=0
check() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$actual" == "$expected" ]]; then
        printf '  ok    %-28s %s\n' "$name" "$actual"
        pass=$((pass + 1))
    else
        printf '  FAIL  %-28s expected %s, got %s\n' "$name" "$expected" "$actual"
        fail=$((fail + 1))
    fi
}

echo "classifyDevice"
check "healthy drive"             "PASS|ok"                         "$(classifyDevice /dev/good)"
check "marginal attr (WHEN_FAILED)" "PASS|ok"                       "$(classifyDevice /dev/marginal)"
check "pending sectors"           "FAIL|pendingSectors=8"           "$(classifyDevice /dev/pending)"
check "reallocated sector"        "SUSPECT|reallocated=1"           "$(classifyDevice /dev/realloc)"
check "SMART health FAILED"       "FAIL|smartHealthFailed"          "$(classifyDevice /dev/failed)"
check "device cannot be opened"   "SUSPECT|smartUnavailable(rc=2)"  "$(classifyDevice /dev/usbbroken)"
check "health query hangs"        "TIMEOUT|healthTimeout"           "$(classifyDevice /dev/hung)"
check "normal spin-up from standby" "PASS|ok"                       "$(classifyDevice /dev/sleepy)"
check "attribute query hangs"     "SUSPECT|attributeTimeout"        "$(classifyDevice /dev/hungattr)"
check "NVMe healthy"              "PASS|ok"                         "$(classifyDevice /dev/nvme0n1)"

echo "getModel"
check "identify exits non-zero"   "WDC WD10JPVX-22JC3T0"            "$(getModel /dev/identfail)"
check "identify has no model"     "Unknown model"                   "$(getModel /dev/good)"

echo
echo "$pass passed, $fail failed"
[[ $fail -eq 0 ]]
