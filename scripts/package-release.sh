#!/bin/bash
# Local release preparation only. Never sign, upload, publish, or modify the tap.
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/.build/Diffside.app"
fail() { echo "Diffside: $*" >&2; exit 1; }
[[ -d "$app" && ! -L "$app" ]] || fail "Run ./build.sh universal first."
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == local.diffside.mac ]] || fail "Expected a release build."
version=$(./scripts/release-version.sh "$plist")
out="$PWD/.build/release-$version"
[[ ! -e "$out" && ! -L "$out" ]] || fail "Refusing to overwrite $out."
cmp LICENSE "$app/Contents/Resources/LICENSE"
cmp BRANDING.md "$app/Contents/Resources/BRANDING.md"
for name in Diffside diffside-mcp; do
    binary="$app/Contents/MacOS/$name"
    for arch in arm64 x86_64; do
        xcrun lipo "$binary" -verify_arch "$arch" || fail "$name is missing $arch."
    done
    signature=$(codesign --display --verbose=4 "$binary" 2>&1)
    [[ "$signature" == *"Authority=Developer ID Application:"* ]] || fail "$name needs a Developer ID Application signature."
done
codesign --verify --deep --strict --all-architectures "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=2 "$app"

stage=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
trap 'if [[ -d "$stage" ]]; then rm -rf -- "$stage"; fi' EXIT
archive="Diffside-$version.zip"
ditto -c -k --keepParent "$app" "$stage/$archive"
(
    cd "$stage"
    shasum -a 256 "$archive" > "$archive.sha256"
    shasum -a 256 -c "$archive.sha256"
)
checksum=$(awk '{print $1}' "$stage/$archive.sha256")
./scripts/render-cask.sh "$version" "$checksum" > "$stage/diffside.rb"
mv "$stage" "$out"
printf 'Ready for review in %s (tag v%s)\n' "$out" "$version"
