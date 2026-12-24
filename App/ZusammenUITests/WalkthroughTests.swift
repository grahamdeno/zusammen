import XCTest

/// Walks the app's main journeys in the simulator with a made-up family (no iCloud) and keeps a screenshot of every
/// screen, so the design can be reviewed from real screens. A step that can't be found is recorded and the walk
/// carries on, so one missing button doesn't hide the rest of the screens.
final class WalkthroughTests: XCTestCase {
    private var app: XCUIApplication!
    private var look = "light"
    private var shot = 0

    override func setUp() {
        continueAfterFailure = true
    }

    func testLight() { walkEverything(look: "light") }
    func testDark() { walkEverything(look: "dark") }
    func testLargestText() { walkEverything(look: "largest-text") }

    // MARK: The walk

    private func walkEverything(look: String) {
        self.look = look
        XCUIDevice.shared.appearance = look == "dark" ? .dark : .light

        launch("-firstLaunch")
        firstLaunch()

        launch("-sampleFamily")
        home()
        families()
        addRecipe()
        recipeAndQuestion()
        cookStopAndComeBack()
        relaunchMidCook()
        finishCooking()
        shopping()
        if look == "light" {
            auditExtras()
        }
        settings()
        app.terminate()
    }

    /// Extra first-use audit checks covering gaps in journeys 3, 4, 6, 7, 8.
    private func auditExtras() {
        // 1. Shopping list populated after adding Tex-Mex Quesadilla: check off an item and inspect Clear menu.
        tap(buttonContaining: "Shopping list")
        snap("audit shopping populated")
        let tortilla = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "tortilla")).firstMatch
        if tortilla.waitForExistence(timeout: 2), tortilla.isHittable {
            tortilla.tap()
            wait(0.7)
            snap("audit shopping item checked")
        }
        tap(button: "Clear")
        snap("audit shopping clear menu")
        // Dismiss menu & close shopping list
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        wait(0.4)
        tap(button: "Done")

        // 2. Add recipe via link with invalid URL (check if error is visible near Import box).
        tap(buttonContaining: "Add a recipe")
        let linkBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "link")).firstMatch
        if linkBtn.waitForExistence(timeout: 2) {
            linkBtn.tap()
            wait(0.8)
            snap("audit add link open")
            type("not-a-valid-url", into: "Web address")
            tap(button: "Import")
            wait(1.5)
            snap("audit add link bad url top")
            app.swipeUp()
            app.swipeUp()
            snap("audit add link bad url bottom")
            // Also check DishCamera when no camera is available (simulates denied/unavailable).
            app.swipeDown()
            app.swipeDown()
            let takePhoto = app.buttons.matching(NSPredicate(format: "label == %@", "Take a photo")).firstMatch
            if takePhoto.waitForExistence(timeout: 2), takePhoto.isHittable {
                takePhoto.tap()
                wait(1.0)
                snap("audit dish camera unavailable")
                tap(button: "Cancel")
            }
            tap(button: "Cancel")
            let discard = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Discard")).firstMatch
            if discard.waitForExistence(timeout: 1.5), discard.isHittable { discard.tap(); wait(0.5) }
        }

        // 3. All families view & Add-from-All-families picker.
        tap(buttonContaining: "Your families")
        let allFam = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "All families")).firstMatch
        if allFam.waitForExistence(timeout: 2), allFam.isHittable {
            allFam.tap()
            wait(1.5)
            snap("audit all families home")
            tap(buttonContaining: "Add a recipe")
            tap(buttonContaining: "Type it")
            wait(0.8)
            snap("audit all families add where")
            app.swipeDown()
            wait(0.5)
        }
    }

    private func firstLaunch() {
        snap("first-launch welcome")
        tap(button: "I have an invite")
        snap("first-launch invite help")
        tap(button: "Back")
        tap(button: "Start a family")
        snap("first-launch start form")
        type("Sam Hale", into: "Your first and last name")
        snap("first-launch filled in")
        tap(button: "Start our family")
        wait(1.5)
        snap("new empty family home")
        app.terminate()
    }

    private func home() {
        wait(1)
        snap("home")
        app.swipeUp()
        snap("home scrolled")
        app.swipeDown(); app.swipeDown()
        tap(buttonContaining: "Search recipes")
        app.typeText("apple")
        snap("home search")
        tap(button: "Clear")
        tap(button: "Cancel")
    }

    private func families() {
        tap(buttonContaining: "Your families")
        snap("your families")
        tap(buttonContaining: "Manage")
        snap("family screen")
        app.swipeUp()
        snap("family screen scrolled")
        tap(buttonContaining: "Delete this family")
        snap("delete family confirm")
        goBack(); goBack()
        tap(button: "Done")
    }

    private func addRecipe() {
        tap(buttonContaining: "Add a recipe")
        snap("add menu three ways")
        tap(buttonContaining: "Type it")
        snap("add recipe empty")
        type("Grandpa's Chili", into: "Name, like Sunday pot roast")
        tap(buttonContaining: "Add an ingredient")
        app.typeText("2 lb ground beef\n1 can kidney beans\n2 tbsp chili powder")
        snap("add recipe ingredients as rows")
        tap(buttonContaining: "Add a step")
        app.typeText("Brown the beef.\nStir in everything else and simmer 30 minutes.")
        app.swipeUp()
        snap("add recipe steps as rows")
        tap(button: "Cancel")
        snap("discard recipe question")
        tap(button: "Keep editing")
        tap(button: "Add")
        wait(1.5)
        snap("lands on the new recipe")
        goBack()
        snap("home after adding")
    }

    private func recipeAndQuestion() {
        open(recipe: "Apple Cake")
        snap("recipe top")
        app.swipeUp()
        snap("recipe ingredients")
        app.swipeUp()
        snap("recipe steps")
        tap(buttonContaining: "Ask about this step")
        wait(1)
        snap("step questions and answers")
        tap(button: "Close")
        goBack()
    }

    private func cookStopAndComeBack() {
        open(recipe: "Tuna Salad")
        tap(button: "Cook this")
        wait(1)
        snap("cook get ready")
        tap(button: "Start cooking")
        snap("cook step 1")
        tap(buttonContaining: "tuna")
        snap("cook step 1 one ticked")
        tap(button: "Next step")
        snap("cook step 2")
        tap(button: "Close")
        snap("recipe after stopping, continue offered")
        tap(buttonContaining: "Continue at step")
        wait(1)
        snap("cook back at step 2")
    }

    /// Closing the app mid-cook and opening it again.
    private func relaunchMidCook() {
        app.terminate()
        launch("-sampleFamily")
        wait(1)
        snap("reopened app")
        open(recipe: "Tuna Salad")
        snap("recipe after reopening")
        tap(buttonContaining: "Continue at step")
        wait(1)
        snap("cook after reopening")
    }

    private func finishCooking() {
        for _ in 0..<4 where app.buttons["Next step"].exists { tap(button: "Next step") }
        snap("cook last step")
        tap(button: "Finish")
        wait(1)
        snap("finish screen")
        app.swipeUp()
        snap("finish screen scrolled")
        tap(button: "Done")
        wait(1)
        snap("home after finishing")
    }

    private func shopping() {
        tap(buttonContaining: "Shopping list")
        snap("shopping")
        tap(button: "Done")
        open(recipe: "Tex-Mex Quesadilla")
        tap(button: "Add to list")
        snap("added to list toast")
        tap(button: "More")
        snap("recipe more menu")
        app.swipeDown()
        goBack()
        open(recipe: "Apple Cake")
        tap(button: "More")
        tap(buttonContaining: "Make my version")
        snap("make my version editor")
        tap(button: "Cancel")
        tap(buttonContaining: "Discard")
        goBack()
    }

    private func settings() {
        tap(buttonContaining: "Settings")
        snap("settings")
        app.swipeUp()
        snap("settings scrolled")
        tap(button: "Done")
    }

    // MARK: Helpers

    private func launch(_ argument: String) {
        app = XCUIApplication()
        app.launchArguments = [argument]
        if look == "largest-text" {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        wait(1)
    }

    private func snap(_ name: String) {
        shot += 1
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = String(format: "%@-%02d-%@", look, shot, name.replacingOccurrences(of: " ", with: "-"))
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(button label: String) {
        let exact = NSPredicate(format: "label == %@", label)
        tapFirst(app.buttons.matching(exact), orAny: app.descendants(matching: .any).matching(exact), named: label)
    }

    private func tap(buttonContaining text: String) {
        let has = NSPredicate(format: "label CONTAINS[c] %@", text)
        tapFirst(app.buttons.matching(has), orAny: app.descendants(matching: .any).matching(has), named: text)
    }

    /// Taps the first matching element that can be tapped, scrolling a little if it's off screen.
    private func tapFirst(_ buttons: XCUIElementQuery, orAny any: XCUIElementQuery, named name: String) {
        for attempt in 0..<3 {
            for query in [buttons, any] {
                let found = query.allElementsBoundByIndex.first { $0.exists && $0.isHittable }
                if let found { found.tap(); wait(0.7); return }
            }
            if attempt == 0 { wait(1.5) } else { app.swipeUp() }
        }
        missing(name)
    }

    private func open(recipe title: String) {
        for _ in 0..<4 {
            let text = app.staticTexts[title].firstMatch
            if text.waitForExistence(timeout: 2), text.isHittable { text.tap(); wait(1); return }
            app.swipeUp()
        }
        missing("recipe \(title)")
    }

    private func type(_ text: String, into placeholder: String) {
        let field = app.textFields[placeholder].firstMatch
        let view = app.textViews[placeholder].firstMatch
        if field.waitForExistence(timeout: 3) { field.tap(); field.typeText(text) }
        else if view.exists { view.tap(); view.typeText(text) }
        else { missing("field \(placeholder)") }
    }

    private func goBack() {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 2) { back.tap(); wait(0.6) }
    }

    private func wait(_ seconds: Double) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "pause")], timeout: seconds)
    }

    private func missing(_ what: String) {
        snap("MISSING \(what)")
        XCTFail("Couldn't find \(what) (\(look))")
    }
}
