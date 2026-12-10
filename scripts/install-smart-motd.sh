sudo tee /etc/update-motd.d/90-smart-health >/dev/null <<'EOF'
#!/bin/bash
# /etc/update-motd.d/90-smart-health
# SMART storage health MOTD with PASS/SUSPECT/FAIL/STANDBY/TIMEOUT labels
# NVMe-aware: ATA-specific deep checks skipped on NVMe devices

set -euo pipefail
shopt -s nullglob

CACHE_FILE="/var/cache/smart-motd-status.txt"
CACHE_AGE=300

# Security-first default:
# 1 = wake standby disks so slow wake behavior is visible as SUSPECT
# 0 = do not wake standby disks; show STANDBY instead
WAKE_STANDBY_FOR_CHECK=1

HEALTH_TIMEOUT_SECONDS=8
SMART_INFO_TIMEOUT_SECONDS=10
SMART_DETAIL_TIMEOUT_SECONDS=12
SLOW_HEALTH_MS=4000

SCRIPT_START=$(date +%s)

if [[ -f "$CACHE_FILE" ]]; then
    CACHE_TIME=$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)
    AGE=$((SCRIPT_START - CACHE_TIME))

    if [[ $AGE -lt $CACHE_AGE ]]; then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

TMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE"' EXIT

getModel() {
    local output model rc

    output="$(timeout "$SMART_INFO_TIMEOUT_SECONDS" smartctl -i "$@" 2>/dev/null)" && rc=0 || rc=$?

    if [[ $rc -ne 0 ]]; then
        return 1
    fi

    model="$(awk -F: '
        /Device Model|Model Number|Product/ {
            gsub(/^[ \t]+/, "", $2)
            print $2
            exit
        }
    ' <<< "$output")"

    if [[ -z "$model" ]]; then
        model="Unknown model"
    fi

    printf "%s" "$model"
}

rawAttrValue() {
    local attrId="$1"
    local attrOutput="$2"

    awk -v id="$attrId" '
        $1 == id {
            raw=$10
            gsub(/[^0-9].*/, "", raw)
            if (raw == "") raw=0
            print raw
            found=1
            exit
        }
        END {
            if (!found) print 0
        }
    ' <<< "$attrOutput"
}

appendReason() {
    local current="$1"
    local newReason="$2"

    if [[ -z "$current" ]]; then
        printf "%s" "$newReason"
    else
        printf "%s, %s" "$current" "$newReason"
    fi
}

