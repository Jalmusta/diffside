#!/bin/bash
# Capture the app's own native views against a disposable sample. Run on a Retina display.
set -euo pipefail
cd "$(dirname "$0")/.."
language="${1:-ru}"
case "$language" in ru|en) ;; *) echo "Usage: $0 [ru|en]" >&2; exit 2 ;; esac
mkdir -p .build
base=$(mktemp -d "$PWD/.build/preview.XXXXXXXX")
trap 'rm -rf -- "$base"' EXIT
repo="$base/PaperTrail"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Demo GIT_AUTHOR_EMAIL=demo@example.invalid GIT_COMMITTER_NAME=Demo GIT_COMMITTER_EMAIL=demo@example.invalid
export GIT_AUTHOR_DATE="2025-01-01T10:00:00Z" GIT_COMMITTER_DATE="2025-01-01T10:00:00Z"
git init -q -b main "$repo"
(
  cd "$repo"
  mkdir Sources
  cat > Sources/ReadingTime.swift <<'CODE'
struct ReadingTime {
    let words: Int

    var minutes: Int {
        let mins = words / 250
        return mins
    }
}
CODE
  git add .
  git commit -qm "Start PaperTrail"
  git switch -qc reading-time
  cat > Sources/ReadingTime.swift <<'CODE'
struct ReadingTime {
    let words: Int

    var minutes: Int {
        let mins = words / 200
        return max(1, mins)
    }
}
CODE
  mkdir Tests
  cat > Sources/Article.swift <<'CODE'
struct Article {
    let title: String
    let words: Int
}
CODE
  cat > Sources/ArticleRow.swift <<'CODE'
import SwiftUI

struct ArticleRow: View {
    let article: Article

    var body: some View {
        Text(article.title)
    }
}
CODE
  cat > Tests/TimeTests.swift <<'CODE'
import Testing

@Test func readingTime() {
    let page = ReadingTime(words: 200)
    let note = ReadingTime(words: 20)

    #expect(page.minutes == 1)
    #expect(note.minutes == 1)
}
CODE
  git add .
  git commit -qm "Show reading time"
)
./Tests/image-demo.sh "$base/Trails" "$language"
./build.sh tour-shots
log="$PWD/.build/capture.log"
: > "$log"
open -n -W --env NSUnbufferedIO=YES --env "DIFFSIDE_SAMPLE=$repo" --stdout "$log" --stderr "$log" \
  --env "DIFFSIDE_SAMPLE_LANGUAGE=$language" -a "$PWD/.build/Diffside.app" \
  --args "$repo" -AppleLanguages "($language)"
cat "$log"
grep -q 'Tour capture complete' "$log"
dest="Resources/$language.lproj/Tour"
mkdir -p "$dest"
while IFS= read -r shot; do
  cp ".build/$shot.png" "$dest/$shot.png"
done < .build/tour-pages.txt
