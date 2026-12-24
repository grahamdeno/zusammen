import XCTest
@testable import Zusammen

final class ImporterTests: XCTestCase {
    func testReadsRecipeFromGraphWithSections() {
        let html = """
        <html><head><script type="application/ld+json">
        {"@context":"https://schema.org","@graph":[{"@type":"WebPage","name":"Page"},
         {"@type":["Recipe"],"name":"Aunt June&#39;s Lemon Cake","description":"Bright &amp; easy.",
          "recipeIngredient":["2 cups flour","1 &frac12; cups sugar"],
          "recipeInstructions":[{"@type":"HowToSection","name":"Batter","itemListElement":[
            {"@type":"HowToStep","text":"Heat the oven to 350&deg;F."},{"@type":"HowToStep","text":"<b>Whisk</b> everything."}]},
            {"@type":"HowToStep","text":"Bake 40 minutes."}]}]}
        </script></head><body></body></html>
        """
        let recipe = RecipeImporter.parse(html: html)
        XCTAssertEqual(recipe?.title, "Aunt June's Lemon Cake")
        XCTAssertEqual(recipe?.story, "Bright & easy.")
        XCTAssertEqual(recipe?.ingredients, ["2 cups flour", "1 ½ cups sugar"])
        XCTAssertEqual(recipe?.steps, ["Heat the oven to 350°F.", "Whisk everything.", "Bake 40 minutes."])
    }

    func testReadsPlainTextInstructions() {
        let html = #"<script type='application/ld+json'>{"@type":"Recipe","name":"Toast","recipeInstructions":"1. Slice bread\n2. Toast it"}</script>"#
        XCTAssertEqual(RecipeImporter.parse(html: html)?.steps, ["Slice bread", "Toast it"])
    }

