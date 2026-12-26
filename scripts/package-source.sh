#!/bin/bash
# Prepare a release locally. No network, tag, repository or tap changes.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "Diffside: $*" >&2; exit 1; }
[[ "$(git rev-parse --show-toplevel)" = "$(pwd -P)" ]] || fail "Run from a Diffside checkout."
[[ -z "$(git status --porcelain --untracked-files=normal)" ]] || fail "Commit or set aside local changes first."
version=$(./scripts/release-version.sh Info.plist)
archive="Diffside-$version-source.zip"
out="$PWD/.build/source-$version"
[[ ! -e "$out" && ! -L "$out" ]] || fail "Refusing to overwrite $out."
mkdir -p .build
stage=$(mktemp -d "$PWD/.build/source.XXXXXXXX")
trap 'if [[ -d "$stage" ]]; then rm -rf -- "$stage"; fi' EXIT
# Use the release commit time in UTC so repeated builds keep the same ZIP timestamps.
TZ=UTC git archive --format=zip --prefix="Diffside-$version/" --output="$stage/$archive" HEAD
for notice in LICENSE BRANDING.md; do
    unzip -p "$stage/$archive" "Diffside-$version/$notice" | cmp - "$notice"
done
(
    cd "$stage"
    shasum -a 256 "$archive" > "$archive.sha256"
    shasum -a 256 -c "$archive.sha256"
)
checksum=$(awk '{print $1}' "$stage/$archive.sha256")
./scripts/render-source-cask.sh "$version" "$checksum" > "$stage/diffside.rb"
mv "$stage" "$out"
printf 'Prepared %s at %s for tag v%s\n' "$out" "$(git rev-parse --short HEAD)" "$version"
