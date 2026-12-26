#!/bin/bash
# Test the source cask and launcher without touching the actual Applications folders.
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d "${TMPDIR:-/tmp}/diffside-homebrew.XXXXXXXX")
trap 'rm -rf -- "$temp"' EXIT
export HOME="$temp/Home"
export DIFFSIDE_HOMEBREW_APP="$temp/Test Applications/Diffside.app"
manual="$HOME/Applications/Diffside.app"
launcher=./scripts/homebrew-launcher.sh
mkdir -p "$manual" "$temp/My Project"
touch "$manual/keep"

version=$(./scripts/release-version.sh Info.plist)
checksum=$(shasum -a 256 LICENSE | cut -d' ' -f1)
./scripts/render-source-cask.sh "$version" "$checksum" > "$temp/diffside.rb"
grep -Fq "version \"$version\"" "$temp/diffside.rb"
grep -Fq "sha256 \"$checksum\"" "$temp/diffside.rb"
grep -Fq 'app "Diffside.app"' "$temp/diffside.rb"
grep -Fq 'command_wrapper "diffside-mcp", executable: "#{appdir}/Diffside.app/Contents/MacOS/diffside-mcp"' "$temp/diffside.rb"
grep -Fq 'scripts/build-with-clt.sh' "$temp/diffside.rb"
if ./scripts/render-source-cask.sh "$version" invalid >/dev/null 2>&1; then exit 1; fi

for build in 1.0 1.1; do
    mkdir -p "$DIFFSIDE_HOMEBREW_APP/Contents"
    plist="$DIFFSIDE_HOMEBREW_APP/Contents/Info.plist"
    plutil -create xml1 "$plist"
    plutil -insert CFBundleShortVersionString -string "$build" "$plist"
    test "$("$launcher" --version)" = "$build"
    test "$(./scripts/release-version.sh "$plist")" = "$build"
    plutil -insert DiffsideReleaseChannel -string Beta "$plist"
    test "$("$launcher" --version)" = "$build Beta"
    test "$(./scripts/release-version.sh "$plist")" = "$build-beta"
    plutil -replace DiffsideReleaseChannel -string Unknown "$plist"
    if ./scripts/release-version.sh "$plist" >/dev/null 2>&1; then exit 1; fi
    mv "$DIFFSIDE_HOMEBREW_APP" "$temp/$build.app"
done
test -f "$manual/keep"
if "$launcher" "$temp/missing" >/dev/null 2>&1; then exit 1; fi

# Capture the arguments that would be passed to Launch Services.
sed 's|exec /usr/bin/open |exec /usr/bin/printf "%s\\n" |g' "$launcher" > "$temp/launch"
actual=$(bash "$temp/launch")
test "$actual" = "$DIFFSIDE_HOMEBREW_APP"
expected=$(printf '%s\n' -a "$DIFFSIDE_HOMEBREW_APP" "$(cd "$temp/My Project" && pwd -P)")
actual=$(bash "$temp/launch" "$temp/My Project")
test "$actual" = "$expected"
echo "Homebrew source cask, app directory and launcher checks passed."
