import AVFoundation
import ImageIO
import SwiftUI
import UIKit

/// Zusammen's palette (docs/design-system/README.md, revised 2026-12-03): white, near-black and one accent, plum.
/// Dark mode is plum.
enum Theme {
    /// A soft plum wash for title tiles and selected chips (lilac in light, deep plum in dark).
    static let wash = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x3A2540) : UIColor(hex: 0xF3E8F4) })
    /// A color with a light and a dark version, following the appearance.
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }

    // Grounds and text (light, plum dark)
    static let ground = adaptive(0xFFFFFF, 0x1C1320)  // screen background
    static let card = adaptive(0xF7F5F8, 0x2A1D30)    // cards
    static let field = adaptive(0xF1EEF2, 0x35263C)   // text fields and the current step
    static let ink = adaptive(0x1A1220, 0xF5EEF3)     // main text
    static let muted = adaptive(0x5F5566, 0xBFB2C4)   // secondary text
    static let line = adaptive(0xE6E1E8, 0x45344C)    // hairlines

    /// The accent as text or icons: lighter in the dark so it stays readable.
    static let accent = adaptive(0x6B2E6F, 0xD7A6DB)
    /// Warnings and destructive actions only.
    static let danger = adaptive(0xB4351F, 0xF29482)

    /// The accent as a fill behind white text: the same in light and dark.
    static let accentFill = Color(UIColor(hex: 0x6B2E6F))
    static let accentDeep = Color(UIColor(hex: 0x4E1F52))
    static let dangerFill = Color(UIColor(hex: 0xB4351F))
    /// The record button, and nothing else.
    static let record = Color(UIColor(hex: 0xD93A2B))
    /// Rings and selection marks.
    static let ring = Color(UIColor(hex: 0x8E4A92))
    /// A line to check (a scanned line that was hard to read): soft amber, never the only signal.
    static let checkWash = adaptive(0xFFF4D6, 0x3A3020)
    static let warn = adaptive(0x7A5A10, 0xE8C877)
    /// Text on the accent fill.
    static let onAccent = Color.white

    /// Avatar colors: shades of plum and neutral, each dark enough for white initials.
    static let avatarColors: [Color] = [
        accentFill, Color(UIColor(hex: 0x4E1F52)), Color(UIColor(hex: 0x5F5566)),
        Color(UIColor(hex: 0x7A4580)), Color(UIColor(hex: 0x3D3442)), Color(UIColor(hex: 0x8E4A92)),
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
/// A word that acts, like "Back" or "Record a video instead": bold plum, at least 44 points tall, tappable across its box.
struct TextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .foregroundStyle(Theme.accent)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// The main button. A plain plum fill inside content; Liquid Glass only when it floats over content
/// (Add a recipe on home, Cook this on a recipe), as `PrimaryButtonStyle(floating: true)`.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.accentFill
    var floating = false
    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(.white)
            .contentShape(Capsule())
        Group {
            if floating {
                label.glassCapsule(tint: color, pressed: configuration.isPressed)
            } else {
                label.background(color.opacity(configuration.isPressed ? 0.85 : 1), in: Capsule())
            }
        }
        .pressFeel(configuration.isPressed)
        .contentShape(Capsule())
    }
}

extension View {
    /// Liquid Glass tinted with the accent on iOS 26 and later; a solid capsule before that.
    func glassCapsule(tint: Color, pressed: Bool) -> some View {
        modifier(GlassCapsule(tint: tint, pressed: pressed))
    }

    /// Clear Liquid Glass for controls that float over content (top buttons, the bottom bar, video controls);
    /// frosted material before iOS 26. Content itself stays plain.
    func floatingGlass<S: Shape>(in shape: S, smoky: Bool = false) -> some View {
        modifier(FloatingGlass(shape: shape, smoky: smoky))
    }

    /// A word in the toolbar: iOS 26 already draws a glass capsule around it, so only older iOS gets one here.
    @ViewBuilder func toolbarPill() -> some View {
        if #available(iOS 26, *) {
            self
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }

    /// Liquid Glass for floating bars (undo, finish time) on iOS 26 and later; a solid rounded shape before that.
    @ViewBuilder func glassBar(tint: Color, cornerRadius: CGFloat = 14) -> some View {
        if #available(iOS 26, *) {
            self.glassEffect(.regular.tint(tint), in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self.background(tint, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    /// A small springy press and a soft tap, so buttons feel like they respond. Reduce Motion keeps the tap only.
    func pressFeel(_ pressed: Bool) -> some View { modifier(PressFeel(pressed: pressed)) }

    /// A light tap whenever a checkmark or choice changes.
    func tickFeedback<T: Equatable>(_ value: T) -> some View { sensoryFeedback(.selection, trigger: value) }
}

private struct PressFeel: ViewModifier {
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.6), value: pressed)
            // No buzz on every press: haptics are kept for things that change (ticks, timers, finishing).
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(Theme.accent)
            .background(Theme.card, in: Capsule())
            .overlay(Capsule().stroke(Theme.accent.opacity(0.25), lineWidth: 1.5))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .pressFeel(configuration.isPressed)
    }
}

