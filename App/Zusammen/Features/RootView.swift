import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: CloudStore

    var body: some View {
        Group {
            switch store.phase {
            case .loading:
                VStack(spacing: 16) {
                    ProgressView()
                    Text("Opening your family…").foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.cream)
            case .noAccount(let message):
                MessageScreen(title: "Sign in to iCloud", message: message)
            case .failed(let message):
                MessageScreen(title: "Something went wrong", message: message)
            case .needsFamily:
                StartFamilyView()
            case .ready:
                FamilyHomeView()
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
            Text(title).font(.display(32)).foregroundStyle(Theme.pine)
            Text(message).font(.body).foregroundStyle(Theme.ink)
            Spacer()
            Button("Try again") {
                store.phase = .loading
                Task { await store.load() }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.cream)
    }
}

struct StartFamilyView: View {
    @EnvironmentObject private var store: CloudStore
    @State private var yourName = ""
    @State private var familyName = ""
    @State private var working = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                AppMark().frame(width: 72, height: 72).padding(.top, 40)
                Text("Zusammen").font(.display(44)).foregroundStyle(Theme.pine)
                Text("Your family's recipes, taught by the people who make them.")
                    .font(.title3).foregroundStyle(Theme.ink)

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
                    Text(error).font(.callout).foregroundStyle(Theme.hearth)
                }

                Button {
                    Task { await start() }
                } label: {
                    if working { ProgressView().tint(.white) } else { Text("Start our family") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(working || yourName.trimmed.isEmpty || familyName.trimmed.isEmpty)

                Text("Joining someone else's family? Open the invite link they sent you in Messages or Mail.")
                    .font(.callout).foregroundStyle(Theme.muted)
            }
            .padding(24)
        }
        .background(Theme.cream)
    }

    private func start() async {
        working = true
        defer { working = false }
        store.displayName = yourName.trimmed
        do {
            try await store.startFamily(named: familyName.trimmed)
            Notifications.ask()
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
                if background { RoundedRectangle(cornerRadius: 230 * s).fill(Theme.pineDeep) }
                let mark = background ? Color.white : Theme.pine
                let gold = Color(UIColor(hex: 0xD9A441))
                bowl(radius: 300, scale: s, color: mark)
                bowl(radius: 205, scale: s, color: background ? mark : mark.opacity(0.7))
                bowl(radius: 110, scale: s, color: gold)
            }
        }
        .accessibilityHidden(true)
    }

    private func bowl(radius: CGFloat, scale s: CGFloat, color: Color) -> some View {
        Path { p in
            p.addArc(center: CGPoint(x: 512 * s, y: 500 * s), radius: radius * s,
                     startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        }
        .stroke(color, style: StrokeStyle(lineWidth: 66 * s, lineCap: .round))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
