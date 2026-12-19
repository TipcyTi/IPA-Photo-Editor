import XCTest

final class MendUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.appearance = .light
    }

    func testMonochromeAppearanceAndLocalRepair() throws {
        let app = XCUIApplication()

        // 1. Home, light.
        app.launch()
        let choose = anyElement(app, "choosePhoto")
        XCTAssertTrue(choose.waitForExistence(timeout: 20), "Home artwork did not appear")
        snapshot(app, "01-home-light")
        app.terminate()

        // 2. Home, dark.
        XCUIDevice.shared.appearance = .dark
        app.launch()
        XCTAssertTrue(anyElement(app, "choosePhoto").waitForExistence(timeout: 20))
        snapshot(app, "02-home-dark")
        app.terminate()

        // 3. Editor with a simulator-only fixture supplied by the test runner.
        XCUIDevice.shared.appearance = .light
        app.launchEnvironment["MEND_FIXTURE_IMAGE_BASE64"] = try fixtureBase64()
        app.launch()

        let canvas = anyElement(app, "maskCanvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 25), "Fixture did not open in the editor")
        snapshot(app, "03-editor-light")

        // Freehand traces over the background person at the upper-left. The
        // brush radius is added by the app around each sampled path point.
        drag(canvas, from: CGVector(dx: 0.077, dy: 0.115), to: CGVector(dx: 0.085, dy: 0.565))
        drag(canvas, from: CGVector(dx: 0.121, dy: 0.145), to: CGVector(dx: 0.126, dy: 0.55))
        snapshot(app, "04-freehand-mask-light")

        let repair = anyElement(app, "repairButton")
        XCTAssertTrue(repair.isEnabled, "Painting should enable repair")
        addUIInterruptionMonitor(withDescription: "Allow adding edited photos") { alert in
            let allow = alert.buttons["Allow"]
            if allow.exists {
                allow.tap()
                return true
            }
            let chineseAllow = alert.buttons["允许"]
            if chineseAllow.exists {
                chineseAllow.tap()
                return true
            }
            return false
        }
        repair.tap()

        let save = anyElement(app, "saveButton")
        let resultReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isEnabled == true"),
            object: save
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [resultReady], timeout: 180),
            .completed,
            "LaMa did not produce a savable result within three minutes"
        )
        XCTAssertTrue(anyElement(app, "compareOriginal").waitForExistence(timeout: 10))
        snapshot(app, "05-result-light")

        // 4. The live result follows system appearance with no relaunch.
        XCUIDevice.shared.appearance = .dark
        sleep(1)
        snapshot(app, "06-result-dark")

        anyElement(app, "compareOriginal").tap()
        sleep(1)
        snapshot(app, "07-original-dark")
        anyElement(app, "compareResult").tap()
        sleep(1)

        // 5. Save losslessly to Photos; permission is granted once via the
        // system alert. A successful write flips the save glyph to a check.
        save.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let permission = springboard.alerts.firstMatch
        if permission.waitForExistence(timeout: 6) {
            let preferred = ["Allow", "允许", "OK", "好"]
            var tapped = false
            for title in preferred where permission.buttons[title].exists {
                permission.buttons[title].tap()
                tapped = true
                break
            }
            if !tapped, permission.buttons.count > 0 {
                permission.buttons.element(boundBy: permission.buttons.count - 1).tap()
            }
        }
        let saved = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "已保存到相册"),
            object: save
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [saved], timeout: 60),
            .completed,
            "Saving the edited image to Photos did not complete"
        )
        snapshot(app, "08-saved-dark")
    }

    private func anyElement(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func snapshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func drag(_ element: XCUIElement, from: CGVector, to: CGVector) {
        let start = element.coordinate(withNormalizedOffset: from)
        let end = element.coordinate(withNormalizedOffset: to)
        start.press(forDuration: 0.08, thenDragTo: end)
    }

    private func fixtureBase64() throws -> String {
        let bundle = Bundle(for: MendUITests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "demo", withExtension: "jpg"))
        return try Data(contentsOf: url).base64EncodedString()
    }
}