classifyDevice() {
    local args=("$@")
    local standbyOutput standbyRc
    local healthOutput healthRc
    local attrOutput attrRc
    local errorOutput errorRc
    local selftestOutput selftestRc
    local startMs endMs elapsedMs
    local statusRank=0
    local reason=""
    local wasStandby=0
    local isNvme=0
    local attr5 attr187 attr188 attr197 attr198 attr199

    # Detect NVMe for protocol-specific logic
    if [[ "${args[0]}" == /dev/nvme* ]]; then
        isNvme=1
    fi

    # First check whether the disk is asleep (ATA-specific, no-ops on NVMe).
    set +e
    standbyOutput="$(timeout 5 smartctl -n standby -H "${args[@]}" 2>&1)"
    standbyRc=$?
    set -e

    if grep -qi 'Device is in STANDBY mode' <<< "$standbyOutput"; then
        wasStandby=1

        if [[ "$WAKE_STANDBY_FOR_CHECK" -eq 0 ]]; then
            printf "STANDBY|notWoken"
            return 0
        fi
    fi

    # Full SMART health check, timed.
    startMs="$(date +%s%3N)"

    set +e
    healthOutput="$(timeout --kill-after=2s "${HEALTH_TIMEOUT_SECONDS}s" smartctl -H "${args[@]}" 2>&1)"
    healthRc=$?
    set -e

    endMs="$(date +%s%3N)"
    elapsedMs=$((endMs - startMs))

    if [[ $healthRc -eq 124 || $healthRc -eq 137 ]]; then
        if [[ "$wasStandby" -eq 1 ]]; then
            printf "TIMEOUT|standbyWakeTimeout"
        else
            printf "TIMEOUT|healthTimeout"
        fi
        return 0
    fi

    if (( healthRc & 8 )) || grep -Eiq 'FAILED|failure prediction threshold exceeded' <<< "$healthOutput"; then
        printf "FAIL|smartHealthFailed"
        return 0
    fi

    if [[ "$elapsedMs" -ge "$SLOW_HEALTH_MS" ]]; then
        statusRank=1

        if [[ "$wasStandby" -eq 1 ]]; then
            reason="$(appendReason "$reason" "slowWake=${elapsedMs}ms")"
        else
            reason="$(appendReason "$reason" "slowHealth=${elapsedMs}ms")"
        fi
    fi

    if ! grep -Eiq 'PASSED|OK' <<< "$healthOutput"; then
        statusRank=1
        reason="$(appendReason "$reason" "healthOutputUnclear")"
    fi

    # Attribute checks -- ATA only (NVMe SMART output format differs).
    if [[ "$isNvme" -eq 0 ]]; then
        set +e
        attrOutput="$(timeout "$SMART_DETAIL_TIMEOUT_SECONDS" smartctl -A "${args[@]}" 2>&1)"
        attrRc=$?
        set -e

        if [[ $attrRc -eq 124 || $attrRc -eq 137 ]]; then
            statusRank=1
            reason="$(appendReason "$reason" "attributeTimeout")"
        else
            attr5="$(rawAttrValue 5 "$attrOutput")"
            attr187="$(rawAttrValue 187 "$attrOutput")"
            attr188="$(rawAttrValue 188 "$attrOutput")"
            attr197="$(rawAttrValue 197 "$attrOutput")"
            attr198="$(rawAttrValue 198 "$attrOutput")"
            attr199="$(rawAttrValue 199 "$attrOutput")"

            if [[ "$attr197" -gt 0 ]]; then
                statusRank=2
                reason="$(appendReason "$reason" "pendingSectors=$attr197")"
            fi

            if [[ "$attr198" -gt 0 ]]; then
                statusRank=2
                reason="$(appendReason "$reason" "offlineUncorrectable=$attr198")"
            fi

            if [[ "$attr5" -gt 0 ]]; then
                if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
                reason="$(appendReason "$reason" "reallocated=$attr5")"
            fi

            if [[ "$attr187" -gt 0 ]]; then
                if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
                reason="$(appendReason "$reason" "reportedUncorrect=$attr187")"
            fi

            if [[ "$attr188" -gt 0 ]]; then
                if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
                reason="$(appendReason "$reason" "commandTimeout=$attr188")"
            fi

            if [[ "$attr199" -gt 0 ]]; then
                if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
                reason="$(appendReason "$reason" "udmaCrc=$attr199")"
            fi
        fi

        # Error-log history check -- ATA only.
        set +e
        errorOutput="$(timeout "$SMART_DETAIL_TIMEOUT_SECONDS" smartctl -l error "${args[@]}" 2>&1)"
        errorRc=$?
        set -e

        if [[ $errorRc -eq 124 || $errorRc -eq 137 ]]; then
            if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
            reason="$(appendReason "$reason" "errorLogTimeout")"
        elif grep -Eiq 'ATA Error Count: [1-9]|Device Error Count: [1-9]|Error [0-9]+ occurred' <<< "$errorOutput"; then
            if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
            reason="$(appendReason "$reason" "ataErrorLog")"
        fi

        # Latest self-test check -- ATA only.
        set +e
        selftestOutput="$(timeout "$SMART_DETAIL_TIMEOUT_SECONDS" smartctl -l selftest "${args[@]}" 2>&1)"
        selftestRc=$?
        set -e

        if [[ $selftestRc -eq 124 || $selftestRc -eq 137 ]]; then
            if [[ "$statusRank" -lt 1 ]]; then statusRank=1; fi
            reason="$(appendReason "$reason" "selftestLogTimeout")"
        elif grep -Eiq '^# *1 .*failure|^# *1 .*failed|^# *1 .*read failure|^# *1 .*Completed:.*failure' <<< "$selftestOutput"; then
            statusRank=2
            reason="$(appendReason "$reason" "latestSelfTestFailed")"
        fi
    fi

    case "$statusRank" in
        2)
            printf "FAIL|%s" "${reason:-confirmedFailure}"
            ;;
        1)
            printf "SUSPECT|%s" "${reason:-needsAttention}"
            ;;
        *)
            printf "PASS|ok"
            ;;
    esac
}

