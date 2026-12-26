import Testing
import XCUIAutomation

@MainActor
struct AutomationTests {
  @Test("Navigate the welcome tour with the mouse and keyboard")
  func onboarding() throws {
    let app = XCUIApplication()
    app.launch()
    defer { app.terminate() }
    let start = app.buttons["welcome.tour"]
    try #require(start.waitForExistence(timeout: 15))
    try #require(start.wait(for: \.isHittable, toEqual: true, timeout: 4))
    start.click()
    let first = app.staticTexts["tour.title.compare"]
    let second = app.staticTexts["tour.title.progress"]
    try #require(first.waitForExistence(timeout: 5))
    let next = app.buttons["tour.next"]
    try #require(next.wait(for: \.isHittable, toEqual: true, timeout: 4))
    next.click()
    try #require(second.waitForExistence(timeout: 5))
    try #require(first.waitForNonExistence(timeout: 4))
    app.typeKey(.leftArrow, modifierFlags: [])
    #expect(first.waitForExistence(timeout: 5))
    #expect(second.waitForNonExistence(timeout: 4))
  }

  @Test("Skip onboarding and open and close a review tab")
  func tabs() throws {
    let app = XCUIApplication()
    app.launch()
    defer { app.terminate() }
    let skip = app.buttons["welcome.skip"]
    try #require(skip.waitForExistence(timeout: 10))
    app.typeKey(.escape, modifierFlags: [])
    try #require(skip.waitForNonExistence(timeout: 5))
    let open = app.buttons["toolbar.newTab"]
    try #require(open.waitForExistence(timeout: 5))
    open.click()
    let addTab = app.buttons["tabs.add"]
    try #require(addTab.waitForExistence(timeout: 5))
    let close = app.buttons["tabs.closeSelected"]
    try #require(close.waitForExistence(timeout: 5))
    close.click()
    #expect(addTab.waitForNonExistence(timeout: 5))
    #expect(open.waitForExistence(timeout: 5))
    #expect(app.windows.firstMatch.exists)
  }
}
