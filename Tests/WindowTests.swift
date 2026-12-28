import AppKit
import Testing
@testable import DiffsideHarness

// These checks need the actual AppKit hierarchy, individual pixels and editor state.
// The hosted bundle runs in an isolated app with its own preferences and MCP helper.
@MainActor
@Suite(.serialized)
struct WindowTests {
  @Test("Copy the worktree path of the clicked tab without selecting it")
  func copyWorktreePath() async throws {
    let fixture = try await Task.detached { try Fixtures("git") }.value
    defer { fixture.remove() }
    let main = fixture.folder.appendingPathComponent("repo").path
    let linked = fixture.folder.appendingPathComponent("linked worktree").path
    try FileManager.default.moveItem(
      atPath: fixture.folder.appendingPathComponent("base").path, toPath: linked)
    let pasteboard = NSPasteboard(name: .init("Diffside-" + UUID().uuidString))
    defer { pasteboard.releaseGlobally() }

    let tabs = ReviewTabs(defaults: nil)
    let first = tabs.active
    first.open(main)
    let second = tabs.newTab(linked)
    for _ in 0..<200 where first.current == nil || second.repo == nil || second.busy {
      try await Task.sleep(for: .milliseconds(50))
    }
    try #require(first.repo?.info.path == main && second.repo?.info.path == linked)
    try #require(first.current != nil)

    first.copyWorktreePath(to: pasteboard)
    #expect(pasteboard.string(forType: .string) == main)
    #expect(tabs.active === second)
    second.copyWorktreePath(to: pasteboard)
    #expect(pasteboard.string(forType: .string) == linked)

    tabs.newTab().copyWorktreePath(to: pasteboard)
    #expect(pasteboard.string(forType: .string) == linked)
  }

  @Test("Review a branch, exchange feedback, compare images, and restore tabs")
  func reviewWorkflow() async throws {
    let fixture = try await Task.detached { try Fixtures("windows") }.value
    defer { fixture.remove() }
    let window = try #require(NSApp.windows.first { $0.identifier?.rawValue == "diffside" })
    window.collectionBehavior.insert(.moveToActiveSpace)
    window.makeKeyAndOrderFront(nil)
    try await activateTestHost()
    let review = Review.shared
    review.open(fixture.folder.appendingPathComponent("work").path)
    let demo = fixture.folder.appendingPathComponent("Trails").path
    try await runWindowChecks(demo: demo)
    let tabs = ReviewTabs.shared
    #expect(tabs.active.hasPicture)

    // Exercise the real key equivalents with a known layout, independent of the current input source.
    func key(_ character: String, _ keyCode: UInt16) throws -> NSEvent {
      try #require(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: .command,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
        context: nil, characters: character, charactersIgnoringModifiers: character,
        isARepeat: false, keyCode: keyCode))
    }

    try await activateTestHost()
    window.makeKeyAndOrderFront(nil)
    let original = tabs.active
    let menu = try #require(NSApp.mainMenu)
    // AppKit normally asks the delegate for the latest SwiftUI commands when opening a menu.
    for submenu in menu.items.compactMap(\.submenu) {
      submenu.delegate?.menuNeedsUpdate?(submenu)
    }
    let newTabEvent = try key("t", 17)
    try #require(menu.performKeyEquivalent(with: newTabEvent))
    try #require(tabs.items.count == 2 && tabs.active !== original)
    NSApp.sendEvent(try key("w", 13))
    #expect(tabs.items.count == 1 && tabs.active === original)
  }
}
