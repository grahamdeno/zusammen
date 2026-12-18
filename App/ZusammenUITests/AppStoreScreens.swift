import XCTest

/// The six App Store screenshots, from the made-up sample family with public sample photos (no iCloud, no real
/// family). Run by `.github/workflows/screenshots.yml` on a 6.9-inch iPhone simulator, which passes the photo folder
/// and a short answer video through TEST_RUNNER_SAMPLE_PHOTOS and TEST_RUNNER_SAMPLE_VIDEO.
final class AppStoreScreens: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-sampleFamily"]
        let env = ProcessInfo.processInfo.environment
        for key in ["SAMPLE_PHOTOS", "SAMPLE_VIDEO"] { if let value = env[key] { app.launchEnvironment[key] = value } }
    }

    func testScreens() {
        app.launch()
        wait(2)
        snap("01-home")

        open(recipe: "Apple Cake")
        snap("02-recipe")

        // Step 3 has Ben's question and Oma's video answer.
        app.swipeUp()
        tap(containing: "Fold in the flour")
        wait(2)
        tap(containing: "Next")
        wait(1.5)
        snap("03-answer")
        tap(containing: "Close")
        wait(1)

        app.swipeDown()
        tap(containing: "Cook this")
        wait(1)
        tap(containing: "Start cooking")
        tap(containing: "Next step")
        tap(containing: "Next step")
        tap(containing: "Next step")
        tap(containing: "45 min timer")
        // Starting a timer asks for notifications the first time; answer it so the alert isn't in the picture.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 4) { allow.tap() }
        wait(2)
        snap("04-cook")
        tap(containing: "Close")
        wait(1)

        tap(containing: "Add to list")
        wait(1)
        goBack()
        open(recipe: "Sunday Pot Roast")
        tap(containing: "Add to list")
        wait(1)
        goBack()
        tap(containing: "Shopping list")
        wait(1)
        snap("05-shopping")
        tap(containing: "Done")

        app.swipeDown(); app.swipeDown()
        tap(containing: "Your families")
        wait(1)
        snap("06-families")
    }

    // MARK: Helpers

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func wait(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private func tap(containing text: String) {
        let has = NSPredicate(format: "label CONTAINS[c] %@", text)
        for attempt in 0..<3 {
            for query in [app.buttons.matching(has), app.descendants(matching: .any).matching(has)] {
                if let found = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) {
                    found.tap(); wait(0.8); return
                }
            }
            if attempt == 0 { wait(1.5) } else { app.swipeUp() }
        }
        XCTFail("Couldn't find \(text)")
    }

    /// Recipe cards are buttons whose label holds the title (after a "2 new" tag, if any).
    private func open(recipe title: String) {
        let card = NSPredicate(format: "label CONTAINS %@", title)
        for _ in 0..<5 {
            if let found = app.buttons.matching(card).allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) {
                found.tap(); wait(1.5); return
            }
            app.swipeUp()
        }
        XCTFail("Couldn't find recipe \(title)")
    }

    private func goBack() {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.exists, back.isHittable { back.tap() } else { app.swipeRight() }
        wait(1)
    }
}
