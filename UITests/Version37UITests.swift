import XCTest

/// 3.7: Settings › Sounds › Gym playlist — a wrong link is named, a playlist link is taken, Remove clears it.
final class Version37UITests: XCTestCase {
    func testGymPlaylistBox() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest"]
        app.launch()
        app.buttons["open-settings"].tap()
        let row = app.buttons["settings-sounds"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        let box = app.textFields["sounds-playlist"]
        for _ in 0..<4 where !box.isHittable { app.swipeUp() }
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sounds-spotify-connect"].exists)
        XCTAssertTrue(app.staticTexts["sounds-spotify-status"].exists)
        box.tap()
        box.typeText("https://open.spotify.com/playlist/0aB1cD2eF3gH4iJ5kL6mN7")
        XCTAssertTrue(app.descendants(matching: .any)["sounds-playlist-name"].waitForExistence(timeout: 5))
        XCTAssertEqual(box.value as? String, "Another playlist link")
        box.typeText("my gym songs")
        XCTAssertTrue(app.staticTexts["sounds-playlist-wrong"].waitForExistence(timeout: 3))
        box.typeText("\n")
        shot("37-sounds")
        app.buttons["sounds-playlist-remove"].tap()
        XCTAssertFalse(app.descendants(matching: .any)["sounds-playlist-name"].exists)
        app.buttons["sounds-cancel"].tap()
    }

    private func shot(_ name: String) {
        if let dir = ProcessInfo.processInfo.environment["SHOT_DIR"] {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
        }
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
}
