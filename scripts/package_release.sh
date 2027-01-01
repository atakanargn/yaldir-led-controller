#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${VERSION:-1.1.0}"
VERSION="${VERSION#v}"
ARCH_LABEL="$(uname -m)"
# Releases are signed ad hoc: a personal certificate would publish its owner's e-mail address.
BUILD_ARGS=(--adhoc)

for arg in "$@"; do
    case "$arg" in
        --universal)
            ARCH_LABEL="universal"
            BUILD_ARGS+=(--universal)
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

DIST_DIR="${ROOT_DIR}/dist"
STAGE_DIR="${DIST_DIR}/dmg-stage"
BASE_NAME="Yaldir-${VERSION}-macos-${ARCH_LABEL}"
DMG_PATH="${DIST_DIR}/${BASE_NAME}.dmg"
ZIP_PATH="${DIST_DIR}/${BASE_NAME}.zip"

cd "${ROOT_DIR}"

echo "==> Step 1/4: Building release Yaldir.app..."
VERSION="${VERSION}" "${ROOT_DIR}/build_app.sh" "${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"}"

echo "==> Step 2/4: Creating ZIP archive..."
rm -rf "${DIST_DIR}"
mkdir -p "${STAGE_DIR}"
ditto -c -k --sequesterRsrc --keepParent "${ROOT_DIR}/Yaldir.app" "${ZIP_PATH}"

echo "==> Step 3/4: Creating compressed DMG installer..."
cp -R "${ROOT_DIR}/Yaldir.app" "${STAGE_DIR}/Yaldir.app"
ln -s /Applications "${STAGE_DIR}/Applications"

hdiutil create \
    -volname "Yaldir ${VERSION}" \
    -srcfolder "${STAGE_DIR}" \
    -ov \
    -format ULMO \
    "${DMG_PATH}" >/dev/null

rm -rf "${STAGE_DIR}"

echo "==> Step 4/4: Generating SHA-256 checksums..."
(
    cd "${DIST_DIR}"
    shasum -a 256 "${BASE_NAME}.dmg" "${BASE_NAME}.zip" > SHA256SUMS.txt
)

echo "==> Release artifacts ready in ${DIST_DIR}:"
ls -lh "${DIST_DIR}"
cat "${DIST_DIR}/SHA256SUMS.txt"
