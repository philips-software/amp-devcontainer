#!/usr/bin/env bash

set -Eeuo pipefail

validate_snapshot() {
    local snapshot=${1:?}
    if [[ ! "${snapshot}" =~ ^[0-9]{8}T[0-9]{6}Z$ ]] ||
        ! date -u -d "${snapshot:0:4}-${snapshot:4:2}-${snapshot:6:2} ${snapshot:9:2}:${snapshot:11:2}:${snapshot:13:2}" > /dev/null 2>&1; then
        echo "error: invalid Ubuntu snapshot timestamp: ${snapshot}" >&2
        return 1
    fi
}

snapshot_version() {
    local package=${1:?}
    local version best="" versions
    versions=$(apt-cache madison "${package}") || return
    while IFS="|" read -r _ version _; do
        version="${version//[[:space:]]/}"
        [[ -n "${version}" ]] || continue
        if [[ -z "${best}" ]] || dpkg --compare-versions "${version}" gt "${best}"; then
            best="${version}"
        fi
    done <<< "${versions}"
    if [[ -z "${best}" ]]; then
        echo "error: ${package} is absent from the configured Ubuntu snapshot" >&2
        return 1
    fi
    printf '%s\n' "${best}"
}

check_base_compatibility() {
    local package installed available status packages
    packages=$(dpkg-query -W -f='${binary:Package}\t${Version}\t${db:Status-Status}\n') || return
    while IFS=$'\t' read -r package installed status; do
        [[ "${status}" == installed ]] || continue
        available=$(snapshot_version "${package}") || return
        if dpkg --compare-versions "${installed}" gt "${available}"; then
            echo "error: base package ${package}=${installed} is newer than snapshot version ${available}; advance the snapshot or defer the base-image update" >&2
            return 1
        fi
    done <<< "${packages}"
}

configure_snapshot() {
    local snapshot=${1:?}
    validate_snapshot "${snapshot}"
    if [[ "${EUID}" != 0 ]]; then
        echo "error: configuring Ubuntu snapshots requires root" >&2
        return 1
    fi
    sed -i -E \
        "s|^URIs:.*|URIs: https://snapshot.ubuntu.com/ubuntu/${snapshot}/|" \
        /etc/apt/sources.list.d/ubuntu.sources
    cat > /etc/apt/apt.conf.d/50snapshot <<'EOF'
Acquire::Retries "3";
Acquire::http::Timeout "60";
Acquire::https::Timeout "60";
APT::Update::Error-Mode "any";
EOF
    printf '%s\n' "${snapshot}" > /etc/apt/ubuntu-snapshot
    apt-get update
    check_base_compatibility
    DEBIAN_FRONTEND=noninteractive apt-get upgrade -y --with-new-pkgs --no-remove
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    configure_snapshot "$@"
fi
