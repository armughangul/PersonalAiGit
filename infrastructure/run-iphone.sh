#!/bin/bash
# Build and launch the debug iPhone project. Optional local bridge secrets stay off the command line.
set -eo pipefail
cd "$(dirname "$0")/.."
: "${DEVICE_ID:?Set DEVICE_ID to the paired iPhone identifier from xcrun devicectl list devices}"
: "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to your personal signing team}"
if [[ "${1:-}" != "--built" ]]; then
  xcodebuild -project apps/ios/LIVORA.xcodeproj -scheme LIVORA -configuration Debug \
    -destination "platform=iOS,id=$DEVICE_ID" -derivedDataPath .local/Device \
    -allowProvisioningUpdates DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" build
fi
app=.local/Device/Build/Products/Debug-iphoneos/LIVORA.app
bundle_id="$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")"
codesign --verify --deep --strict "$app"
codesign -dv --verbose=4 "$app" 2>&1 | grep -x "TeamIdentifier=$DEVELOPMENT_TEAM" >/dev/null
xcrun devicectl device install app --device "$DEVICE_ID" "$app" --timeout 120
args=()
if [[ "${VERIFY_DEMO:-}" == 1 ]]; then args=(-previewDemo -verifyDevice); fi
if [[ "${USE_LAB:-}" == 1 ]]; then
  [[ "$(stat -f '%Lp' .local/bridge.json)" == 600 ]]
  export DEVICECTL_CHILD_LIVORA_LAB="$(cat .local/bridge.json)"
fi
xcrun devicectl device process launch --device "$DEVICE_ID" --terminate-existing --timeout 40 "$bundle_id" -- "${args[@]}"
