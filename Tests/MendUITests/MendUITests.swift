import XCTest

final class MendUITests: XCTestCase {
    private struct ShotNames {
        let home, editor, masked, result, original, saved: String
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Run by Scripts/run_ui_tests.sh after `simctl ui <udid> appearance light`.
    func testLightFlowAndSave() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(anyElement(app, "choosePhoto").waitForExistence(timeout: 20))
        snapshot(app, "01-home-light")
        app.terminate()

        registerPhotoPermissionMonitor()
        try runRepairFlow(
            app: app,
            names: ShotNames(
                home: "",
                editor: "02-editor-light",
                masked: "03-freehand-mask-light",
                result: "04-result-light",
                original: "05-original-light",
                saved: "06-saved-light"
            ),
            attemptsSave: true
        )
    }

    /// Run by Scripts/run_ui_tests.sh after `simctl ui <udid> appearance dark`.
    /// The Simulator's system appearance changes the app's traits at launch;
    /// no production code forces a color scheme.
    func testDarkAppearanceAndLocalRepair() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(anyElement(app, "choosePhoto").waitForExistence(timeout: 20))
        snapshot(app, "07-home-dark")
        app.terminate()

        registerPhotoPermissionMonitor()
        try runRepairFlow(
            app: app,
            names: ShotNames(
                home: "",
                editor: "08-editor-dark",
                masked: "09-freehand-mask-dark",
                result: "10-result-dark",
                original: "11-original-dark",
                saved: "12-saved-dark"
            ),
            attemptsSave: true
        )
    }

    private func runRepairFlow(app: XCUIApplication, names: ShotNames, attemptsSave: Bool) throws {
        app.launchEnvironment["MEND_FIXTURE_IMAGE_BASE64"] = try fixtureBase64()
        app.launch()

        let canvas = anyElement(app, "maskCanvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 25), "Fixture did not open in the editor")
        snapshot(app, names.editor)

        // Freehand traces over the background person. The app sweeps a round
        // brush along the sampled pointer path; no shape tool is involved.
        // The outer two traces include the bag at the left edge and the arm.
        drag(canvas, from: CGVector(dx: 0.078, dy: 0.105), to: CGVector(dx: 0.083, dy: 0.58))
        drag(canvas, from: CGVector(dx: 0.123, dy: 0.125), to: CGVector(dx: 0.126, dy: 0.565))
        drag(canvas, from: CGVector(dx: 0.022, dy: 0.18), to: CGVector(dx: 0.024, dy: 0.385))
        drag(canvas, from: CGVector(dx: 0.155, dy: 0.18), to: CGVector(dx: 0.158, dy: 0.385))
        snapshot(app, names.masked)

        let repair = anyElement(app, "repairButton")
        XCTAssertTrue(repair.isEnabled, "Painting should enable repair")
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
        snapshot(app, names.result)

        // Compare is a live state toggle, not a saved duplicate.
        anyElement(app, "compareOriginal").tap()
        sleep(1)
        snapshot(app, names.original)
        anyElement(app, "compareResult").tap()
        sleep(1)
        XCTAssertTrue(save.isEnabled)

        guard attemptsSave else { return }
        save.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let permission = springboard.alerts.firstMatch
        if permission.waitForExistence(timeout: 3) {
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
        snapshot(app, names.saved)
    }

    private func registerPhotoPermissionMonitor() {
        addUIInterruptionMonitor(withDescription: "Allow adding edited photos") { alert in
            for title in ["Allow", "允许"] where alert.buttons[title].exists {
                alert.buttons[title].tap()
                return true
            }
            return false
        }
    }

    private func anyElement(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func snapshot(_ app: XCUIApplication, _ name: String) {
        guard !name.isEmpty else { return }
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
