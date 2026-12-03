import AVFoundation
import SwiftUI
import UIKit

/// Zusammen's approved palette (docs/design-system/README.md).
enum Theme {
    /// A color with a light and a dark version, following the phone's appearance.
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }

    // Grounds and text
    static let cream = adaptive(0xF5EFE4, 0x15120F)      // screen background
    static let paper = adaptive(0xFBF8F2, 0x221E19)      // cards
    static let field = adaptive(0xFFFFFF, 0x2B2620)      // text fields and the current step
    static let ink = adaptive(0x1D1A16, 0xF3EDE3)        // main text
    static let muted = adaptive(0x5E584F, 0xB4AB9E)      // secondary text
    static let line = adaptive(0xE6DFD2, 0x3B352E)       // hairlines

    // Brand colors used as text or icons: lighter in the dark so they stay readable
    static let pine = adaptive(0x23402F, 0x9CCBA9)
    static let hearth = adaptive(0xA3322A, 0xF08C79)
    static let goldDeep = adaptive(0xA8741F, 0xE0B25A)

    // Brand colors used as fills behind white text: the same in light and dark
    static let pineFill = Color(UIColor(hex: 0x23402F))
    static let pineDeep = Color(UIColor(hex: 0x172C20))
    static let hearthFill = Color(UIColor(hex: 0xA3322A))
    static let gold = Color(UIColor(hex: 0xD9A441))
    static let ember = Color(UIColor(hex: 0xE0664F))
    static let creamFixed = Color(UIColor(hex: 0xF5EFE4))

    /// Avatar colors, each dark enough for white initials.
    static let avatarColors: [Color] = [
        pineFill, hearthFill, Color(UIColor(hex: 0xA8741F)),
        Color(UIColor(hex: 0x2F4A5C)), Color(UIColor(hex: 0x6A4C7A)), Color(UIColor(hex: 0x7A4A2E)),
    ]
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Font {
    /// Bricolage Grotesque ExtraBold (bundled as Zusammen Display), scaling with Dynamic Type.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("ZusammenDisplay-ExtraBold", size: size, relativeTo: style)
    }

    /// Bricolage Grotesque Bold (bundled as Zusammen Heading), scaling with Dynamic Type.
    static func heading(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        .custom("ZusammenHeading-Bold", size: size, relativeTo: style)
    }
}

/// The main action on a screen: a full-width word button, at least 52 points tall.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.hearthFill
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(.white)
            .background(color.opacity(configuration.isPressed ? 0.85 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .shadow(color: color.opacity(0.25), radius: 10, y: 4)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(Theme.pine)
            .background(Theme.paper, in: Capsule())
            .overlay(Capsule().stroke(Theme.pine.opacity(0.25), lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A small rounded label, like "New" or "Kept by Ruth".
struct Tag: View {
    let text: String
    var color: Color = Theme.hearthFill
    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color, in: Capsule())
    }
}

/// Profile pictures of the family, by iCloud user and by name. Mine is also kept on this iPhone.
@MainActor
final class MemberPhotos: ObservableObject {
    static let shared = MemberPhotos()
    @Published private(set) var byID: [String: URL] = [:]
    @Published private(set) var byName: [String: URL] = [:]
    @Published private(set) var mine: URL?
    var myID = ""
    private var images: [URL: UIImage] = [:]
    private let mineFile: URL

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        mineFile = support.appendingPathComponent("my-photo.jpg")
        mine = FileManager.default.fileExists(atPath: mineFile.path) ? mineFile : nil
    }

    func set(userID: String, name: String, photo: URL?) {
        if !userID.isEmpty { byID[userID] = photo }
        if !name.isEmpty { byName[name] = photo }
    }

    func setMine(_ jpeg: Data?) {
        images[mineFile] = nil
        if let jpeg {
            try? jpeg.write(to: mineFile)
            mine = mineFile
        } else {
            try? FileManager.default.removeItem(at: mineFile)
            mine = nil
        }
    }

    func image(userID: String?, name: String) -> UIImage? {
        let url: URL?
        if let userID, userID == myID, !myID.isEmpty { url = mine }
        else if let userID, let found = byID[userID] { url = found }
        else { url = byName[name] }
        guard let url else { return nil }
        if let hit = images[url] { return hit }
        let image = UIImage(contentsOfFile: url.path)
        images[url] = image
        return image
    }
}

/// A person's picture, or their initials in a colored circle. The color comes from their name, so it's the same everywhere.
struct Avatar: View {
    let name: String
    var userID: String? = nil
    var size: CGFloat = 40
    var ring: Color? = nil
    @ObservedObject private var photos = MemberPhotos.shared

    var body: some View {
        let initials = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
        Group {
            if let image = photos.image(userID: userID, name: name) {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Self.color(for: name))
                    .frame(width: size, height: size)
                    .overlay(
                        Text(initials.isEmpty ? "?" : initials)
                            .font(.system(size: size * 0.38, weight: .semibold))
                            .foregroundStyle(.white)
                    )
            }
        }
        .overlay(Circle().stroke(ring ?? .clear, lineWidth: size > 50 ? 3 : 2).padding(-3))
        .accessibilityHidden(true)
    }

    static func color(for name: String) -> Color {
        let sum = name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return Theme.avatarColors[abs(sum) % Theme.avatarColors.count]
    }
}

/// Overlapping faces of the people in a volley.
struct FacePile: View {
    let names: [String]
    var size: CGFloat = 26
    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(Array(names.prefix(4).enumerated()), id: \.offset) { _, name in
                Avatar(name: name, size: size).overlay(Circle().stroke(Theme.paper, lineWidth: 2))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(names.joined(separator: ", "))
    }
}

/// A still frame from a clip, made on the phone and kept in memory.
@MainActor
final class Thumbnails: ObservableObject {
    static let shared = Thumbnails()
    private var cache: [URL: UIImage] = [:]

    func image(for url: URL) async -> UIImage? {
        if let hit = cache[url] { return hit }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 800, height: 800)
        guard let cg = try? await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600)).image else { return nil }
        let image = UIImage(cgImage: cg)
        cache[url] = image
        return image
    }
}

/// Shows a recipe's picture: the card photo, else a frame from its newest video, else the bowls on pine.
struct RecipeImage: View {
    let photo: URL?
    let video: URL?
    @State private var still: UIImage?

    var body: some View {
        // The picture fills whatever frame it's given and is cropped to it; it never widens the layout.
        Color.clear
            .overlay {
                ZStack {
                    if let photo, let image = UIImage(contentsOfFile: photo.path) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else if let still {
                        Image(uiImage: still).resizable().scaledToFill()
                    } else {
                        LinearGradient(colors: [Theme.pineFill, Theme.pineDeep], startPoint: .top, endPoint: .bottom)
                        AppMark(background: false).padding(28).opacity(0.9)
                    }
                }
            }
            .clipped()
        .task(id: video) {
            if photo == nil, let video { still = await Thumbnails.shared.image(for: video) }
        }
        .accessibilityHidden(true)
    }
}

/// Clips this person has already watched, kept on this phone only.
enum WatchLog {
    private static let key = "watchedClips"

    static func isWatched(_ id: String) -> Bool {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? []).contains(id)
    }

    static func markWatched(_ id: String) {
        var set = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
        guard set.insert(id).inserted else { return }
        UserDefaults.standard.set(Array(set), forKey: key)
    }

    /// New to me: posted by someone else and not watched yet.
    static func unwatched(_ clips: [Clip], myID: String) -> [Clip] {
        clips.filter { $0.authorID != myID && !isWatched($0.id) }
    }
}
