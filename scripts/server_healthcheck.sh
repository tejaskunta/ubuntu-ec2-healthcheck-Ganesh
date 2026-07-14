#!/usr/bin/env bash
set -uo pipefail

TIMESTAMP="$(date '+%Y%m%d_%H%M%S')"
HOSTNAME_VALUE="$(hostname -s 2>/dev/null || hostname)"
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT_DIR="${BASE_DIR}/reports"
REPORT_FILE="${REPORT_DIR}/healthcheck_${HOSTNAME_VALUE}_${TIMESTAMP}.txt"

mkdir -p "${REPORT_DIR}"

section() {
    printf '\n========================================\n'
    printf '%s\n' "$1"
    printf '========================================\n'
}

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

run_check() {
    local description="$1"
    shift
    printf '\n--- %s ---\n' "${description}"
    if "$@"; then
        return 0
    else
        local exit_code=$?
        printf 'Command failed with exit code: %s\n' "${exit_code}"
        return 0
    fi
}

generate_report() {
    section "REPORT INFORMATION"
    printf 'Generated at : %s\n' "$(date --iso-8601=seconds)"
    printf 'Hostname     : %s\n' "${HOSTNAME_VALUE}"
    printf 'Current user : %s\n' "$(whoami)"
    printf 'Report file  : %s\n' "${REPORT_FILE}"

    section "OPERATING SYSTEM"
    run_check "OS release" cat /etc/os-release
    run_check "Kernel" uname -a
    run_check "Hostname details" hostnamectl
    run_check "System uptime" uptime

    section "CPU"
    run_check "CPU information" lscpu
    run_check "Load average" cat /proc/loadavg

    section "MEMORY"
    run_check "Memory utilization" free -h
    run_check "Detailed memory information" cat /proc/meminfo

    section "STORAGE"
    run_check "Filesystem utilization" df -hT
    run_check "Inode utilization" df -ih
    run_check "Block devices" lsblk
    run_check "Mounted filesystems" findmnt

    section "NETWORK"
    run_check "IP addresses" ip address
    run_check "Routing table" ip route
    if command_exists resolvectl; then
        run_check "DNS configuration" resolvectl status
    else
        run_check "DNS resolver file" cat /etc/resolv.conf
    fi
    run_check "Connectivity to public IP" ping -c 4 -W 2 8.8.8.8
    run_check "DNS resolution test" getent hosts github.com
    if command_exists ss; then
        run_check "Listening ports" ss -tulpn
    fi

    section "SERVICES"
    if command_exists systemctl; then
        run_check "Running services" systemctl --type=service --state=running
        run_check "Failed services" systemctl --failed --no-pager
    fi

    section "PROCESSES"
    run_check "Top CPU-consuming processes" bash -c "ps aux --sort=-%cpu | head -n 11"
    run_check "Top memory-consuming processes" bash -c "ps aux --sort=-%mem | head -n 11"

    section "LOGIN INFORMATION"
    run_check "Current logged-in users" who
    run_check "Recent login history" bash -c "last -n 10"

    section "SYSTEM WARNINGS AND ERRORS"
    if command_exists journalctl; then
        run_check "Recent priority errors" journalctl -p err -n 50 --no-pager
    fi

    section "PACKAGE UPDATE STATUS"
    run_check "Upgradable packages" bash -c "apt list --upgradable 2>/dev/null"

    section "EC2 IAM ROLE CHECK"
    TOKEN="$(curl -sS -fail --connect-timeout 2 -X PUT -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' http://169.254.169.254/latest/api/token 2>/dev/null || true)"
    if [[ -n "${TOKEN}" ]]; then
        ROLE_NAME="$(curl -sS --fail --connect-timeout 2 -H "X-aws-ec2-metadata-token: ${TOKEN}" http://169.254.169.254/latest/meta-data/iam/security-credentials/ 2>/dev/null || true)"
        if [[ -n "${ROLE_NAME}" ]]; then
            printf 'IAM role attached: %s\n' "${ROLE_NAME}"
        else
            printf 'No IAM role information returned.\n'
        fi
    else
        printf 'EC2 metadata service unavailable or token request failed.\n'
    fi

    section "HEALTH SUMMARY"
    ROOT_USAGE="$(df -P / | awk 'NR==2 {gsub("%", "", $5); print $5}')"
    MEMORY_USAGE="$(free | awk '/Mem:/ {if ($2 > 0) {printf "%.0f", ($3/$2)*100} else {print 0}}')"
    FAILED_SERVICES=0
    if command_exists systemctl; then
        FAILED_SERVICES="$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
    fi

    printf 'Root filesystem usage: %s%%\n' "${ROOT_USAGE:-Unknown}"
    printf 'Memory usage         : %s%%\n' "${MEMORY_USAGE:-Unknown}"
    printf 'Failed services      : %s\n' "${FAILED_SERVICES:-Unknown}"

    OVERALL_STATUS="HEALTHY"
    if [[ "${ROOT_USAGE:-0}" -ge 85 ]]; then OVERALL_STATUS="WARNING"; fi
    if [[ "${MEMORY_USAGE:-0}" -ge 90 ]]; then OVERALL_STATUS="WARNING"; fi
    if [[ "${FAILED_SERVICES:-0}" -gt 0 ]]; then OVERALL_STATUS="WARNING"; fi
    printf 'Overall status       : %s\n' "${OVERALL_STATUS}"
}

generate_report 2>&1 | tee "${REPORT_FILE}"
printf '\nHealth-check report generated successfully:\n%s\n' "${REPORT_FILE}"
