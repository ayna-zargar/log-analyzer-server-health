#!/bin/bash

LOG_FILE="logs/server.log"
REPORT_FILE="reports/log_report.txt"

mkdir -p reports

# Check whether the log file exists
if [[ ! -f "$LOG_FILE" ]]; then
    echo "Error: Log file not found: $LOG_FILE"
    exit 1
fi

# Log counts
FAILED_LOGINS=$(grep -icF "Failed login attempt" "$LOG_FILE")
WARNINGS=$(grep -cF " | WARN | " "$LOG_FILE")
ERRORS=$(grep -cF " | ERROR | " "$LOG_FILE")
CRITICAL=$(grep -cF " | CRITICAL | " "$LOG_FILE")

# Failed-login IPs and counts
FAILED_LOGIN_IPS=$(awk -F'|' '
    $8 ~ /Failed login attempt/ {
        gsub(/[[:space:]]/, "", $7)
        print $7
    }
' "$LOG_FILE")

FAILED_LOGIN_USING_IP=$(awk -F'|' '
    $8 ~ /Failed login attempt/ {
        gsub(/[[:space:]]/, "", $7)
        count[$7]++
    }
    END {
        for (ip in count)
            print ip, count[ip]
    }
' "$LOG_FILE")

# Slow requests: response time greater than 1000 ms
SLOW_REQUESTS=$(awk -F'|' '
    NF >= 8 && $6+0 > 1000 {print $6}
' "$LOG_FILE")

SLOW_REQUEST_COUNT=$(awk -F'|' '
    NF >= 8 && $6+0 > 1000 {count++}
    END {print count+0}
' "$LOG_FILE")

# HTTP status-code counts
HTTP_STATUS_CODE=$(awk -F'|' '
    NF >= 8 {
        gsub(/[[:space:]]/, "", $5)
        count[$5]++
    }
    END {
        for (code in count)
            print code, count[code]
    }
' "$LOG_FILE")

VALID_LOG_ENTRIES=$(awk -F'|' '
    NF >= 8 {count++}
    END {print count+0}
' "$LOG_FILE")

COUNT_5XX_RESPONSE=$(awk -F'|' '
    NF >= 8 {
        gsub(/[[:space:]]/, "", $5)
        if ($5 >= 500 && $5 <= 599)
            count++
    }
    END {print count+0}
' "$LOG_FILE")

SLOWEST_ENTRY=$(awk -F'|' '
    NF >= 8 && $6+0 > max {
        max = $6+0
        line = $0
    }
    END {print line}
' "$LOG_FILE")

# Server health
DISK_USAGE=$(df -h)
MEMORY_USAGE=$(free -h)
CPU_USAGE=$(top -bn1 | grep -m1 'Cpu(s)')
SYSTEM_UPTIME=$(uptime)
TOP_PROCESSES=$(ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6)

# Root filesystem usage warning
DISK_PERCENT=$(df / | awk 'NR==2 {gsub(/%/, "", $5); print $5}')

if [[ "$DISK_PERCENT" -ge 80 ]]; then
    DISK_WARNING="WARNING: Root filesystem usage is ${DISK_PERCENT}%"
else
    DISK_WARNING="Root filesystem usage is ${DISK_PERCENT}%"
fi

# Write report
{
    echo "----- LOG ANALYSIS REPORT -----"
    echo "Generated: $(date)"
    echo "Log file: $LOG_FILE"
    echo

    echo "Failed login attempts: $FAILED_LOGINS"
    echo "Warnings: $WARNINGS"
    echo "Errors: $ERRORS"
    echo "Critical messages: $CRITICAL"
    echo

    echo "Failed login IPs:"
    echo "$FAILED_LOGIN_IPS"
    echo

    echo "Failed logins by IP:"
    echo "$FAILED_LOGIN_USING_IP"
    echo

    echo "Slow requests (response time in ms):"
    echo "$SLOW_REQUESTS"
    echo "Slow request count: $SLOW_REQUEST_COUNT"
    echo

    echo "HTTP status-code counts:"
    echo "$HTTP_STATUS_CODE"
    echo

    echo "Valid log entries: $VALID_LOG_ENTRIES"
    echo "5xx responses: $COUNT_5XX_RESPONSE"
    echo

    echo "Slowest log entry:"
    echo "$SLOWEST_ENTRY"
    echo

    echo "----- DISK USAGE -----"
    echo "$DISK_USAGE"
    echo

    echo "----- MEMORY USAGE -----"
    echo "$MEMORY_USAGE"
    echo

    echo "----- DISK WARNING -----"
    echo "$DISK_WARNING"
    echo

    echo "----- CPU USAGE -----"
    echo "$CPU_USAGE"
    echo

    echo "----- SYSTEM UPTIME AND LOAD -----"
    echo "$SYSTEM_UPTIME"
    echo

    echo "----- TOP PROCESSES BY CPU -----"
    echo "$TOP_PROCESSES"

} > "$REPORT_FILE"

echo "Analysis complete. Report saved to $REPORT_FILE"
