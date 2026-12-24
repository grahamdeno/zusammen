import XCTest

/// First-use audit: what a brand-new person sees, does and gets stuck on. Same made-up families as the walkthrough
/// (no iCloud). Each screen keeps a screenshot, and where it matters a list of the buttons that person could tap.
final class NewUserAudit: XCTestCase {
    private var app: XCUIApplication!
    private var part = ""
    private var shot = 0

    override func setUp() {
        continueAfterFailure = true
        XCUIDevice.shared.appearance = .light
    }

    /// Someone who starts a family alone: the empty home, the first recipe, then touching their own steps.
    func testAloneInANewFamily() {
        begin("alone", "-firstLaunch")
        tap("Start a family", exact: true)
        type("Sam Hale", into: "Your first and last name")
        tap("Start our family")
        pause(1.5)
        snap("empty home", list: true)
        tap("Add the one everyone")
        snap("add from For you")
        type("Grandma's Chili", into: "Name, like Sunday pot roast")
        tap("Add an ingredient")
        app.typeText("2 lb ground beef\n1 can kidney beans")
        app.swipeUp()
        snap("name and ingredients but no steps", list: true)
        note("Add enabled without steps: \(app.navigationBars.buttons["Add"].isEnabled)")
        tap("Add a step")
        app.typeText("Brown the beef.\nSimmer 30 minutes.")
        tap("Add", exact: true)
        pause(2)
        snap("after adding, any system prompt")
        answerSystemPrompt()
        snap("the new recipe", list: true)
        app.swipeUp()
        tap("Brown the beef")
        pause(1.5)
        snap("tapped own step", list: true)
        tap("Continue", exact: true)
        pause(2)
        answerSystemPrompt(); answerSystemPrompt()
        pause(1)
        snap("after continue", list: true)
        tap("Cancel", exact: true)
        pause(1)
        snap("after cancelling the camera", list: true)
        tap("Close", exact: true)
        goBack()
        pause(1)
        snap("home with one recipe", list: true)
        tap("Invite your family")
        pause(1)
        snap("invite from home (sample has no iCloud share)", list: true)
    }

