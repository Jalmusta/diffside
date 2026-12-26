import Foundation
import Testing

// A unique worktree and database per test. Nothing depends on the test runner's working directory.
struct Fixtures {
  static let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
  let folder: URL

  init(_ scenario: String? = nil) throws {
    folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
      .appendingPathComponent("Diffside-" + UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    do {
      if let scenario { try run(scenario) }
    } catch {
      remove()
      throw error
    }
  }

  func remove() { try? FileManager.default.removeItem(at: folder) }

  func run(_ scenario: String) throws {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/bin/bash")
    task.arguments = [Self.tests.appendingPathComponent("fixtures.sh").path, scenario, folder.path]
    task.standardInput = FileHandle.nullDevice
    task.environment = [
      "GIT_PAGER": "cat",
      "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory(),
    ]
    if let developer = ProcessInfo.processInfo.environment["DEVELOPER_DIR"] {
      task.environment?["DEVELOPER_DIR"] = developer
    }
    try task.run()
    task.waitUntilExit()
    try #require(task.terminationStatus == 0, "Fixture failed: \(scenario)")
  }
}

private final class BundleToken {}

extension Fixtures {
  static var helper: URL {
    Bundle(for: BundleToken.self).bundleURL.deletingLastPathComponent()
      .appendingPathComponent("diffside-test-mcp")
  }
}
