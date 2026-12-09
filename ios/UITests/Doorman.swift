import XCTest

/// Used only when making store screenshots: answers the photo access prompt on a fresh simulator.
final class Doorman: XCTestCase {
    func testAllowPhotos() {
        let app = XCUIApplication()
        app.launchArguments = ["-scene", "agent"]
        app.launch()
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = board.buttons["Allow Full Access"]
        if allow.waitForExistence(timeout: 25) { allow.tap() }
        sleep(12)
    }
}
