#!/usr/bin/env bash
# Build Aurora Face with the Connect IQ compiler (monkeyc).

set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

SDK_ARG=""
DEVICE=""
OUT="bin/AuroraFace.prg"
KEY="developer_key.der"
TYPE_CHECK="3"
RELEASE=0
KEY_ONLY=0
CLEAN=0

usage() {
    cat <<'EOF'
Usage: scripts/build.sh [options]

Options:
  --sdk DIR          Connect IQ SDK directory (default: auto-detect, see README)
  --device ID        Target device id, e.g. fenix7 (requires device files in the SDK).
                     Without --device, monkeyc builds with the SDK default target
                     and performs full syntax/type checking.
  --out FILE         Output .prg path (default: bin/AuroraFace.prg)
  --key FILE         Developer signing key (.der). Created if missing.
                     (default: developer_key.der)
  --type-check N     Type checker level: 0 off, 1 gradual, 2 informative, 3 strict
                     (default: 3)
  --release          Build a release (optimized) binary
  --key-only         Only make sure the developer key exists, then exit
  --clean            Remove the build output directory (bin/) and exit
  -h, --help         Show this help

Examples:
  scripts/build.sh
  scripts/build.sh --device fenix7 --release
  CONNECTIQ_HOME=/opt/connectiq-sdk scripts/build.sh
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --sdk)        SDK_ARG="${2:-}"; shift 2 ;;
        --device)     DEVICE="${2:-}"; shift 2 ;;
        --out)        OUT="${2:-}"; shift 2 ;;
        --key)        KEY="${2:-}"; shift 2 ;;
        --type-check) TYPE_CHECK="${2:-}"; shift 2 ;;
        --release)    RELEASE=1; shift ;;
        --key-only)   KEY_ONLY=1; shift ;;
        --clean)      CLEAN=1; shift ;;
        -h|--help)    usage; exit 0 ;;
        *)            die "unknown option: $1 (try --help)" ;;
    esac
done

cd "${PROJECT_ROOT}"

if [ "${CLEAN}" -eq 1 ]; then
    rm -rf bin
    info "Removed build directory: bin/"
    exit 0
fi

# Resolve the key relative to the project root unless it is absolute.
case "${KEY}" in
    /*) KEY_PATH="${KEY}" ;;
    *)  KEY_PATH="${PROJECT_ROOT}/${KEY}" ;;
esac

if [ "${KEY_ONLY}" -eq 1 ]; then
    ensure_key "${KEY_PATH}"
    exit 0
fi

SDK="$(find_sdk "${SDK_ARG}")" || die "Connect IQ SDK not found.
Set CONNECTIQ_HOME (or CONNECTIQ_SDK) to your SDK directory, pass --sdk DIR / 'make SDK=DIR',
or install the SDK through Garmin SDK Manager."

[ -x "${SDK}/bin/monkeyc" ] || die "monkeyc not found in SDK: ${SDK}/bin/monkeyc"
command -v java >/dev/null 2>&1 || die "Java not found in PATH. The Connect IQ compiler requires a JRE/JDK."

ensure_key "${KEY_PATH}"

mkdir -p "$(dirname "${OUT}")"

CMD=(
    "${SDK}/bin/monkeyc"
    -f monkey.jungle
    -o "${OUT}"
    -y "${KEY_PATH}"
    -l "${TYPE_CHECK}"
    -w
)

if [ -n "${DEVICE}" ]; then
    CMD+=(-d "${DEVICE}")
fi
if [ "${RELEASE}" -eq 1 ]; then
    CMD+=(-r)
fi

info "SDK:    ${SDK}"
info "Output: ${OUT}"
if [ -n "${DEVICE}" ]; then
    info "Device: ${DEVICE}"
else
    info "Device: (none - syntax/type check build with SDK default target)"
fi
info "Running monkeyc ..."

"${CMD[@]}"

info "Build finished: ${OUT}"