    /// The promise on the first screen: stuck on a step, ask the cook. Tried from cook mode on someone else's recipe.
    func testStuckWhileCooking() {
        begin("stuck", "-sampleFamily")
        open("Apple Cake")
        tap("Cook this")
        snap("get ready", list: true)
        for _ in 0..<3 where !app.buttons["Start cooking"].isHittable { app.swipeUp() }
        tap("Start cooking")
        snap("step 1", list: true)
        note("Any Ask button on step 1: \(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'ask'")).count > 0)")
        tap("More", exact: true)
        snap("step 1 more menu", list: true)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
        pause(0.7)
        tap("Next step"); tap("Next step")
        snap("step 3 which has a question", list: true)
        tap("Watch 1 video")
        pause(1)
        snap("what Watch 1 video opens", list: true)
        tap("Close", exact: true)
        tap("Close", exact: true)
        pause(1)
        app.swipeUp()
        snap("recipe page steps")
        tap("Whisk the eggs")
        pause(1.5)
        snap("tapped Omas step 2", list: true)
    }

    /// Paste a link, with real recipe pages, then a page that isn't a recipe.
    func testImport() {
        let pages = ["https://www.allrecipes.com/recipe/10813/best-chocolate-chip-cookies/",
                     "https://sallysbakingaddiction.com/chocolate-chip-cookies/",
                     "https://www.seriouseats.com/the-food-lab-best-chocolate-chip-cookie-recipe",
                     "https://www.foodnetwork.com/recipes/alton-brown/baked-macaroni-and-cheese-recipe-1939524",
                     "https://example.com"]
        for (index, page) in pages.enumerated() {
            begin("import\(index + 1)", "-sampleFamily")
            tap("Add a recipe")
            if index == 0 { snap("add menu", list: true) }
            tap("a link")
            if index == 0 { snap("import empty") }
            type(page, into: "Web address")
            tap("Import", exact: true)
            _ = app.buttons["Import"].waitForExistence(timeout: 25)
            pause(2)
            snap("result")
            let failure = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'be imported' OR label CONTAINS[c] 'be opened' OR label CONTAINS[c] 'too large'")).firstMatch
            let read = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Read '")).firstMatch
            note("\(page) | success: \(read.exists ? read.label : "no") | error: \(failure.exists ? failure.label : "none") | error visible on screen: \(failure.exists && app.windows.firstMatch.frame.contains(failure.frame) && failure.isHittable) | error y: \(failure.exists ? failure.frame.minY : -1) of \(app.windows.firstMatch.frame.height)")
            if failure.exists {
                app.swipeUp(); app.swipeUp(); app.swipeUp()
                snap("scrolled to the bottom")
            }
            app.terminate()
        }
    }

    /// The dish camera with no working camera. The simulator has none, which takes the same path as Camera denied.
    func testDishCameraWithoutCamera() {
        begin("dishcamera", "-sampleFamily")
        tap("Add a recipe")
        tap("Type it")
        tap("Take a photo", exact: true)
        pause(1.5)
        answerSystemPrompt()
        snap("dish camera with no camera", list: true)
        tap("Take the photo", exact: true)
        pause(4)
        note("app state after the shutter: \(app.state.rawValue) (4 is running in front, 1 is not running)")
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "audit-dishcamera-02-after-the-shutter"; picture.lifetime = .keepAlways
        add(picture)
    }

    /// The first timer a person ever starts, with notifications allowed, then the same with them refused.
    func testFirstTimerAllowed() { firstTimer("timerallowed", answer: "Allow") }
    func testFirstTimerDenied() { firstTimer("timerdenied", answer: "Don\u{2019}t Allow") }

    private func firstTimer(_ part: String, answer: String) {
        begin(part, "-sampleFamily")
        // Not Tuna Salad: its name is also on the question at the top of home.
        open("Apple Cake")
        tap("Cook this")
        for _ in 0..<3 where !app.buttons["Start cooking"].isHittable { app.swipeUp() }
        tap("Start cooking")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for round in 1...2 {
            tap("Timer", exact: true)
            tap("1 min", exact: true)
            let started = Date()
            let button = system.buttons[answer]
            if button.waitForExistence(timeout: 4) { button.tap(); note("round \(round): answered the system question with \(answer)") }
            pause(1.5)
            snap("round \(round) timer running", list: true)
            XCUIDevice.shared.press(.home)
            var rang = false
            while Date().timeIntervalSince(started) < 75 {
                if system.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'minutes are up'")).firstMatch.exists { rang = true; break }
                pause(0.5)
            }
            let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            picture.name = "audit-\(part)-round-\(round)-when-due"; picture.lifetime = .keepAlways
            add(picture)
            note("round \(round): alert appeared: \(rang) after \(Int(Date().timeIntervalSince(started))) s")
            app.activate()
            pause(2)
            snap("round \(round) back in the app", list: true)
            if app.buttons["Stop"].firstMatch.exists { app.buttons["Stop"].firstMatch.tap() }
        }
    }

    // MARK: Helpers

    private func begin(_ part: String, _ argument: String) {
        self.part = part
        shot = 0
        app = XCUIApplication()
        // Start with no draft left over from an earlier part.
        app.launchArguments = [argument, "-recipeDraft", ""]
        app.launch()
        pause(1.5)
    }

    private func snap(_ name: String, list: Bool = false) {
        shot += 1
        let title = String(format: "audit-%@-%02d-%@", part, shot, name.replacingOccurrences(of: " ", with: "-"))
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = title
        picture.lifetime = .keepAlways
        add(picture)
        if list {
            let labels = app.buttons.allElementsBoundByIndex.filter { $0.exists && $0.isHittable }.map { "\($0.label)\($0.isEnabled ? "" : " (disabled)")" }
            print("AUDIT \(title) buttons: \(labels.joined(separator: " | "))")
        }
    }

    private func note(_ text: String) { print("AUDIT \(part) note: \(text)") }

    private func tap(_ text: String, exact: Bool = false) {
        let match = NSPredicate(format: exact ? "label == %@" : "label CONTAINS[c] %@", text)
        for attempt in 0..<3 {
            for query in [app.buttons.matching(match), app.descendants(matching: .any).matching(match)] {
                if let found = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable && $0.isEnabled }) {
                    found.tap(); pause(0.8); return
                }
            }
            if attempt == 0 { pause(1.5) } else { app.swipeUp() }
        }
        snap("MISSING \(text)", list: true)
        note("couldn't find \(text)")
    }

    private func open(_ title: String) {
        let text = app.staticTexts[title].firstMatch
        for _ in 0..<4 {
            if text.waitForExistence(timeout: 2), text.isHittable { text.tap(); pause(1); return }
            app.swipeUp()
        }
        note("couldn't open \(title)")
    }

    private func type(_ text: String, into placeholder: String) {
        for field in [app.textFields[placeholder].firstMatch, app.textViews[placeholder].firstMatch]
        where field.waitForExistence(timeout: 3) { field.tap(); field.typeText(text); return }
        note("couldn't type into \(placeholder)")
    }

    private func answerSystemPrompt() {
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "OK"] where system.buttons[label].waitForExistence(timeout: 1.5) { system.buttons[label].tap(); pause(0.8); return }
    }

    private func goBack() {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 2) { back.tap(); pause(0.8) }
    }

    private func pause(_ seconds: Double) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "pause")], timeout: seconds)
    }
}
