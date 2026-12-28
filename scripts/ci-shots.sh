#!/usr/bin/env bash
# Runs the app in the iOS Simulator and photographs each screen into build/shots/.
# This is how the game gets looked at: nothing can be built or run on the Linux dev machine.
# Run `xcodegen generate` first.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/shots
bundle=org.grooveline.headliner
dd=build/dd-sim

set +e
xcodebuild build -project GroovelineHeadliner.xcodeproj -scheme GroovelineHeadliner -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$dd" \
  CODE_SIGNING_ALLOWED=NO CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}" \
  2>&1 | tee build/xcodebuild-sim.log
status=${PIPESTATUS[0]}
set -e
scripts/annotate-errors.sh build/xcodebuild-sim.log
[ "$status" -eq 0 ] || exit "$status"
app="$dd/Build/Products/Debug-iphonesimulator/GroovelineHeadliner.app"

# Newest iOS runtime; "iPhone": a plain one if there is one, "iPad": an 11-inch one if there is one.
pick() { xcrun simctl list devices available -j | python3 -c '
import json, sys, re
kind = sys.argv[1]
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not m:
        continue
    version = (int(m.group(1)), int(m.group(2)))
    for d in devices:
        name = d["name"]
        if not name.startswith(kind):
            continue
        plain = re.fullmatch(r"iPhone \d+", name) is not None or "11-inch" in name
        key = (version, plain, name)
        if best is None or key > best[0]:
            best = (key, d["udid"], name, runtime)
if best is None:
    sys.exit("no " + kind + " simulator on this runner")
print(best[1])
print(best[2], best[3], file=sys.stderr)
' "$1"; }
start() { # iPhone or iPad: `shot` works on the one started last
  udid=$(pick "$1")
  echo "simulator: $udid"
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b
  xcrun simctl install "$udid" "$app"
}
start iPhone

# Which shots run (build 18 Nov, Zé: 91 shots on every push is far too slow):
#  - SHOTS_MODE=full (a `full-shots-*` tag): all of them;
#  - otherwise only QUICK, plus any names in a `[shots: name name]` tag of the commit message
#    (read from the SHOTS_COMMIT_MESSAGE environment variable, never interpolated into a command).
QUICK=" title chapter-locked chapter3 paywall chapter2 booth lesson lesson-sync shop-night opening opening-end offer flow offer-first offer-again "
QUICK+="ipad-title ipad-chapter ipad-offer ipad-opening ipad-booth ipad-lesson ipad-night ipad-story ipad-studio "
if [[ "${SHOTS_MODE:-quick}" != full ]]; then
  if [[ "${SHOTS_COMMIT_MESSAGE:-}" =~ \[shots:\ ([a-z0-9\ -]+)\] ]]; then
    for n in ${BASH_REMATCH[1]}; do QUICK+="$n "; done
  fi
  echo "quick shots:$QUICK"
fi

shot() { # name, seconds to wait, launch arguments... (every chapter open unless -unlockAll is given)
  local name=$1 wait=$2; shift 2
  if [[ "${SHOTS_MODE:-quick}" != full && "$QUICK" != *" $name "* ]]; then return 0; fi
  if [[ " $* " == *" -unlockAll "* ]]; then
    xcrun simctl launch "$udid" "$bundle" "$@"
  else
    xcrun simctl launch "$udid" "$bundle" -unlockAll 1 "$@"
  fi
  sleep "$wait"
  xcrun simctl io "$udid" screenshot "build/shots/$name.png"
  xcrun simctl terminate "$udid" "$bundle" || true
}
shot title 6
shot title-new 5 -unlockAll 0
shot chapter 5 -screen chapter -demoProgress 1 -unlockAll 0
shot chapter-locked 5 -screen chapter -chapter 1 -unlockAll 0
shot chapter3 5 -screen chapter -chapter 3
# The offer at the door of chapter 3 (Debug-only -forceLocked / -shotPrice; also the IAP review screenshot).
shot paywall 5 -screen chapter -chapter 3 -forceLocked 1 -shotPrice '$4.99'
shot chapter2 5 -screen chapter -chapter 2
# The opening a new player gets from PLAY: the first step, and the crowd at the end of it. The offer after the first party.
shot opening 5 -screen lesson -lesson opening
shot opening-end 1 -screen lesson -lesson opening -lessonStep 3
shot offer 5 -screen offer -forceLocked 1 -shotPrice '$4.99'
shot booth 9 -screen booth -demo 1
shot lesson 6 -screen lesson
shot lesson2 6 -screen lesson -lesson on-the-phrase
shot lesson3 6 -screen lesson -lesson bass-swap
shot lesson4 6 -screen lesson -lesson in-your-ears
shot lesson-sync 6 -screen lesson -lesson sync-off
shot lesson-ear 6 -screen lesson -lesson by-ear
shot lesson-hold 6 -screen lesson -lesson hold-it
shot shop-night 10 -screen night -night saturday-shift -demo 1
shot chapter4 5 -screen chapter -chapter 4
shot lesson-long 6 -screen lesson -lesson long-blend
shot pub-night 10 -screen night -night empty-tuesday -demo 1
shot chapter5 5 -screen chapter -chapter 5
shot lesson-air 6 -screen lesson -lesson on-air
shot lesson-air-news 8 -screen lesson -lesson on-air -lessonStep 4
shot radio-night 10 -screen night -night thursday-show -demo 1
shot chapter6 5 -screen chapter -chapter 6
shot lesson-warm 6 -screen lesson -lesson warm-up
shot lesson-warm-pick 6 -screen lesson -lesson warm-up -lessonStep 2 -crate 1
shot cave-night 10 -screen night -night cave-warm-up -demo 1
shot story-nuno-door 5 -screen story -scene nuno
shot chapter7 5 -screen chapter -chapter 7
shot lesson-keys 6 -screen lesson -lesson keys
shot lesson-keys-pick 6 -screen lesson -lesson keys -lessonStep 4 -crate 1
shot friday-night 10 -screen night -night friday-cave -demo 1
shot story-helena 5 -screen story -scene helena
shot lesson-filter 6 -screen lesson -lesson filter -lessonStep 1
shot lesson-tempo 6 -screen lesson -lesson tempo -lessonStep 4
shot afterhours-night 10 -screen night -night afterhours -demo 1
shot story-vex 5 -screen story -scene vex
shot chapter8 5 -screen chapter -chapter 8
shot lesson-drums 8 -screen lesson -lesson drums -lessonStep 1 -demoPattern 1 -demo 1
shot lesson-synth 6 -screen lesson -lesson synth -lessonStep 2 -studioPage 1
shot lesson-dubplate 6 -screen lesson -lesson dubplate -lessonStep 1
shot dub-night 10 -screen night -night dubplate-night -demo 1
shot dub-crate 6 -screen night -night dubplate-night -crate 1
shot chapter9 5 -screen chapter -chapter 9
shot lesson-booth 6 -screen lesson -lesson borrowed-booth
shot berlin-night 10 -screen night -night berlin-night -demo 1
shot story-joli 5 -screen story -scene joli
shot lesson-switch 6 -screen lesson -lesson genre-switch -lessonStep 3
shot ibiza-night 10 -screen night -night ibiza-night -demo 1
shot ibiza-crate 6 -screen night -night ibiza-night -crate 1
shot burnout-night 10 -screen night -night burnout -demo 1
shot chapter10 5 -screen chapter -chapter 10
shot lesson-delay 6 -screen lesson -lesson delay
shot sunset-night 10 -screen night -night sunset-slot -demo 1
shot story-carla 5 -screen story -scene carla
shot three-pm-night 10 -screen night -night three-pm -demo 1
shot tent-night 10 -screen night -night tent-rain -demo 1
shot forest-night 10 -screen night -night forest-stage -demo 1
shot chapter11 5 -screen chapter -chapter 11
shot story-helena-b2b 4 -screen story -scene helena-b2b
shot lesson-b2b 8 -screen lesson -lesson b2b
shot lesson-b2b-pick 6 -screen lesson -lesson b2b -lessonStep 1 -crate 1
shot boat-night 10 -screen night -night boat-party -demo 1
shot story-vex-poster 4 -screen story -scene vex-poster
shot vex-night 10 -screen night -night vex-b2b -demo 1
shot chapter12 5 -screen chapter -chapter 12
shot story-carla-meridian 4 -screen story -scene carla-meridian
shot lesson-skip 8 -screen lesson -lesson skip
shot bag 5 -screen bag -demoBag 1
shot before-night 10 -screen night -night night-before -demo 1
# A packed bag (out of catalogue order, dubplate first): decks = its first two, crate = its order.
shot packed-night 8 -screen night -night night-before -demo 1 -demoClosingSet your-dubplate,meridiano,saturday-job,ponte,telhado,nove-anos
shot packed-crate 6 -screen night -night night-before -crate 1 -demoClosingSet your-dubplate,meridiano,saturday-job,ponte,telhado,nove-anos
shot story-back-to-meridian 4 -screen story -scene back-to-meridian
shot meridian-night 10 -screen night -night meridian -demo 1
shot meridian-missed 27 -screen night -night meridian -demo 1
shot meridian-packed 6 -screen night -night meridian -crate 1 -demoClosingSet ponte,saturday-job,meridiano,telhado,nove-anos,bastidores
shot story-meridian-end 4 -screen story -scene meridian-end
# Lia's clips (build 18 Nov): line 1 playing, then the middle of line 2 (the mouth moves between them).
shot story-meridian-end-a 2 -screen story -scene meridian-end
shot story-meridian-end-b 9 -screen story -scene meridian-end
shot credits-start 3 -screen credits
shot credits 25 -screen credits
shot credits-zdb 5 -screen credits -creditsPhase zdb
shot lesson-requests 6 -screen lesson -lesson requests
shot garage 10 -screen night -night garage-party -demo 1
shot garage-crate 6 -screen night -night garage-party -crate 1
shot night 12 -screen night -demo 1
shot night-end 30 -screen night -demo 1
shot crate 6 -screen booth -crate 1
shot phones 6 -screen booth -phones 1 -phonesMode 1 -demo 1
shot story-nuno 5 -screen story -scene cold-open
# Four seconds in, Lia is in the middle of her first line (a clip with her voice in it).
shot story-lia 4 -screen story -scene white-label
shot story-dani 3 -screen story -scene dani
shot story-mira 3 -screen story -scene mira-lights
# What a new player gets from PLAY, played by itself: the opening, NINE YEARS EARLIER, the first lesson. It saves progress, so
# it only works once per simulator and before the rating sheet.
if [[ "${SHOTS_MODE:-quick}" == full || "$QUICK" == *" flow "* ]]; then
  xcrun simctl launch "$udid" "$bundle" -unlockAll 0 -playNow 1 -demo 1
  for i in 1 2 3 4 5 6 7 8 9; do sleep 1; xcrun simctl io "$udid" screenshot "build/shots/flow-$i.png"; done
  xcrun simctl terminate "$udid" "$bundle" || true
fi
# PLAY with chapter 1 done: the offer the first time, chapter 2 the second time.
shot offer-first 4 -unlockAll 0 -playNow 1 -chapterOneDone 1 -forceLocked 1 -shotPrice '$4.99'
shot offer-again 4 -unlockAll 0 -playNow 1 -chapterOneDone 1 -forceLocked 1 -shotPrice '$4.99'
# The App Store rating sheet (Debug-only -reviewTest; TestFlight builds never show it, a debug build always
# does). Kept LAST: these go through the real gate and save stars and the prompt bookkeeping in the simulator.
# review-ask: the first milestone night must bring the sheet up. review-cooldown: a second milestone
# straight after must NOT (24 h between prompts).
shot review-ask 8 -reviewTest first-party -unlockAll 0
shot review-cooldown 8 -reviewTest garage-party -unlockAll 0

# What the app logged (audio engine, track loading), for reading next to the pictures.
xcrun simctl spawn "$udid" log show --last 3m --style compact --info --debug \
  --predicate 'subsystem == "org.grooveline.headliner"' 2>/dev/null | tail -n 60 > build/shots/log.txt || true
xcrun simctl shutdown "$udid" || true

# The iPad has its own layout (App/Layout.swift, since 1.3.0): one of every kind of screen.
start iPad
# A landscape-only app on an iPad held upright is a small strip in the middle. Turn the simulated iPad (needs its window);
# if that does not work the strip can still be cut out. The iPad pictures are pushed as they come, not turned below.
open -a Simulator || true
sleep 15
osascript -e 'tell application "Simulator" to activate' \
  -e 'tell application "System Events" to tell process "Simulator" to click menu item "Rotate Left" of menu "Device" of menu bar 1' \
  || echo "could not turn the iPad"
sleep 3
shot ipad-title 8
shot ipad-chapter 5 -screen chapter -demoProgress 1 -unlockAll 0
shot ipad-paywall 5 -screen chapter -chapter 3 -forceLocked 1 -shotPrice '$4.99'
shot ipad-offer 5 -screen offer -forceLocked 1 -shotPrice '$4.99'
shot ipad-opening 6 -screen lesson -lesson opening
shot ipad-opening-end 6 -screen lesson -lesson opening -lessonStep 3
shot ipad-booth 9 -screen booth -demo 1
shot ipad-lesson 7 -screen lesson
shot ipad-night 12 -screen night -demo 1
shot ipad-night-end 30 -screen night -demo 1
shot ipad-story 5 -screen story -scene cold-open
shot ipad-studio 8 -screen lesson -lesson drums -lessonStep 1 -demoPattern 1 -demo 1
shot ipad-crate 6 -screen booth -crate 1
shot ipad-phones 6 -screen booth -phones 1 -phonesMode 1 -demo 1
shot ipad-bag 5 -screen bag -demoBag 1
shot ipad-credits 12 -screen credits
xcrun simctl shutdown "$udid" || true
# Landscape apps come out sideways on a portrait simulator; turn them upright.
for f in build/shots/*.png; do
  case "$f" in */ipad-*) continue ;; esac
  w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
  h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')
  [ "$h" -gt "$w" ] && sips -r 270 "$f" >/dev/null
done
ls -l build/shots
