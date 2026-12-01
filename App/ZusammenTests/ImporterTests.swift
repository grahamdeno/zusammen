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

    func testClampStep() {
        XCTAssertEqual(Rules.clampStep(-1, count: 5), 0)
        XCTAssertEqual(Rules.clampStep(7, count: 5), 4)
        XCTAssertEqual(Rules.clampStep(2, count: 5), 2)
        XCTAssertEqual(Rules.clampStep(3, count: 0), 0)
    }
}
