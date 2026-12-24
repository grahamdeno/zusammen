import XCTest

/// The first-use show stoppers found in December 2026, each checked on screen with the made-up sample family (no iCloud).
final class ShowStopperTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-sampleFamily", "-recipeDraft", ""]
        app.launch()
    }

    override func tearDown() {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "show-stopper-" + name.filter(\.isLetter)
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// Someone else's recipe, a step nobody has asked about: the cook can be asked without leaving the step.
    func testAskFromCookingView() {
        open("Apple Cake")
        tap("Cook this")
        tap("Start cooking")
        tap("about this step")
        XCTAssertTrue(button("Close").waitForExistence(timeout: 5) || button("Continue").waitForExistence(timeout: 2))
    }

    /// A link that can't be imported says so on screen, without scrolling.
    func testFailedImportIsSeen() {
        openEditor("a link")
        let field = app.textFields["Web address"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("not an address")
        tap("Import")
        let problem = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'look like a web address'")).firstMatch
        XCTAssertTrue(problem.waitForExistence(timeout: 10))
        XCTAssertTrue(problem.isHittable)
    }

    /// With no usable camera (the simulator has none), the dish camera explains itself and offers no shutter.
    func testDishCameraWithoutCamera() {
        openEditor("Type it")
        tap("Take a photo")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "OK"] where system.buttons[label].waitForExistence(timeout: 3) { system.buttons[label].tap(); break }
        let words = NSPredicate(format: "label CONTAINS 'No camera here' OR label CONTAINS 'needs the camera'")
        XCTAssertTrue(app.staticTexts.matching(words).firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Take the photo"].exists)
        tap("Cancel")
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Typing the next ingredient straight after Return makes one row for it, not a row for every letter.
    func testTypingIngredientsQuickly() {
        openEditor("Type it")
        tap("Add an ingredient")
        app.typeText("2 lb ground beef\n1 can kidney beans\n2 tbsp chili powder")
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Delete '"))
        // The simulator types faster than a person and can drop a letter as the keyboard moves to the next row, so this
        // checks the rows, not every letter in them.
        let started = { (text: String) in self.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Delete " + text)) }
        XCTAssertTrue(started("2 t").firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Delete 2 lb ground beef"].exists)
        XCTAssertEqual(started("1").count, 1)
        XCTAssertEqual(rows.count, 3)
    }

    /// The very first timer rings, though iOS asks about notifications only once it's running.
    func testFirstTimerRings() {
        open("Apple Cake")
        tap("Cook this")
        tap("Start cooking")
        app.buttons["Timer"].firstMatch.tap()
        tap("1 min")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if system.buttons["Allow"].waitForExistence(timeout: 5) { system.buttons["Allow"].tap() }
        XCTAssertTrue(button("Stop").waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        let alert = system.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'minutes are up'")).firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 80))
    }

    // MARK: Helpers

    private func openEditor(_ way: String) {
        tap("Add a recipe")
        tap(way)
    }

    private func button(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    private func tap(_ text: String) {
        let found = button(text)
        XCTAssertTrue(found.waitForExistence(timeout: 5), "Couldn't find \(text)")
        for _ in 0..<4 where !found.isHittable { app.swipeUp() }
        found.tap()
    }

    private func open(_ title: String) {
        let text = app.staticTexts[title].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5), "Couldn't find \(title)")
        for _ in 0..<4 where !text.isHittable { app.swipeUp() }
        text.tap()
    }
}
