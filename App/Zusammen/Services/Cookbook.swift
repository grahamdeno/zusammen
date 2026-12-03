import UIKit

/// Builds a printable PDF cookbook of the current family's recipes, on the phone.
/// Nothing is sent anywhere: the person chooses where the file goes from the share sheet.
enum Cookbook {
    static func make(title: String, recipes: [Recipe], steps: [Step]) -> URL? {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
        let margin: CGFloat = 54
        let width = page.width - margin * 2
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(Rules.fileName(title) + ".pdf")

        let pine = UIColor(red: 0.12, green: 0.27, blue: 0.22, alpha: 1)
        let display = UIFont(name: "ZusammenDisplay-ExtraBold", size: 34) ?? .boldSystemFont(ofSize: 34)
        let heading = UIFont(name: "ZusammenHeading-Bold", size: 24) ?? .boldSystemFont(ofSize: 24)
        let sub = UIFont(name: "ZusammenHeading-Bold", size: 15) ?? .boldSystemFont(ofSize: 15)
        let body = UIFont.systemFont(ofSize: 12)
        let small = UIFont.italicSystemFont(ofSize: 11)

        do {
            try renderer.writePDF(to: url) { context in
                var y: CGFloat = 0

                func newPage() { context.beginPage(); y = margin }
                func draw(_ text: String, _ font: UIFont, color: UIColor = .black, after: CGFloat = 6) {
                    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                    let string = NSAttributedString(string: text, attributes: attributes)
                    let height = ceil(string.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                          options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
                    if y + height > page.height - margin { newPage() }
                    string.draw(with: CGRect(x: margin, y: y, width: width, height: height),
                                options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                    y += height + after
                }

                // Cover and contents.
                newPage()
                y = 220
                draw(title, display, color: pine, after: 12)
                draw("Family recipes", sub, color: .darkGray, after: 40)
                for recipe in recipes { draw("\(recipe.title)  ·  \(recipe.cookName)", body, after: 4) }

                for recipe in recipes {
                    newPage()
                    draw(recipe.title, heading, color: pine, after: 4)
                    draw("From \(recipe.cookName)", small, color: .darkGray, after: 14)
                    if let photo = recipe.picture, let image = UIImage(contentsOfFile: photo.path) {
                        let ratio = image.size.height / max(image.size.width, 1)
                        let height = min(width * ratio, 260)
                        let drawWidth = height / max(ratio, 0.01)
                        image.draw(in: CGRect(x: margin, y: y, width: min(drawWidth, width), height: height))
                        y += height + 14
                    }
                    if !recipe.story.isEmpty { draw(recipe.story, small, color: .darkGray, after: 14) }
                    if !recipe.ingredients.isEmpty {
                        draw("Ingredients", sub, color: pine, after: 6)
                        for line in recipe.ingredients { draw("•  " + line, body, after: 3) }
                        y += 10
                    }
                    let mine = steps.filter { $0.recipeID == recipe.id }.sorted { $0.position < $1.position }
                    if !mine.isEmpty {
                        draw("Steps", sub, color: pine, after: 6)
                        for (index, step) in mine.enumerated() { draw("\(index + 1).  " + step.text, body, after: 6) }
                    }
                }
            }
            return url
        } catch {
            return nil
        }
    }
}
