#!/usr/bin/env bash
# Verifies the slim App Store / TestFlight build (BUNDLE_ALL_CONTENT=0):
# compiles #if !BUNDLE_ALL_CONTENT Swift code, checks bundled vs excluded media,
# and verifies the slim unsigned IPA is well under 100 MB.
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ALL_CONTENT=0 scripts/gen-project.sh

mkdir -p build
dd=build/dd-slim
set +e
xcodebuild build -project GroovelineHeadliner.xcodeproj -scheme GroovelineHeadliner -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$dd" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}" \
  2>&1 | tee build/xcodebuild-slim.log
status=${PIPESTATUS[0]}
set -e
scripts/annotate-errors.sh build/xcodebuild-slim.log
[ "$status" -eq 0 ] || exit "$status"

app="$dd/Build/Products/Release-iphoneos/GroovelineHeadliner.app"

# Required free/core files must exist in the slim bundle.
for must in PrivacyInfo.xcprivacy tracks.json scenes.json menu-loop.m4a title-floor.jpg jingle.m4a bag-01.m4a room-bedroom.jpg \
  opening-01.m4a room-meridian.jpg room-meridian-nodding.mp4 room-meridian-dancing.mp4 room-meridian-nuts.mp4; do
  [ -f "$app/$must" ] || { echo "::error title=slim-bundle::Missing required free asset in slim bundle: $must"; exit 1; }
done

# Paid chapters 3-12 files must NOT be in the slim bundle.
for must_not in white-label.m4a baptista-01.mp4; do
  if [ -f "$app/$must_not" ]; then
    echo "::error title=slim-bundle::Paid asset leaked into slim bundle: $must_not"
    exit 1
  fi
done

rm -rf build/ipa-slim
mkdir -p build/ipa-slim/Payload
cp -R "$app" build/ipa-slim/Payload/
(cd build/ipa-slim && zip -qry ../GroovelineHeadliner-slim-unsigned.ipa Payload)
ls -lh build/GroovelineHeadliner-slim-unsigned.ipa

bytes=$(stat -f%z build/GroovelineHeadliner-slim-unsigned.ipa 2>/dev/null || stat -c%s build/GroovelineHeadliner-slim-unsigned.ipa)
mb=$(python3 -c "print(f'{$bytes / 1000000:.1f}')")
echo "Slim IPA size: $bytes bytes (${mb} MB)"
if [ "$bytes" -ge 104857600 ]; then
  echo "::error title=slim-size::Slim IPA exceeded 100 MiB ($bytes bytes)"
  exit 1
fi
