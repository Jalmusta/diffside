import Testing
import DiffsideCore
import Foundation

struct CoreTests {
  @Test("Git comparisons, working tree and bounded preview cache")
  func compareWorktrees() throws {
    let fixture = try Fixtures("git")
    defer { fixture.remove() }
    let repo = try Repository(path: fixture.folder.appendingPathComponent("repo").path)
    let local = try repo.compare(base: "", target: "HEAD", mode: "local", commit: "", ignore: false)
    let branch = try repo.compare(
      base: repo.info.base, target: "HEAD", mode: "branch", commit: "", ignore: false)
    let all = try repo.compare(
      base: repo.info.base, target: "HEAD", mode: "all", commit: "", ignore: false)
    let first = try repo.compare(
      base: repo.info.base, target: "HEAD", mode: "branch", commit: branch.commits.last!.ref,
      ignore: false)
    let noSpaces = try repo.compare(
      base: "", target: "HEAD", mode: "local", commit: "", ignore: true)
    func paths(_ diff: Comparison) -> Set<String> { Set(diff.files.map(\.path)) }
    func preview(_ diff: Comparison, _ path: String) throws -> Preview {
      guard let f = diff.files.first(where: { $0.path == path }) else {
        throw Problem("Missing \(path): \(paths(diff))")
      }
      return try repo.preview(f, in: diff, context: 3, ignore: false)
    }
    print("branch", paths(branch), "local", paths(local), "all", paths(all))
    try #require(
      repo.info.branch == "feature" && repo.info.base == "refs/heads/main", "default branch")
    try #require(repo.info.trees.count == 2, "linked worktrees")
    try #require(
      branch.count == 2
        && paths(branch) == ["new name.txt", "value.swift", "change.md", "icon.png"],
      "merge base excludes base-only commit")
    try #require(paths(first) == ["value.swift", "new name.txt"], "single commit")
    try #require(
      branch.files.contains {
        $0.status == "R" && $0.before == "old name.txt" && $0.path == "new name.txt"
      }, "rename")
    try #require(try preview(branch, "new name.txt").note != nil, "rename preview")
    try #require(
      paths(local) == [
        "staged.txt", "value.swift", "space.txt", "delete.txt", "папка/новый.txt", "test.link",
        "[abc].txt", "zero", "binary", "note\t2", "icon.png", "literal*", "empty staged",
        "другой файл.txt", "tab\tfile",
      ], "unstaged, staged, and untracked")
    try #require(paths(noSpaces) == paths(local).subtracting(["space.txt"]), "ignore whitespace")
    try #require(paths(all) == paths(local).union(paths(branch)), "all paths")
    try #require(
      try preview(all, "value.swift").patch.contains("-let value = 0\n+let value = 3"),
      "all comparison")
    try #require(
      try preview(local, "value.swift").patch.contains("-let value = 1\n+let value = 3"),
      "working comparison")
    try #require(
      try preview(branch, "value.swift").patch.contains("+let value = 1"), "branch comparison")
    try #require(try preview(local, "staged.txt").patch.contains("+staged"), "index")
    try #require(try preview(local, "delete.txt").patch.contains("-delete"), "delete")
    try #require(try preview(local, "literal*").patch.contains("+wildcard"), "literal pathspec")
    try #require(
      try preview(local, "папка/новый.txt").patch.contains("+hello\n+world\n\\ No newline"),
      "utf8 untracked")
    try #require(
      try preview(local, "test.link").patch.contains("+value.swift"),
      "symbolic link, not its target")
    try #require(try preview(local, "binary").note != nil, "binary")
    try #require(try preview(local, "zero").note != nil, "empty")
    let img = try preview(branch, "icon.png")
    let workImg = try preview(local, "icon.png")
    try #require(
      img.newImage != nil && img.oldImage != nil && workImg.oldImage == img.newImage
        && workImg.oldImage != workImg.newImage, "images")
    for (comparison, ignore, context) in [
      (all, false, 3), (local, false, 0), (noSpaces, true, 10), (branch, false, 3),
    ] {
      let batch = try repo.preload(comparison, context: context, ignore: ignore, split: true)
      var cache = PreviewCache()
      cache.merge(batch)
      for (index, file) in comparison.files.enumerated() where !file.binary && !file.untracked {
        let version = PreviewSource(file, root: repo.git.root, working: comparison.working)
        if file.path == "tab\tfile" {
          try #require(cache.get(index, source: version) == nil, "quoted path uses single reader")
          try #require(
            try preview(comparison, file.path).patch.contains("+quoted path"),
            "quoted path contents")
          continue
        }
        guard let item = cache.get(index, source: version) else {
          throw Problem("Missing prepared diff for \(file.path)")
        }
        let direct = try repo.preview(file, in: comparison, context: context, ignore: ignore)
        try #require(
          item.data.patch == direct.patch && item.data.note == direct.note,
          "batch vs single for \(file.path)")
        try #require(
          item.layout.rows.count == Patch(direct.patch, split: true).rows.count, "prepared columns")
      }
    }
    try #require(
      try repo.preload(all, context: 1_000_000, ignore: false, split: false).isEmpty,
      "no eager full-file diffs")
    let index = all.files.firstIndex(where: { $0.path == "value.swift" })!
    let file = all.files[index]
    let value = repo.git.root.appendingPathComponent(file.path)
    let original = try Data(contentsOf: value)
    var cache = PreviewCache()
    cache.merge(try repo.preload(all, context: 3, ignore: false, split: false))
    let source = PreviewSource(file, root: repo.git.root, working: true)
    try #require(cache.get(index, source: source) != nil, "warm cache")
    try Data("let value = 9\n".utf8).write(to: value, options: .atomic)
    let replacement = PreviewSource(file, root: repo.git.root, working: true)
    try #require(cache.get(index, source: replacement) == nil, "replace file with same size")
    try #require(
      try preview(all, file.path).patch.contains("+let value = 9"), "re-read working change")
    try original.write(to: value, options: .atomic)
    let small = PreparedPreview(Preview(patch: "test"), split: false, source: source)
    for i in 0...512 { cache.put(small, at: i) }
    try #require(
      cache.get(0, source: source) == nil && cache.get(512, source: source) != nil,
      "bounded eviction")
    print("Bulk Git patches, working file invalidation, cache bounds and context checks passed")
    let other = try repo.compare(
      base: "refs/heads/feature", target: "refs/heads/main", mode: "branch", commit: "",
      ignore: false)
    try #require(paths(other) == ["base-only"], "non-current ref")
    let unborn = try Repository(path: fixture.folder.appendingPathComponent("empty").path)
    let initial = try unborn.compare(
      base: "HEAD", target: "HEAD", mode: "local", commit: "", ignore: false)
    try #require(paths(initial) == ["new", "new staged"], "unborn branch")
    try fixture.run("verify-git")
  }

  @Test("Hunk numbering, paired lines, Unicode and inline changes")
  func parsePatches() throws {
    let patch =
      "@@ -5,2 +5,3 @@ title\n context\n-old text\n+new text\n+++ strange\n@@ -20 +21 @@\n-до 😅\n+после 🎯\n\\ No newline at end of file\n"
    let flat = Patch(patch, split: false)
    let pair = Patch(patch, split: true)
    try #require(
      flat.hunks.count == 2 && flat.rows[2][0].old == 6 && flat.rows[3][0].new == 6, "line numbers")
    try #require(pair.rows[2][0].edits.count == 1 && pair.rows[2][1].edits.count == 1, "word changes")
    try #require(
      pair.rows[3][0].kind == .blank && pair.rows[3][1].text == "++ strange", "paired diff")
    try #require(pair.rows.last?[0].kind == .note, "no newline")
    let tokens = Patch(
      "@@ -1 +1 @@\n-let foo = f(old, a: 10)\n+let foo = f(new, a: 20)\n", split: true)
    try #require(
      tokens.rows[1][0].edits.count == 2 && tokens.rows[1][1].edits.count == 2, "multiple changes")
    print("Git integration and patch checks passed")
  }
}