/// A small rounded label, like "New" or "Kept by Ruth".
struct Tag: View {
    let text: String
    var color: Color = Theme.accentFill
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
        // Faces are small: make a small copy once rather than holding the full photo.
        let image = Self.small(url)
        images[url] = image
        return image
    }

    private static func small(_ url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 240]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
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
                Avatar(name: name, size: size).overlay(Circle().stroke(Theme.card, lineWidth: 2))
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
    /// With no photo or video, the cook's face stands in for the dish.
    var cookName: String? = nil
    var cookID: String? = nil
    @State private var still: UIImage?
    @State private var picture: UIImage?

    var body: some View {
        // The picture fills whatever frame it's given and is cropped to it; it never widens the layout.
        Color.clear
            .overlay {
                ZStack {
                    if photo != nil, let picture {
                        Image(uiImage: picture).resizable().scaledToFill()
                    } else if let still {
                        Image(uiImage: still).resizable().scaledToFill()
                    } else if let cookName, !cookName.isEmpty {
                        Theme.field
                        VStack(spacing: 6) {
                            Avatar(name: cookName, userID: cookID, size: 64)
                            Text("\(cookName)'s recipe").font(.caption.bold()).foregroundStyle(Theme.muted)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .padding(8)
                    } else {
                        Theme.field
                        AppMark(background: false).padding(28).opacity(0.5)
                    }
                }
            }
            .clipped()
        .task(id: video) {
            if photo == nil, let video { still = await Thumbnails.shared.image(for: video) }
        }
        .task(id: photo) {
            // Already made: show it at once, with no placeholder frame in between.
            if let photo, let hit = PictureCache.shared.cached(photo) { picture = hit; return }
            picture = nil
            if let photo { picture = await PictureCache.shared.image(at: photo) }
        }
        .accessibilityHidden(true)
    }
}

/// Recipe pictures, shrunk to screen size and decoded off the main thread, kept in memory while the app runs.
/// Scrolling stays smooth because full-size photos are never decoded while drawing.
final class PictureCache: @unchecked Sendable {
    static let shared = PictureCache()
    private let cache = NSCache<NSURL, UIImage>()

    init() { cache.countLimit = 120 }

    func clear() { cache.removeAllObjects() }

    /// Already made, without waiting: lets a view show a cached picture on its first frame instead of flashing.
    func cached(_ url: URL, maxPixels: CGFloat = 1000) -> UIImage? {
        cache.object(forKey: Self.key(url, maxPixels))
    }

    private static func key(_ url: URL, _ maxPixels: CGFloat) -> NSURL {
        maxPixels == 1000 ? url as NSURL : NSURL(string: url.absoluteString + "#\(Int(maxPixels))") ?? url as NSURL
    }

    func image(at url: URL, maxPixels: CGFloat = 1000) async -> UIImage? {
        let key = Self.key(url, maxPixels)
        if let hit = cache.object(forKey: key) { return hit }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            ]
            guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            return UIImage(cgImage: cg)
        }.value
        if let image { cache.setObject(image, forKey: key) }
        return image
    }
}

/// A photo file shown at a sensible size: made smaller once, off the main thread, and kept in memory. Use this
/// instead of reading the file in a view's body, which would happen again on every redraw.
struct CachedPicture: View {
    let url: URL
    var maxPixels: CGFloat = 1600
    var fill = false
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image = image ?? PictureCache.shared.cached(url, maxPixels: maxPixels) {
                if fill { Image(uiImage: image).resizable().scaledToFill() } else { Image(uiImage: image).resizable().scaledToFit() }
            } else {
                Theme.field
            }
        }
        .task(id: url) { image = await PictureCache.shared.image(at: url, maxPixels: maxPixels) }
    }
}

/// Clips this person has already watched, kept on this phone only.
enum WatchLog {
    private static let key = "watchedClips"
    /// Read from storage once, then kept in memory: this is asked for every clip on every card redraw.
    nonisolated(unsafe) private static var watched: Set<String> = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])

    static func isWatched(_ id: String) -> Bool { watched.contains(id) }

    static func markWatched(_ id: String) {
        guard watched.insert(id).inserted else { return }
        UserDefaults.standard.set(Array(watched), forKey: key)
    }

    /// New to me: posted by someone else and not watched yet.
    static func unwatched(_ clips: [Clip], myID: String) -> [Clip] {
        clips.filter { $0.authorID != myID && !watched.contains($0.id) }
    }
}

/// Tinted glass for the main floating button. With Reduce Transparency or Increase Contrast it's a solid fill.
private struct GlassCapsule: ViewModifier {
    let tint: Color
    let pressed: Bool
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if #available(iOS 26, *), !solid, contrast != .increased {
            content.glassEffect(.regular.tint(tint).interactive(), in: Capsule())
        } else {
            content.background(tint.opacity(pressed ? 0.85 : 1), in: Capsule())
                .shadow(color: tint.opacity(0.25), radius: 10, y: 4)
        }
    }
}

/// Clear glass for floating controls. With Reduce Transparency or Increase Contrast it's a solid card with an outline.
private struct FloatingGlass<S: Shape>: ViewModifier {
    let shape: S
    let smoky: Bool
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if solid || contrast == .increased {
            content
                .background(smoky ? AnyShapeStyle(Color.black.opacity(0.85)) : AnyShapeStyle(Theme.card), in: shape)
                .overlay(shape.stroke(smoky ? Color.white.opacity(0.6) : Theme.line, lineWidth: 1))
        } else if #available(iOS 26, *) {
            content.glassEffect(smoky ? .clear.interactive() : .regular.interactive(), in: shape)
        } else {
            content.background(smoky ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.regularMaterial), in: shape)
        }
    }
}
