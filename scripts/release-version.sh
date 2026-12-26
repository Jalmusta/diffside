#!/bin/bash
# Keep the bundle version numeric. Release tags and archive names carry the channel.
set -euo pipefail
plist=${1:?Expected an Info.plist}
version=$(plutil -extract CFBundleShortVersionString raw "$plist")
if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
    echo "Expected a numeric version like 1.0.0." >&2
    exit 1
fi
channel=$(plutil -extract DiffsideReleaseChannel raw "$plist" 2>/dev/null) || channel=""
case "$channel" in
    "") echo "$version" ;;
    Beta) echo "$version-beta" ;;
    *) echo "Unsupported release channel: $channel" >&2; exit 1 ;;
esac
