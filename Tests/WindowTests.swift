import AppKit
import Testing
@testable import DiffsideHarness

// These checks need the actual AppKit hierarchy, individual pixels and editor state.
// The hosted bundle runs in an isolated app with its own preferences and MCP helper.
@MainActor
struct WindowTests {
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
