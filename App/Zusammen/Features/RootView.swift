import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: CloudStore

    var body: some View {
        Group {
            switch store.phase {
            case .loading:
                VStack(spacing: 16) {
                    ProgressView()
                    Text("Opening Zusammen…").foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.ground)
            case .noAccount(let message):
                MessageScreen(title: String(localized: "Sign in to iCloud"), message: message)
            case .failed(let message):
                MessageScreen(title: String(localized: "Something went wrong"), message: message)
            case .needsFamily:
                StartFamilyView()
            case .ready:
                FamilyHomeView()
            }
        }
        // While an invite is being accepted, say which family, over whatever is showing.
        .overlay {
            if let joining = store.joining {
                VStack(spacing: 16) {
                    ProgressView()
                    Text("Joining \(joining)…").font(.headline).foregroundStyle(Theme.ink)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.ground)
                .transition(.opacity)
            }
        }
        .task { await store.load() }
    }
}

struct MessageScreen: View {
    @EnvironmentObject private var store: CloudStore
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Text(title).font(.display(32)).foregroundStyle(Theme.accent)
            Text(message).font(.body).foregroundStyle(Theme.ink)
            Spacer()
            Button("Try again") {
                store.phase = .loading
                Task { await store.load() }
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground)
    }
}

struct StartFamilyView: View {
    @EnvironmentObject private var store: CloudStore
    enum Door { case welcome, start, invite }
    @State private var door = Door.welcome
    @State private var yourName = ""
    @State private var familyName = ""
    @State private var working = false
    @State private var error: String?
    /// A web link is on the clipboard (checked without reading it, so no paste prompt until you tap).
    @State private var linkCopied = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch door {
            case .welcome: welcome
            case .invite: inviteHelp
            case .start: startForm
            }
        }
        .onAppear(perform: checkClipboard)
        .onChange(of: scenePhase) { _, now in if now == .active { checkClipboard() } }
    }

    /// What the app is for, shown, then two clear ways in so someone joining doesn't start a stray family.
    private var welcome: some View {
        ScrollView {
            VStack(spacing: 18) {
                AppMark().frame(width: 72, height: 72).padding(.top, 48)
                Text("Your family's recipes, with the cook beside you")
                    .font(.display(32, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                Text("Stuck on a step? Ask the cook with a quick video. Their answer stays on that step for everyone.")
                    .font(.body).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Step 3 · Oma's apple cake").font(.caption.bold()).textCase(.uppercase).foregroundStyle(Theme.muted)
                    Text("Fold the apples in gently.").font(.body).foregroundStyle(Theme.ink)
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(LinearGradient(colors: [Color(UIColor(hex: 0xC9A27A)), Color(UIColor(hex: 0x6B4A35))], startPoint: .top, endPoint: .bottom))
                            .frame(width: 60, height: 80)
                            .overlay(Image(systemName: "play.fill").foregroundStyle(.white))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Heidi asked").font(.subheadline.bold())
                            Text("\u{201C}How gently is gently?\u{201D}").font(.subheadline).foregroundStyle(Theme.muted)
                            Text("Oma answered · 0:22").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .padding(14)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Example: on step 3 of Oma's apple cake, Heidi asked how gently is gently, and Oma answered with a video.")
            }
            .padding(24)
        }
        .background(Theme.ground)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if linkCopied {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("A link is copied").font(.headline).foregroundStyle(Theme.accent)
                        Text("If it's your family's invite, paste it to join.").font(.subheadline).foregroundStyle(Theme.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Theme.wash, in: RoundedRectangle(cornerRadius: 16))
                    pasteInviteButton(primary: true)
                    Button("Start a family") { door = .start }.buttonStyle(SecondaryButtonStyle())
                } else {
                    Button("Start a family") { door = .start }.buttonStyle(PrimaryButtonStyle())
                    Button("I have an invite") { door = .invite }.buttonStyle(SecondaryButtonStyle())
                }
                if let problem = store.joinProblem {
                    Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                }
                Text("Private: everything stays in your family's iCloud.").font(.footnote).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
            .background(Theme.ground)
        }
    }

    /// Pastes an invite link copied from Messages or Mail and joins, so nobody has to find the message again.
    @ViewBuilder private func pasteInviteButton(primary: Bool) -> some View {
        let button = Button("Paste invite link") {
            store.joinProblem = nil
            let text = UIPasteboard.general.url?.absoluteString ?? UIPasteboard.general.string ?? ""
            guard let url = URL(string: text.trimmed), url.host?.hasSuffix("icloud.com") == true else {
                store.joinProblem = String(localized: "That doesn't look like a Zusammen invite. Ask for the link again.")
                return
            }
            Task { await store.accept(link: url) }
        }
        if primary { button.buttonStyle(PrimaryButtonStyle()) } else { button.buttonStyle(SecondaryButtonStyle()) }
    }

    private func checkClipboard() {
        UIPasteboard.general.detectPatterns(for: [.probableWebURL]) { result in
            let found = (try? result.get())?.contains(.probableWebURL) ?? false
            Task { @MainActor in linkCopied = found }
        }
    }

    private var inviteHelp: some View {
        VStack(alignment: .leading, spacing: 18) {
            Button("Back") { door = .welcome }.buttonStyle(TextButtonStyle())
            Text("Joining a family").font(.display(32, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
            Text("Open the invite link they sent you, in Messages or Mail, on this iPhone. Zusammen opens and you join their family.")
                .font(.body).foregroundStyle(Theme.ink)
            Text("No link yet? Ask whoever started the family to invite you from the family's screen: tap the family's name, then Manage, then Invite someone.")
                .font(.callout).foregroundStyle(Theme.muted)
            Spacer()
            if let problem = store.joinProblem {
                Text(problem).font(.footnote).foregroundStyle(Theme.danger)
            }
            pasteInviteButton(primary: true)
            Button("Start my own family instead") { door = .start }.buttonStyle(SecondaryButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.ground)
    }

    private var startForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Button("Back") { door = .welcome }.buttonStyle(TextButtonStyle())
                Text("Start a family").font(.display(32, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your name").font(.subheadline.bold())
                    TextField("Your first and last name", text: $yourName)
                        .textContentType(.name)
                        .onChange(of: yourName) { old, new in
                            if familyName.isEmpty || familyName == Rules.defaultFamilyName(for: old) {
                                familyName = Rules.defaultFamilyName(for: new)
                            }
                        }
                        .padding(14)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Family name").font(.subheadline.bold())
                    TextField("For example, The Hale Family", text: $familyName)
                        .padding(14)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
                    Text("Only people you invite can see anything in it.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }

                if let error {
                    Text(error).font(.callout).foregroundStyle(Theme.danger)
                }

                Button {
                    Task { await start() }
                } label: {
                    if working { ProgressView().tint(.white) } else { Text("Start our family") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(working || yourName.trimmed.isEmpty || familyName.trimmed.isEmpty)

            }
            .padding(24)
        }
        .background(Theme.ground)
    }

    private func start() async {
        working = true
        defer { working = false }
        store.displayName = yourName.trimmed
        do {
            try await store.startFamily(named: familyName.trimmed)
        } catch {
            self.error = CloudStore.friendly(error)
        }
    }
}

/// The nested bowls mark, drawn in SwiftUI so it scales with the screen.
struct AppMark: View {
    var background = true

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height) / 1024
            ZStack {
                if background { RoundedRectangle(cornerRadius: 230 * s).fill(Theme.accentDeep) }
                let mark = background ? Color.white : Theme.accent
                let gold = Color(UIColor(hex: 0xD9A441))
                bowl(radius: 318, scale: s, color: mark)
                bowl(radius: 205, scale: s, color: background ? mark.opacity(0.88) : mark.opacity(0.7))
                bowl(radius: 94, scale: s, color: gold)
                // One line of heat, as on the app icon.
                Path { p in
                    p.move(to: CGPoint(x: 512 * s, y: 372 * s))
                    p.addCurve(to: CGPoint(x: 512 * s, y: 196 * s),
                               control1: CGPoint(x: 548 * s, y: 320 * s), control2: CGPoint(x: 476 * s, y: 250 * s))
                }
                .stroke(LinearGradient(colors: [mark, mark.opacity(0)], startPoint: .bottom, endPoint: .top),
                        style: StrokeStyle(lineWidth: 52 * s, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }

    private func bowl(radius: CGFloat, scale s: CGFloat, color: Color) -> some View {
        Path { p in
            p.addArc(center: CGPoint(x: 512 * s, y: 470 * s), radius: radius * s,
                     startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        }
        .stroke(color, style: StrokeStyle(lineWidth: 82 * s, lineCap: .round))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
