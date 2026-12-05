#!/usr/bin/env bash
# Generates GroovelineHeadliner.xcodeproj via XcodeGen.
#
#   BUNDLE_ALL_CONTENT=1  -> Full bundle (all chapters 1-12 media + -DBUNDLE_ALL_CONTENT).
#                            Used for offline CI simulator shots, App Store shots, and iloader sideloads.
#   BUNDLE_ALL_CONTENT=0  -> Slim App Store / TestFlight bundle (default): excludes chapters 3-12 media
#                            listed in tools/media-pack/bundle-excludes.txt (~64 MB initial install).
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ALL="${BUNDLE_ALL_CONTENT:-0}"
DRY_RUN="${DRY_RUN:-0}"
SPEC="project.generated.yml"
trap 'rm -f "$SPEC"' EXIT

python3 - "$BUNDLE_ALL" "$SPEC" <<'PY'
import sys, pathlib

bundle_all = sys.argv[1] == "1"
out_path = pathlib.Path(sys.argv[2])
base = pathlib.Path("project.yml").read_text()

if bundle_all:
    # Add BUNDLE_ALL_CONTENT Swift active compilation condition under target settings.base
    marker = "        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon\n"
    assert marker in base, "expected AppIcon marker in project.yml"
    spec = base.replace(
        marker,
        marker + '        SWIFT_ACTIVE_COMPILATION_CONDITIONS: "$(inherited) BUNDLE_ALL_CONTENT"\n',
        1,
    )
else:
    excludes_file = pathlib.Path("tools/media-pack/bundle-excludes.txt")
    assert excludes_file.is_file(), f"missing {excludes_file}; run node tools/media-pack/make-manifest.mjs"
    items = []
    for raw in excludes_file.read_text().splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith("App/"):
            line = line[len("App/"):]
        items.append(line)
    assert len(items) > 100, f"unexpectedly small exclude list ({len(items)})"
    old_sources = "    sources:\n      - App\n"
    assert old_sources in base, "expected sources block in project.yml"
    excl_yaml = "".join(f'          - "{p}"\n' for p in items)
    new_sources = f"    sources:\n      - path: App\n        excludes:\n{excl_yaml}"
    spec = base.replace(old_sources, new_sources, 1)

out_path.write_text(spec)
print(f"Wrote {out_path} (BUNDLE_ALL_CONTENT={int(bundle_all)}, lines={len(spec.splitlines())})")
PY

if [ "$DRY_RUN" = "1" ]; then
  head -n 45 "$SPEC"
  tail -n 25 "$SPEC"
  exit 0
fi

xcodegen generate --spec "$SPEC"
