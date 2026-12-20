#!/bin/bash
# Run on a Mac with Xcode and an installed iOS 18+ simulator runtime.
set -euo pipefail
cd "$(dirname "$0")/.."
for tool in xcodebuild xcrun python3; do
    command -v "$tool" >/dev/null || { echo "Missing $tool. Run on macOS with Xcode and Python 3." >&2; exit 2; }
done
out="$(mktemp -d "${TMPDIR:-/tmp}/TraceCheck.XXXXXXXX")"
echo "Logs and test results: $out"
xcodebuild -version | tee "$out/version.txt"
xcrun simctl list --json > "$out/devices.json"
python3 - "$out/devices.json" > "$out/target" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
versions=[r for r in d['runtimes'] if r.get('isAvailable') and '.iOS-' in r['identifier'] and int(r['version'].split('.')[0])>=18]
for r in sorted(versions,key=lambda r: tuple(map(int,r['version'].split('.'))),reverse=True):
    for t in reversed(r.get('supportedDeviceTypes',[]) or d['devicetypes']):
        if t['name'].startswith('iPhone'):
            print(t['identifier'],r['identifier'])
            sys.exit(0)
sys.exit('Install an iOS 18 or newer simulator runtime in Xcode.')
PY
read -r device runtime < "$out/target"
udid="$(xcrun simctl create "Trace isolated checks" "$device" "$runtime")"
trap 'xcrun simctl delete "$udid" || true' EXIT
args=(-project "Climbing App.xcodeproj" -scheme "Climbing App" -derivedDataPath "$out/DerivedData" CODE_SIGNING_ALLOWED=NO)
status=0
xcodebuild "${args[@]}" -destination "platform=iOS Simulator,id=$udid" -parallel-testing-enabled NO -resultBundlePath "$out/Tests.xcresult" test 2>&1 | tee "$out/test.log" || status=1
xcodebuild "${args[@]}" -configuration Release -destination 'generic/platform=iOS' build 2>&1 | tee "$out/release.log" || status=1
echo "Results in $out"
exit "$status"
