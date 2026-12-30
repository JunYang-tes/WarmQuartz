#!/usr/bin/env bash
# Build Aurora Face for a device and launch it in the Connect IQ simulator.

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

SDK_ARG=""
OUT="bin/AuroraFace.prg"
KEY="developer_key.der"
TYPE_CHECK="3"
RELEASE=0
DEVICE=""

usage() {
    cat <<'EOF'
Usage: scripts/run.sh [options] DEVICE

Builds the watch face for DEVICE and runs it with monkeydo in the Connect IQ
simulator. Device definitions must be installed in the SDK (SDK Manager >
Devices), otherwise monkeyc/monkeydo report an unknown device.

Options:
  --sdk DIR          Connect IQ SDK directory (default: auto-detect)
  --out FILE         Output .prg path (default: bin/AuroraFace.prg)
  --key FILE         Developer signing key (.der), created if missing
  --type-check N     Type checker level 0-3 (default: 3)
  --release          Build a release binary
  -h, --help         Show this help

Example:
  scripts/run.sh fenix7
  make run DEVICE=fenix7
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --sdk)        SDK_ARG="${2:-}"; shift 2 ;;
        --out)        OUT="${2:-}"; shift 2 ;;
        --key)        KEY="${2:-}"; shift 2 ;;
        --type-check) TYPE_CHECK="${2:-}"; shift 2 ;;
        --release)    RELEASE=1; shift ;;
        -h|--help)    usage; exit 0 ;;
        -*)           die "unknown option: $1 (try --help)" ;;
        *)            DEVICE="$1"; shift ;;
    esac
done

[ -n "${DEVICE}" ] || die "no device specified. Example: scripts/run.sh fenix7 (or 'make run DEVICE=fenix7')"

SDK="$(find_sdk "${SDK_ARG}")" || die "Connect IQ SDK not found. Set CONNECTIQ_HOME or pass --sdk DIR."

[ -x "${SDK}/bin/monkeydo" ] || die "monkeydo not found in SDK: ${SDK}/bin/monkeydo"

BUILD_ARGS=(--sdk "${SDK}" --device "${DEVICE}" --out "${OUT}" --key "${KEY}" --type-check "${TYPE_CHECK}")
if [ "${RELEASE}" -eq 1 ]; then
    BUILD_ARGS+=(--release)
fi

"${SCRIPT_DIR}/build.sh" "${BUILD_ARGS[@]}"

# Resolve relative output paths against the project root so monkeydo is
# called with an unambiguous path.
case "${OUT}" in
    /*) OUT_PATH="${OUT}" ;;
    *)  OUT_PATH="${PROJECT_ROOT}/${OUT}" ;;
esac

# monkeydo only pushes the app to an already-running simulator, so make sure
# the simulator is up (start it detached if needed) and wait for its control
# port to accept connections.
SIMULATOR_BIN="${SDK}/bin/simulator"
simulator_ready() {
    if command -v ss >/dev/null 2>&1; then
        ss -ltnp 2>/dev/null | grep -q '"simulator"'
    else
        pgrep -x simulator >/dev/null 2>&1
    fi
}

if ! pgrep -x simulator >/dev/null 2>&1; then
    [ -x "${SIMULATOR_BIN}" ] || die "simulator not found in SDK: ${SIMULATOR_BIN}"
    info "Starting Connect IQ simulator ..."
    if command -v setsid >/dev/null 2>&1; then
        nohup setsid "${SIMULATOR_BIN}" >/dev/null 2>&1 &
    else
        nohup "${SIMULATOR_BIN}" >/dev/null 2>&1 &
    fi
    disown 2>/dev/null || true
fi

if ! simulator_ready; then
    info "Waiting for simulator to be ready ..."
    READY=0
    for _ in $(seq 1 40); do
        if simulator_ready; then
            READY=1
            break
        fi
        sleep 0.5
    done
    if [ "${READY}" -ne 1 ]; then
        die "Connect IQ simulator did not start. Launch it manually in a graphical session: ${SIMULATOR_BIN}"
    fi
fi

info "Launching app in simulator for device: ${DEVICE}"
exec "${SDK}/bin/monkeydo" "${OUT_PATH}" "${DEVICE}"
