import XCTest
@testable import Zusammen

final class RulesTests: XCTestCase {
    private func clip(_ id: String, step: String, author: String, at seconds: TimeInterval) -> Clip {
        Clip(id: id, recipeID: "r1", stepID: step, authorName: author, authorID: author, caption: "", video: nil,
             created: Date(timeIntervalSince1970: seconds))
    }

    func testLinesDropMarkersAndBlanks() {
        let text = "1. Salt the roast\n\n- Brown it hard\n  • Onions slow  \n2) Lid on"
        XCTAssertEqual(Rules.lines(from: text), ["Salt the roast", "Brown it hard", "Onions slow", "Lid on"])
    }

    func testVolleyIsOldestFirstAndOnlyThatStep() {
        let clips = [clip("b", step: "s1", author: "sam", at: 20), clip("a", step: "s1", author: "ruth", at: 10),
                     clip("c", step: "s2", author: "sam", at: 5)]
        XCTAssertEqual(Rules.volley(clips, stepID: "s1").map(\.id), ["a", "b"])
    }

    func testWaitingWhenLastClipIsNotTheCook() {
        let clips = [clip("a", step: "s1", author: "ruth", at: 10), clip("b", step: "s1", author: "sam", at: 20)]
        XCTAssertTrue(Rules.isWaitingForCook(clips, stepID: "s1", cookID: "ruth"))
        XCTAssertFalse(Rules.isWaitingForCook(clips + [clip("c", step: "s1", author: "ruth", at: 30)], stepID: "s1", cookID: "ruth"))
        XCTAssertFalse(Rules.isWaitingForCook([], stepID: "s1", cookID: "ruth"))
    }

    func testThanksIsNotAQuestion() {
        let asked = [clip("a", step: "s1", author: "sam", at: 10), clip("b", step: "s1", author: "ruth", at: 20)]
        XCTAssertTrue(Rules.canThank(asked, stepID: "s1", cookID: "ruth", myID: "sam"))
        XCTAssertFalse(Rules.canThank(asked, stepID: "s1", cookID: "ruth", myID: "ben"), "only the person who asked")
        XCTAssertFalse(Rules.canThank(asked, stepID: "s1", cookID: "ruth", myID: "ruth"), "not the cook")
        let thanked = asked + [clip("thanks-1", step: "s1", author: "sam", at: 30)]
        XCTAssertFalse(Rules.isWaitingForCook(thanked, stepID: "s1", cookID: "ruth"))
        XCTAssertFalse(Rules.canThank(thanked, stepID: "s1", cookID: "ruth", myID: "sam"), "thanked once per answer")
        XCTAssertEqual(Rules.volley(thanked, stepID: "s1").map(\.id), ["a", "b"])
        XCTAssertEqual(Rules.thanks(thanked, stepID: "s1").map(\.id), ["thanks-1"])
        // A real follow-up after thanks is waiting again.
        XCTAssertTrue(Rules.isWaitingForCook(thanked + [clip("c", step: "s1", author: "sam", at: 40)], stepID: "s1", cookID: "ruth"))
    }

    func testBrothIsPantryAndRoastIsMeat() {
        XCTAssertEqual(Rules.aisle(for: "beef broth"), "Pantry")
        XCTAssertEqual(Rules.aisle(for: "chuck roast"), "Meat and fish")
        XCTAssertEqual(Rules.aisle(for: "graham crackers"), "Pantry")
    }

    func testEveryTimeInAStep() {
        XCTAssertEqual(Rules.allMinutes(in: "Simmer 20 minutes. Meanwhile boil the pasta 10 mins, then rest 20 minutes."), [20, 10])
        XCTAssertEqual(Rules.allMinutes(in: "Bake 1 hour"), [60])
        XCTAssertEqual(Rules.allMinutes(in: "Stir well"), [])
    }

    func testWaitingStepsOnlyForMyRecipes() {
        let mine = Recipe(id: "r1", title: "Pot roast", story: "", ingredients: [], cookName: "Ruth", cookID: "ruth", cardPhoto: nil, created: .distantPast)
        let theirs = Recipe(id: "r2", title: "Brisket", story: "", ingredients: [], cookName: "Dave", cookID: "dave", cardPhoto: nil, created: .distantPast)
        let steps = [Step(id: "s1", recipeID: "r1", position: 1, text: "x"), Step(id: "s2", recipeID: "r2", position: 1, text: "y")]
        var other = clip("b", step: "s2", author: "sam", at: 20)
        other.recipeID = "r2"
        let clips = [clip("a", step: "s1", author: "sam", at: 10), other]
        XCTAssertEqual(Rules.waitingSteps(recipes: [mine, theirs], steps: steps, clips: clips, myID: "ruth").map(\.id), ["s1"])
    }

