#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TEAM_ID="${DEVELOPMENT_TEAM:-999ZM98R73}"
BUNDLE_ID="${IOS_BUNDLE_ID:-com.atakanargn.yaldir.ios}"
DERIVED_DIR="${ROOT_DIR}/.build/ios-derived"

cd "${ROOT_DIR}"

echo "==> Generating full-bleed iOS AppIcon..."
swift scripts/generate_icon.swift .build/Yaldir.iconset assets/yaldir-logo.png iOS/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png

echo "==> Generating Yaldir-iOS.xcodeproj..."
DEVELOPMENT_TEAM="${TEAM_ID}" IOS_BUNDLE_ID="${BUNDLE_ID}" python3 scripts/generate_ios_project.py

# Discover paired iPhone via devicectl JSON (handles spaces/localized names reliably)
DEV_JSON="${ROOT_DIR}/.build/ios_devices.json"
mkdir -p "${ROOT_DIR}/.build"
xcrun devicectl list devices --json-output "${DEV_JSON}" >/dev/null

read -r COREDEVICE_ID DEVICE_UDID DEVICE_NAME < <(python3 - "${DEV_JSON}" << 'PY'
import json, sys
data = json.load(open(sys.argv[1]))
devices = data.get("result", {}).get("devices", [])
for d in devices:
    hw = d.get("hardwareProperties", {})
    if hw.get("platform") == "iOS":
        cid = d.get("identifier", "")
        udid = hw.get("udid", "")
        name = d.get("deviceProperties", {}).get("name", "iPhone").replace(" ", "_")
        print(cid, udid, name)
        sys.exit(0)
print("", "", "")
PY
)

DEVICE_UDID="${IOS_UDID:-${DEVICE_UDID}}"
COREDEVICE_ID="${IOS_COREDEVICE_ID:-${COREDEVICE_ID}}"

if [[ -z "${DEVICE_UDID}" ]]; then
    echo "ERROR: No paired physical iPhone found. Connect iPhone and unlock it." >&2
    exit 1
fi

echo "==> Building Release YaldirIOS for ${DEVICE_NAME} (UDID: ${DEVICE_UDID})..."
xcodebuild \
    -project "${ROOT_DIR}/Yaldir-iOS.xcodeproj" \
    -scheme YaldirIOS \
    -configuration Release \
    -sdk iphoneos \
    -destination "id=${DEVICE_UDID}" \
    -derivedDataPath "${DERIVED_DIR}" \
    -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="${TEAM_ID}" \
    PRODUCT_BUNDLE_IDENTIFIER="${BUNDLE_ID}" \
    build

APP_PATH="${DERIVED_DIR}/Build/Products/Release-iphoneos/Yaldir.app"
if [[ ! -d "${APP_PATH}" ]]; then
    echo "ERROR: Built iOS app not found at ${APP_PATH}" >&2
    exit 1
fi

echo "==> Installing Yaldir.app onto ${DEVICE_NAME} (${COREDEVICE_ID})..."
xcrun devicectl device install app --device "${COREDEVICE_ID}" "${APP_PATH}"

echo "==> Launching ${BUNDLE_ID} on ${DEVICE_NAME}..."
xcrun devicectl device process launch --device "${COREDEVICE_ID}" "${BUNDLE_ID}" || true

echo "==> iOS deployment complete: ${APP_PATH}"
