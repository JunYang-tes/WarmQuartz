#!/usr/bin/env bash
# Shared helpers for the Aurora Face build scripts.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

die() {
    echo "error: $*" >&2
    exit 1
}

info() {
    echo "==> $*"
}

# Locate the Connect IQ SDK directory (the one containing bin/monkeyc).
#
# Search order:
#   1. explicit argument (--sdk / make SDK=...)
#   2. $CONNECTIQ_HOME
#   3. $CONNECTIQ_SDK
#   4. ~/.Garmin/ConnectIQ/Sdk
#   5. versioned SDKs under ~/.Garmin/ConnectIQ/Sdks (Linux)
#      and ~/Library/Application Support/Garmin/ConnectIQ/Sdks (macOS)
#
# Both a direct SDK directory and a parent directory containing versioned SDK
# folders are accepted.
find_sdk() {
    local explicit="${1:-}"
    local candidate
    local sub
    local latest

    for candidate in \
        "${explicit}" \
        "${CONNECTIQ_HOME:-}" \
        "${CONNECTIQ_SDK:-}" \
        "${HOME}/.Garmin/ConnectIQ/Sdk" \
        "${HOME}/.Garmin/ConnectIQ/Sdks" \
        "${HOME}/Library/Application Support/Garmin/ConnectIQ/Sdks"; do

        [ -n "${candidate}" ] || continue
        [ -d "${candidate}" ] || continue

        if [ -x "${candidate}/bin/monkeyc" ]; then
            (cd "${candidate}" && pwd)
            return 0
        fi

        # Parent directory containing versioned SDK folders: pick the newest.
        latest=""
        for sub in "${candidate}"/*/bin/monkeyc; do
            [ -x "${sub}" ] || continue
            latest="$(dirname "$(dirname "${sub}")")"
        done
        if [ -n "${latest}" ]; then
            (cd "${latest}" && pwd)
            return 0
        fi
    done

    return 1
}

# Create a self-signed developer key if it does not exist yet.
# Produces <name>.pem (private, PKCS#8) and <name>.der (signing key for monkeyc -y).
ensure_key() {
    local key_path="$1"
    local pem_path

    if [ -f "${key_path}" ]; then
        return 0
    fi

    command -v openssl >/dev/null 2>&1 \
        || die "openssl is required to generate a developer key. Install openssl or provide an existing key with --key <file.der>."

    case "${key_path}" in
        *.der) pem_path="${key_path%.der}.pem" ;;
        *)     pem_path="${key_path}.pem" ;;
    esac

    mkdir -p "$(dirname "${key_path}")"
    info "Generating developer signing key: ${key_path}"
    openssl genrsa -out "${pem_path}" 4096 >/dev/null 2>&1
    openssl pkcs8 -topk8 -inform PEM -outform DER -in "${pem_path}" -out "${key_path}" -nocrypt
    chmod 600 "${pem_path}" "${key_path}"
    info "Key created: ${key_path} (keep it private; it is ignored by git)"
}