    func testByCookGroupsAndSorts() {
        let r = { (id: String, title: String, cook: String) in
            Recipe(id: id, title: title, story: "", ingredients: [], cookName: cook, cookID: cook, cardPhoto: nil, created: .distantPast)
        }
        let groups = Rules.byCook([r("1", "Pie", "Ruth"), r("2", "Brisket", "Dave"), r("3", "Biscuits", "Ruth")])
        XCTAssertEqual(groups.map(\.cook), ["Dave", "Ruth"])
        XCTAssertEqual(groups[1].recipes.map(\.title), ["Biscuits", "Pie"])
    }

    func testFileNameIsSafe() {
        XCTAssertEqual(Rules.fileName("The DeNoyer Family"), "The DeNoyer Family")
        XCTAssertEqual(Rules.fileName("../Oma's/Recipes"), "OmasRecipes")
        XCTAssertEqual(Rules.fileName("  /:  "), "Family cookbook")
    }

    func testAisles() {
        XCTAssertEqual(Rules.aisle(for: "eggs"), "Dairy and eggs")
        XCTAssertEqual(Rules.aisle(for: "beef, thin"), "Meat and fish")
        XCTAssertEqual(Rules.aisle(for: "onions"), "Produce")
        XCTAssertEqual(Rules.aisle(for: "mustard"), "Pantry")
        XCTAssertEqual(Rules.aisle(for: "salt"), "Spices")
        XCTAssertEqual(Rules.aisle(for: "flowers for the table"), "Other")
    }

    func testStepMinutes() {
        XCTAssertEqual(Rules.stepMinutes("Braise for 90 minutes"), 90)
        XCTAssertEqual(Rules.stepMinutes("Roll them tight"), 0)
    }

    func testMatchStepsFollowsRearrangedWording() {
        // Swapped steps keep their own videos.
        XCTAssertEqual(Rules.matchSteps(existing: ["A", "B", "C"], new: ["B", "A", "C"]), [1, 0, 2])
        // An edited line keeps the step it replaced; an extra line is new.
        XCTAssertEqual(Rules.matchSteps(existing: ["A", "B"], new: ["A", "B edited", "D"]), [0, 1, nil])
        // A removed step frees nothing for unchanged lines.
        XCTAssertEqual(Rules.matchSteps(existing: ["A", "B", "C"], new: ["A", "C"]), [0, 2])
    }

    func testFamilyNameConfirmIgnoresCaseSpacesAndQuotes() {
        XCTAssertTrue(Rules.namesMatch("  the denoyer   family ", "The DeNoyer Family"))
        XCTAssertTrue(Rules.namesMatch("Oma's Kitchen", "Oma\u{2019}s Kitchen"))
        XCTAssertFalse(Rules.namesMatch("The DeNoyer", "The DeNoyer Family"))
        XCTAssertFalse(Rules.namesMatch("", ""))
    }

    func testCountWording() {
        XCTAssertEqual(Rules.count(1, "recipe"), "1 recipe")
        XCTAssertEqual(Rules.count(12, "recipe"), "12 recipes")
        XCTAssertEqual(Rules.count(4, "person", plural: "people"), "4 people")
        XCTAssertEqual(Rules.count(0, "video"), "0 videos")
    }

    func testSpoonMeasuresShowShort() {
        XCTAssertEqual(Rules.tidyUnits("2 Tablespoons butter"), "2 tbsp butter")
        XCTAssertEqual(Rules.tidyUnits("1 table-spoon oil"), "1 tbsp oil")
        XCTAssertEqual(Rules.tidyUnits("1 tbs fresh lemon juice"), "1 tbsp fresh lemon juice")
        XCTAssertEqual(Rules.tidyUnits("2 T sugar"), "2 tbsp sugar")
        XCTAssertEqual(Rules.tidyUnits("1 1/2 teaspoons salt"), "1 1/2 tsp salt")
        XCTAssertEqual(Rules.tidyUnits("1 tea spoon cumin"), "1 tsp cumin")
        XCTAssertEqual(Rules.tidyUnits("½ tsp. pepper"), "½ tsp pepper")
        XCTAssertEqual(Rules.tidyUnits("1 t vanilla"), "1 tsp vanilla")
        XCTAssertEqual(Rules.tidyUnits("2 Tea bags"), "2 Tea bags")
        XCTAssertEqual(Rules.tidyUnits("Salt to taste"), "Salt to taste")
        XCTAssertEqual(Rules.scaled("1 Tablespoon honey", by: 2), "2 tbsp honey")
    }

    func testIngredientSpansBoldAmountAndName() {
        let text = Rules.tidyUnits("Stir in 2 tablespoons finely chopped fresh cilantro and 2 tablespoons sour cream. Turn off the heat. Taste and season with kosher salt as needed.")
        let ingredients = ["2 tablespoons finely chopped fresh cilantro", "2 tablespoons sour cream", "Kosher salt"]
        let bold = Rules.ingredientSpans(in: text, ingredients: ingredients).map { String(text[$0]) }
        XCTAssertEqual(bold, ["2 tbsp finely chopped fresh cilantro", "2 tbsp sour cream", "kosher salt"])
    }

