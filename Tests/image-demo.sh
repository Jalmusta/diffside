#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:-$PWD/.build/Diffside-Image-Demo}"
language="${2:-ru}"
case "$language" in
  en) lake="Moon Lake"; pathName="Forest Path"; overlook="Overlook"; shore="Lakeshore" ;;
  ru) lake="Лунное озеро"; pathName="Лесная тропа"; overlook="Смотровая"; shore="Берег озера" ;;
  *) echo "Usage: $0 [destination] [ru|en]" >&2; exit 2 ;;
esac
if [[ -e "$dest" ]]; then echo "Destination already exists: $dest" >&2; exit 1; fi
mkdir -p .build/modules
images=$(mktemp -d "$PWD/.build/cards.XXXXXXXX")
trap 'rm -rf -- "$images"' EXIT
swiftc -parse-as-library -swift-version 6 -module-cache-path "$PWD/.build/modules" Tests/ImageFixture.swift -o .build/fixture-renderer
.build/fixture-renderer "$images" "$language"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Diffside Demo" GIT_AUTHOR_EMAIL=demo@example.invalid GIT_COMMITTER_NAME="Diffside Demo" GIT_COMMITTER_EMAIL=demo@example.invalid
git init -q -b main "$dest"
cp "$images/before/"*.png "$dest/"
cat > "$dest/TrailRoute.swift" <<CODE
struct TrailRoute {
    let name = "$lake"
    let distance = 7.2
    let minutes = 130

    let stops = [
        "$pathName",
        "$shore",
    ]
}
CODE
git -C "$dest" add TrailCard.png TrailMap.png TrailRoute.swift
git -C "$dest" commit -qm "Map the lake trail"
git -C "$dest" switch -qc saved-route
cp "$images/after/"*.png "$dest/"
cat > "$dest/TrailRoute.swift" <<CODE
struct TrailRoute {
    let name = "$lake"
    let distance = 8.4
    let minutes = 150

    let stops = [
        "$pathName",
        "$overlook",
        "$shore",
    ]
}
CODE
git -C "$dest" add TrailCard.png TrailMap.png TrailRoute.swift
git -C "$dest" commit -qm "Add the scenic overlook and update the trail card"
git -C "$dest" diff --stat main...HEAD
