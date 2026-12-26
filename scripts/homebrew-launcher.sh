#!/bin/bash
# Homebrew supplies the selected app directory, including a custom --appdir.
set -euo pipefail
app=${DIFFSIDE_HOMEBREW_APP:?Start Diffside with the Homebrew launcher}
usage() { echo "Usage: diffside [directory | --version]"; }
if (( $# == 0 )); then exec /usr/bin/open "$app"; fi
if (( $# > 1 )); then usage >&2; exit 2; fi
case "$1" in
    --version)
        plist="$app/Contents/Info.plist"
        version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$plist")
        channel=$(/usr/bin/plutil -extract DiffsideReleaseChannel raw "$plist" 2>/dev/null) || channel=""
        echo "$version${channel:+ $channel}"
        ;;
    -h|--help) usage ;;
    *)
        [[ -d "$1" ]] || { echo "Diffside: Expected a repository directory." >&2; exit 1; }
        directory=$(cd -- "$1" && pwd -P)
        exec /usr/bin/open -a "$app" "$directory"
        ;;
esac
