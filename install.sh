#!/bin/bash
# Build locally and install for the current user. No sudo or shell profile edits.
set -euo pipefail

usage() {
    echo "Usage: ./install.sh [--app-dir DIRECTORY] [--from-build]"
}
fail() { echo "Diffside: $*" >&2; exit 1; }

destination="$HOME/Applications"
build=yes
while (($#)); do
    case "$1" in
        --app-dir) [[ $# -ge 2 && -n "$2" ]] || fail "Missing application directory."
            destination="$2"; shift 2 ;;
        --from-build) build=no; shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
[[ "$(uname -s)" == Darwin ]] || fail "Diffside requires macOS."
[[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ]] || fail "Diffside requires macOS 15 or later."
directory=$(cd "$(dirname "$0")" && pwd -P)
mkdir -p -- "$destination"
destination=$(cd "$destination" && pwd -P)
target="$destination/Diffside.app"
cd "$directory"
mkdir -p .build
source_app="$(cd .build && pwd -P)/Diffside.app"

is_diffside() {
    [[ -d "$1" && ! -L "$1" && -x "$1/Contents/MacOS/Diffside" &&
       -x "$1/Contents/MacOS/diffside-mcp" &&
       "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")" == local.diffside.mac ]]
}
check_destination() {
    if [[ -e "$target" || -L "$target" ]]; then
        is_diffside "$target" || fail "Refusing to replace an unrelated app or link at $target."
        if /usr/sbin/lsof -t "$target/Contents/MacOS/Diffside" >/dev/null 2>&1; then
            fail "Quit Diffside before updating it."
        fi
    fi
}
case "$target" in
    "$source_app"|"$source_app"/*) fail "Choose a directory outside the build product." ;;
esac
check_destination
if [[ "$build" == yes ]]; then
    xcrun --find swiftc >/dev/null || fail "Install the Command Line Tools with xcode-select --install."
    ./build.sh
fi
is_diffside "$source_app" || fail "Build the release app first with ./build.sh."
codesign --verify --deep --strict "$source_app"

# Stage on the destination volume. Keep the old bundle until the new one is in place.
stage=$(mktemp -d "$destination/.diffside-install.XXXXXXXX")
cleanup() {
    if [[ -e "$stage/previous.app" ]]; then
        if [[ ! -e "$target" && ! -L "$target" ]]; then
            mv "$stage/previous.app" "$target" || return
        else
            echo "Previous app saved in $stage/previous.app" >&2
            return
        fi
    fi
    rm -rf -- "$stage"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
ditto "$source_app" "$stage/Diffside.app"
codesign --verify --deep --strict "$stage/Diffside.app"
check_destination
if [[ -d "$target" ]]; then mv "$target" "$stage/previous.app"; fi
mv "$stage/Diffside.app" "$target"
if [[ -d "$stage/previous.app" ]]; then rm -rf -- "$stage/previous.app"; fi
printf 'Installed %s\n' "$target"