{
    echo "SMART Storage Health"
    echo "Updated: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "------------------------------------------------------------"
    echo "STORAGE DEVICE STATUS (SMART):"
    echo "------------------------------------------------------------"
    printf "%-10s %-36s %-9s %s\n" "DEVICE" "MODEL" "STATUS" "REASON"
    echo "------------------------------------------------------------"

    DriveCount=0
    PassCount=0
    SuspectCount=0
    FailCount=0
    StandbyCount=0
    TimeoutCount=0

    while IFS= read -r ScanLine; do
        [[ -n "$ScanLine" ]] || continue

        DeviceSpec="${ScanLine%%#*}"
        read -r -a SmartCtlArgs <<< "$DeviceSpec"

        [[ ${#SmartCtlArgs[@]} -gt 0 ]] || continue

        Dev="${SmartCtlArgs[0]}"
        [[ -b "$Dev" ]] || continue

        Model="$(getModel "${SmartCtlArgs[@]}")" || continue

        Result="$(classifyDevice "${SmartCtlArgs[@]}")"

        Status="${Result%%|*}"
        Reason="${Result#*|}"

        case "$Status" in
            PASS)
                PassCount=$((PassCount + 1))
                ;;
            SUSPECT)
                SuspectCount=$((SuspectCount + 1))
                ;;
            FAIL)
                FailCount=$((FailCount + 1))
                ;;
            STANDBY)
                StandbyCount=$((StandbyCount + 1))
                ;;
            TIMEOUT)
                TimeoutCount=$((TimeoutCount + 1))
                ;;
        esac

        printf "%-10s %-36s %-9s %s\n" "$(basename "$Dev")" "$Model" "$Status" "$Reason"
        DriveCount=$((DriveCount + 1))
    done < <(timeout 10 smartctl --scan-open 2>/dev/null || true)

    if [[ $DriveCount -eq 0 ]]; then
        echo "(No SMART-capable SATA/SAS storage devices detected)"
    fi

    echo
    echo "NVME STORAGE (IF PRESENT):"
    echo "------------------------------------------------------------"

    NvmeCount=0

    for Dev in /dev/nvme*n1; do
        [[ -b "$Dev" ]] || continue
        NvmeCount=$((NvmeCount + 1))

        Result="$(classifyDevice "$Dev")"
        Status="${Result%%|*}"
        Reason="${Result#*|}"

        case "$Status" in
            PASS)
                PassCount=$((PassCount + 1))
                ;;
            SUSPECT)
                SuspectCount=$((SuspectCount + 1))
                ;;
            FAIL)
                FailCount=$((FailCount + 1))
                ;;
            STANDBY)
                StandbyCount=$((StandbyCount + 1))
                ;;
            TIMEOUT)
                TimeoutCount=$((TimeoutCount + 1))
                ;;
        esac

        printf "%-10s %-9s %s\n" "$(basename "$Dev")" "$Status" "$Reason"
    done

    if [[ $NvmeCount -eq 0 ]]; then
        echo "(No NVMe storage devices detected)"
    fi

    echo

    if [[ $FailCount -gt 0 || $TimeoutCount -gt 0 ]]; then
        echo "Summary: ALERT: $FailCount failed, $TimeoutCount timeout, $SuspectCount suspect, $StandbyCount standby"
    elif [[ $SuspectCount -gt 0 ]]; then
        echo "Summary: ALERT: $SuspectCount suspect storage device(s), $StandbyCount standby"
    elif [[ $StandbyCount -gt 0 ]]; then
        echo "Summary: OK: $PassCount passed, $StandbyCount standby/not checked"
    else
        echo "Summary: OK: all detected storage devices passed"
    fi
} > "$TMP_FILE"

mv "$TMP_FILE" "$CACHE_FILE"
chmod 644 "$CACHE_FILE"
cat "$CACHE_FILE"
EOF

sudo chmod 755 /etc/update-motd.d/90-smart-health
