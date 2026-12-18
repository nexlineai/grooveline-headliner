#!/usr/bin/env bash
# Real gameplay clips for the App Preview: the app in the iOS Simulator, screen recorded per night (no audio: the simulator records none).
# Into build/clips/ with log.txt. Run `xcodegen generate` first. Started by .github/workflows/preview-clips.yml
# (a `preview-clips-*` tag). The launch arguments it uses (-shotFullNight, -shotLiftAt, -shotMix) do nothing without it.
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

clip() { # name, seconds to record, launch arguments... Never fails the run: a log goes next to the clips.
  local name=$1 secs=$2; shift 2
  set +e
  echo "== $name" >> build/clips/log.txt
  # The recorder starts FIRST and the app is launched only once it says "Recording started" (run 3 lost
  # three clips: a SIGINT that comes before that kills it, exit -2). Python stops it with SIGINT (a
  # background job of a non-interactive bash ignores `kill -INT`: run 1 hung on it). One retry.
  python3 - "$udid" "build/clips/$name.mp4" "$secs" "$bundle" -unlockAll 1 "$@" >> build/clips/log.txt 2>&1 <<'PY'
import signal, subprocess, sys, threading, time
udid, out, secs, bundle, args = sys.argv[1], sys.argv[2], float(sys.argv[3]), sys.argv[4], sys.argv[5:]
for attempt in (1, 2):
    subprocess.run(["xcrun", "simctl", "terminate", udid, bundle], capture_output=True)
    p = subprocess.Popen(["xcrun", "simctl", "io", udid, "recordVideo", "--codec", "h264", "--force", out],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    started = threading.Event()
    def pump():
        for line in p.stdout:
            print(line.rstrip(), flush=True)
            if "Recording started" in line:
                started.set()
    reader = threading.Thread(target=pump, daemon=True)
    reader.start()
    if not started.wait(45):
        print("recorder never started, attempt", attempt, flush=True)
        p.kill(); p.wait()
        continue
    launched = time.time()
    subprocess.run(["xcrun", "simctl", "launch", udid, bundle] + args)
    time.sleep(secs)
    p.send_signal(signal.SIGINT)
    try:
        p.wait(timeout=90)
    except subprocess.TimeoutExpired:
        p.kill(); p.wait()
    reader.join(5)
    subprocess.run(["xcrun", "simctl", "terminate", udid, bundle], capture_output=True)
    print("recorder exit", p.returncode, "attempt", attempt, flush=True)
    if p.returncode == 0:
        break
PY
  ls -la "build/clips/$name.mp4" >> build/clips/log.txt 2>&1
  [ -s "build/clips/$name.mp4" ] || echo "::warning title=clip::$name.mp4 missing or empty"
  set -e
}

# Warm-up: the first launch on a fresh simulator is slow and starts in portrait.
xcrun simctl launch "$udid" "$bundle" -unlockAll 1 -screen booth
sleep 8
xcrun simctl terminate "$udid" "$bundle" || true

# Every clip: the night at its full length (-shotFullNight: no request, remark or mishap in the first
# minute), both records turning (-demo). Three kinds:
#   lift: the room dances, then goes nuts at second 9 and Tó says the venue's "nuts" line;
#   mix:  a hands-free blend from second 3 (BoothScene.shotMix) and Tó's "clean" line after it;
#   room: the crowd at its peak, no line (the start line is over after ~4 s).
N="-screen night -demo 1 -shotFullNight 1"
LIFT="-shotEnergy 0.9 -shotLiftAt 9"
MIX="-shotEnergy 0.9 -shotMix 3"
ROOM="-shotEnergy 0.9"
clip boat      16 $N -night boat-party   $LIFT
clip berlin    16 $N -night berlin-night $LIFT
clip cavepeak  18 $N -night friday-cave  $MIX
clip meridian  18 $N -night meridian     $MIX
clip tent      12 $N -night tent-rain    $ROOM
clip forest    12 $N -night forest-stage $ROOM
clip festival  12 $N -night sunset-slot  $ROOM
clip ibiza     16 $N -night ibiza-night  $LIFT
clip field     16 $N -night three-pm     $LIFT