    func testNoRecipeOnPage() {
        XCTAssertNil(RecipeImporter.parse(html: "<html><body>Just a blog post</body></html>"))
        XCTAssertNil(RecipeImporter.parse(html: #"<script type="application/ld+json">{"@type":"Article","name":"x"}</script>"#))
    }

    func testMinutesInStep() {
        XCTAssertEqual(Rules.minutes(in: "Simmer for 20 minutes, stirring"), 20)
        XCTAssertEqual(Rules.minutes(in: "Bake 1 to 2 hours at 300°"), 120)
        XCTAssertEqual(Rules.minutes(in: "Rest 5-10 mins"), 10)
        XCTAssertNil(Rules.minutes(in: "Salt the roast all over"))
        XCTAssertNil(Rules.minutes(in: "Heat to 350 degrees"))
    }

    func testIngredientsUsedInStep() {
        let ingredients = ["1 can tuna, drained", "1 tbsp lemon juice", "2 tbsp orange juice", "1/4 red onion, diced",
                           "2 dill pickles, chopped", "1 apple, cubed", "1/2 cup frozen peas", "1 cup jalapeño chips",
                           "1/3 cup mayonnaise", "1 tsp wasabi", "Salt and pepper to taste"]
        let step1 = "In a bowl combine tuna, lemon juice, red onion, dill pickles, apple, peas, and jalapeno chips."
        XCTAssertEqual(Rules.ingredientsUsed(in: step1, ingredients: ingredients),
                       ["1 can tuna, drained", "1 tbsp lemon juice", "1/4 red onion, diced", "2 dill pickles, chopped",
                        "1 apple, cubed", "1/2 cup frozen peas", "1 cup jalapeño chips"])
        XCTAssertEqual(Rules.ingredientsUsed(in: "Mix together mayo and wasabi.", ingredients: ingredients),
                       ["1/3 cup mayonnaise", "1 tsp wasabi"])
        XCTAssertEqual(Rules.ingredientsUsed(in: "Season with salt.", ingredients: ingredients), ["Salt and pepper to taste"])
        XCTAssertEqual(Rules.ingredientsUsed(in: "Toss salad and enjoy!", ingredients: ingredients), [])
        let tex = ["1 tablespoon neutral oil, such as canola", "1 cup frozen corn kernels", "1 medium red bell pepper, diced (about 3/4 cup)"]
        XCTAssertEqual(Rules.ingredientsUsed(in: "Heat 1 tablespoon neutral oil in a large skillet. Add corn and bell pepper.", ingredients: tex), tex)
    }

    func testSplitAmount() {
        XCTAssertEqual(Rules.splitAmount("1 1/2 cups flour, sifted").amount, "1 1/2 cups")
        XCTAssertEqual(Rules.splitAmount("1 1/2 cups flour, sifted").item, "flour, sifted")
        XCTAssertEqual(Rules.splitAmount("½ red onion").amount, "½")
        XCTAssertEqual(Rules.splitAmount("Salt to taste").amount, "")
    }

    func testDefaultFamilyName() {
        XCTAssertEqual(Rules.defaultFamilyName(for: "Graham DeNoyer"), "The DeNoyer Family")
        XCTAssertEqual(Rules.defaultFamilyName(for: "Graham"), "Graham's family")
        XCTAssertEqual(Rules.defaultFamilyName(for: ""), "Your family")
    }

    func testFoodCategory() {
        func r(_ title: String, _ ingredients: [String] = []) -> Recipe {
            Recipe(id: title, title: title, story: "", ingredients: ingredients, cookName: "A", cookID: "a", cardPhoto: nil, created: .distantPast)
        }
        XCTAssertEqual(FoodCategory.of(r("Tuna Salad")), .salads)
        XCTAssertEqual(FoodCategory.of(r("Grandma's Potato Salad")), .salads)
        XCTAssertEqual(FoodCategory.of(r("Chicken Noodle Soup")), .soups)
        XCTAssertEqual(FoodCategory.of(r("Banana Bread")), .breads)
        XCTAssertEqual(FoodCategory.of(r("Sunday Pot Roast")), .mains)
        XCTAssertEqual(FoodCategory.of(r("Pecan Pie")), .desserts)
        XCTAssertEqual(FoodCategory.of(r("Aunt June's Special", ["2 cups flour", "1 cup sugar", "cake pan"])), .desserts)
        XCTAssertEqual(FoodCategory.of(r("The thing Dad makes")), .favorites)
    }

    func testShoppingQuantities() {
        XCTAssertEqual(Rules.quantity("1 1/2"), 1.5)
        XCTAssertEqual(Rules.quantity("½"), 0.5)
        XCTAssertEqual(Rules.quantity("1½"), 1.5)
        XCTAssertEqual(Rules.quantity("2-3"), 3)
        XCTAssertNil(Rules.quantity(""))
        XCTAssertEqual(Rules.format(1.5), "1½")
        XCTAssertEqual(Rules.format(1.0 / 3), "⅓")
        XCTAssertEqual(Rules.format(2), "2")
    }

    func testShoppingMerge() {
        let list = Rules.merge(["1 cup sugar", "1/2 cup sugar", "2 tbsp sugar", "1 can tuna, drained", "1 can tuna", "Salt to taste", "salt"])
        XCTAssertEqual(list.map(Rules.describe), ["1½ cup sugar", "2 tbsp sugar", "2 can tuna", "salt to taste", "salt"])
    }

    func testSearchAndScaling() {
        let recipe = Recipe(id: "r", title: "Tuna Salad", story: "", ingredients: ["1 tsp wasabi"], cookName: "Graham DeNoyer",
                            cookID: "g", cardPhoto: nil, created: .distantPast)
        let steps = [Step(id: "s", recipeID: "r", position: 1, text: "Mix the jalapeño chips in")]
        XCTAssertTrue(Rules.matches(recipe, steps: steps, query: "wasabi"))
        XCTAssertTrue(Rules.matches(recipe, steps: steps, query: "jalapeno tuna"))
        XCTAssertTrue(Rules.matches(recipe, steps: steps, query: "graham"))
        XCTAssertFalse(Rules.matches(recipe, steps: steps, query: "brisket"))
        XCTAssertEqual(Rules.scaled("1 1/2 cups flour, sifted", by: 2), "3 cups flour, sifted")
        XCTAssertEqual(Rules.scaled("1 can tuna", by: 0.5), "½ can tuna")
        XCTAssertEqual(Rules.scaled("Salt to taste", by: 2), "Salt to taste")
    }

    func testClampStep() {
        XCTAssertEqual(Rules.clampStep(-1, count: 5), 0)
        XCTAssertEqual(Rules.clampStep(7, count: 5), 4)
        XCTAssertEqual(Rules.clampStep(2, count: 5), 2)
        XCTAssertEqual(Rules.clampStep(3, count: 0), 0)
    }

    func testNotesInStepsGoToTheStory() {
        XCTAssertTrue(RecipeImporter.isNote("Ingredient/equipment variations: You can use a griddle."))
        XCTAssertTrue(RecipeImporter.isNote("Make ahead: Up to 2 days."))
        XCTAssertTrue(RecipeImporter.isNote("Storage: Refrigerate for up to 4 days."))
        XCTAssertFalse(RecipeImporter.isNote("Stir in 2 tablespoons sour cream."))
        XCTAssertFalse(RecipeImporter.isNote("Store-bought tortillas work; warm them first."))
    }

    func testRunTogetherSentencesGetASpace() {
        XCTAssertEqual(RecipeImporter.clean("Cook more at a time.Make ahead: yes"), "Cook more at a time. Make ahead: yes")
        XCTAssertEqual(RecipeImporter.clean("Heat to 350°F. Bake."), "Heat to 350°F. Bake.")
    }
}
