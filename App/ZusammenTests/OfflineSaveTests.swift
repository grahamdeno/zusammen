import CloudKit
import XCTest
@testable import Zusammen

/// Opened with no signal, the app shows the last copy without having reached iCloud. Tests never reach iCloud either,
/// so the store is in that same state here: every save has to fail out loud, so the screen keeps what was made.
@MainActor
final class OfflineSaveTests: XCTestCase {
    private let recipe = Recipe(id: "recipe-1", title: "Chili", story: "", ingredients: [], cookName: "Sam", cookID: "sam",
                                cardPhoto: nil, created: Date())

    private func assertOffline(_ what: String, _ save: () async throws -> Void) async {
        do {
            try await save()
            XCTFail("\(what) reported success without reaching iCloud")
        } catch {
            XCTAssertEqual((error as? CKError)?.code, .networkUnavailable, what)
        }
    }

    func testSavesFailOutLoudWithoutAConnection() async {
        let store = CloudStore.shared
        await assertOffline("A recipe") {
            _ = try await store.addRecipe(title: "Chili", story: "", ingredients: [], steps: ["Simmer."], card: nil)
        }
        await assertOffline("A question") {
            _ = try await store.addClip(recipeID: "recipe-1", stepID: "step-1", video: nil, caption: "How long?")
        }
        await assertOffline("An I made it post") {
            try await store.postMade(recipe: self.recipe, caption: "Good")
        }
        await assertOffline("A shopping item") {
            try await store.saveShopping([ShoppingList.Item(unit: "", name: "beans")], family: "family-1")
        }
    }
}
