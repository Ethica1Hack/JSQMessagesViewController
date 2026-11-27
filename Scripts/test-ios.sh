#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Supply an explicit UDID to select a particular simulator or to exercise an iPad.
device_id="${1:-}"
if [[ -z "$device_id" ]]; then
    device_id=$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
eligible = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    match = re.search(r"\.iOS-(\d+)((?:-\d+)*)$", runtime)
    if match and int(match.group(1)) >= 18:
        version = tuple(int(n) for n in (match.group(1) + match.group(2)).split("-"))
        eligible.extend((version, d["name"], d["udid"]) for d in devices if d["name"].startswith("iPhone"))
if not eligible:
    sys.exit("Install an iOS 18 or later iPhone Simulator runtime, or supply a simulator UDID.")
print(min(eligible)[2])
')
fi
for scheme in JSQMessages SwiftExample; do
    xcodebuild test -workspace JSQMessages.xcworkspace -scheme "$scheme" -configuration Debug \
        -destination "platform=iOS Simulator,id=$device_id" CODE_SIGNING_ALLOWED=NO
done
