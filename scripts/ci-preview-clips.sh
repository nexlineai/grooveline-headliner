#!/usr/bin/env bash
# Real gameplay clips for the App Preview: the app in the iOS Simulator, screen recorded per night (no audio: the simulator records none).
# the "iPhone with Dynamic Island (large)" set), JPEG without alpha, into build/clips/.
# Run `xcodegen generate` first. Started by .github/workflows/store-shots.yml (a `store-shots-*` tag).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/clips; : > build/clips/log.txt
bundle=org.grooveline.headliner
dd=build/dd-clips

set +e
xcodebuild build -project GroovelineHeadliner.xcodeproj -scheme GroovelineHeadliner -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$dd" \
  CODE_SIGNING_ALLOWED=NO CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}" \
  2>&1 | tee build/xcodebuild-clips.log
status=${PIPESTATUS[0]}
set -e
scripts/annotate-errors.sh build/xcodebuild-clips.log
[ "$status" -eq 0 ] || exit "$status"
app="$dd/Build/Products/Debug-iphonesimulator/GroovelineHeadliner.app"

# Newest iOS runtime, the newest "Pro Max" iPhone on it.
udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys, re
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not m:
        continue
    version = (int(m.group(1)), int(m.group(2)))
    for d in devices:
        name = d["name"]
        if not (name.startswith("iPhone") and name.endswith("Pro Max")):
            continue
        key = (version, name)
        if best is None or key > best[0]:
            best = (key, d["udid"], name, runtime)
if best is None:
    sys.exit("no Pro Max iPhone simulator on this runner")
print(best[1])
print(best[2], best[3], file=sys.stderr)
')
echo "simulator: $udid"
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$app"

clip() { # name, launch arguments... (a few seconds of load, then 9 s recorded). Never fails the run: a log goes next to the clips.
  local name=$1; shift
  set +e
  xcrun simctl launch "$udid" "$bundle" -unlockAll 1 "$@" >> build/clips/log.txt 2>&1
  sleep 6
  # Python stops the recorder with SIGINT: a background job of a non-interactive bash ignores `kill -INT` (run 1 hung on it).
  python3 - "$udid" "build/clips/$name.mp4" >> build/clips/log.txt 2>&1 <<'PY'
import signal, subprocess, sys, time
p = subprocess.Popen(["xcrun", "simctl", "io", sys.argv[1], "recordVideo", "--codec", "h264", "--force", sys.argv[2]])
time.sleep(9)
p.send_signal(signal.SIGINT)
try:
    p.wait(timeout=40)
except subprocess.TimeoutExpired:
    p.kill()
print("recorder exit", p.returncode)
PY
  xcrun simctl terminate "$udid" "$bundle" >> build/clips/log.txt 2>&1
  { echo "== $name"; ls -la "build/clips/$name.mp4"; } >> build/clips/log.txt 2>&1
  [ -s "build/clips/$name.mp4" ] || echo "::warning title=clip::$name.mp4 missing or empty"
  set -e
}

# Warm-up: the first launch on a fresh simulator is slow and starts in portrait.
xcrun simctl launch "$udid" "$bundle" -unlockAll 1 -screen booth
sleep 8
xcrun simctl terminate "$udid" "$bundle" || true

E=0.9
clip berlin   -screen night -night berlin-night -demo 1 -shotEnergy $E
clip ibiza    -screen night -night ibiza-night -demo 1 -shotEnergy $E
clip boat     -screen night -night boat-party -demo 1 -shotEnergy $E
clip festival -screen night -night sunset-slot -demo 1 -shotEnergy $E
clip forest   -screen night -night forest-stage -demo 1 -shotEnergy $E
clip tent     -screen night -night tent-rain -demo 1 -shotEnergy $E
clip cavepeak -screen night -night friday-cave -demo 1 -shotEnergy $E
clip meridian -screen night -night meridian -demo 1 -shotEnergy $E
clip field    -screen night -night three-pm -demo 1 -shotEnergy $E
clip garage   -screen night -night garage-party -demo 1 -shotEnergy $E