    func testIngredientSpansLeaveOtherWordsAlone() {
        let text = "Turn off the heat and let it rest."
        XCTAssertTrue(Rules.ingredientSpans(in: text, ingredients: ["1 cup fresh basil"]).isEmpty)
    }

    func testOrdinals() {
        XCTAssertEqual([1, 2, 3, 4, 11, 12, 13, 21, 22, 101].map(Rules.ordinal),
                       ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "101st"])
    }

    func testCardLinesSortIntoIngredientsAndSteps() {
        let split = Rules.sortCardLines(["2 cups flour", "½ tsp salt", "Pinch of nutmeg", "Mix the dry things together.",
                                         "Bake 30 minutes at 350", "3 eggs, beaten"])
        XCTAssertEqual(split.ingredients, ["2 cups flour", "½ tsp salt", "Pinch of nutmeg", "3 eggs, beaten"])
        XCTAssertEqual(split.steps, ["Mix the dry things together.", "Bake 30 minutes at 350"])
    }

    func testAislesMatchWholeWords() {
        XCTAssertEqual(Rules.aisle(for: "graham crackers"), "Pantry")
        XCTAssertEqual(Rules.aisle(for: "eggplant"), "Produce")
        XCTAssertEqual(Rules.aisle(for: "peanut butter"), "Pantry")
        XCTAssertEqual(Rules.aisle(for: "watermelon"), "Produce")
        XCTAssertEqual(Rules.aisle(for: "aluminum foil"), "Other")
        XCTAssertEqual(Rules.aisle(for: "ham"), "Meat and fish")
        XCTAssertEqual(Rules.aisle(for: "eggs"), "Dairy and eggs")
        XCTAssertEqual(Rules.aisle(for: "milk"), "Dairy and eggs")
    }

    // MARK: Copies across families (1.1 story 5)

    private func entry(_ family: String, _ id: String, title: String = "Tuna Salad", cook: String = "g",
                       steps: [String] = ["Drain the tuna.", "Fold in the mayo."], copyOf: String? = nil,
                       created: TimeInterval = 0, updated: TimeInterval = 0) -> Rules.CopyEntry {
        var recipe = Recipe(id: id, title: title, story: "", ingredients: ["1 can tuna"], cookName: cook, cookID: cook,
                            cardPhoto: nil, created: Date(timeIntervalSince1970: created))
        recipe.copyOf = copyOf
        recipe.updated = Date(timeIntervalSince1970: updated)
        return Rules.CopyEntry(family: family, recipe: recipe, steps: steps)
    }

    func testLinkedCopiesThatReadTheSameShowOnce() {
        let groups = Rules.copyGroups([entry("oma", "r1"), entry("mine", "r2", copyOf: "r1", created: 5), entry("mine", "r3", title: "Lasagna")])
        XCTAssertEqual(groups, [[0, 1], [2]])
    }

    func testOlderCopiesGroupOnlyWhenTitleStepsAndAdderMatch() {
        XCTAssertEqual(Rules.copyGroups([entry("oma", "r1"), entry("mine", "r2")]).count, 1)
        XCTAssertEqual(Rules.copyGroups([entry("oma", "r1"), entry("mine", "r2", cook: "lena")]).count, 2)
        XCTAssertEqual(Rules.copyGroups([entry("oma", "r1"), entry("mine", "r2", steps: ["Drain the tuna."])]).count, 2)
    }

    func testTwoRecipesInOneFamilyNeverMerge() {
        XCTAssertEqual(Rules.copyGroups([entry("mine", "r1"), entry("mine", "r2", copyOf: "r1")]).count, 2)
        // A third family's copy joins one of them, never both.
        let groups = Rules.copyGroups([entry("mine", "r1"), entry("mine", "r2", copyOf: "r1"), entry("oma", "r3", copyOf: "r1")])
        XCTAssertEqual(groups.map(\.count).sorted(), [1, 2])
    }

    func testChangedCopySplitsAndSaysWhereFrom() {
        let entries = [entry("oma", "r1", updated: 1), entry("mine", "r2", steps: ["Drain the tuna well."], copyOf: "r1", updated: 9)]
        XCTAssertEqual(Rules.copyGroups(entries).count, 2)
        XCTAssertEqual(Rules.changedFrom(entries), [1: 0])
    }

    func testCopyOriginLineSplitsFromTheStory() {
        XCTAssertEqual(Rules.splitOrigin("From Oma's Kitchen.\n\nOma's favorite.").origin, "From Oma's Kitchen.")
        XCTAssertEqual(Rules.splitOrigin("From Oma's Kitchen.\n\nOma's favorite.").rest, "Oma's favorite.")
        XCTAssertNil(Rules.splitOrigin("Fresh from the garden.").origin)
    }
}
