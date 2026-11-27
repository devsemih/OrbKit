import OrbKit
import SwiftUI

@main
struct OrbDemoApp: App {
    var body: some Scene {
        WindowGroup("OrbKit") {
            DemoView()
                .frame(minWidth: 760, minHeight: 620)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}

struct DemoView: View {
    @State private var state: OrbState = .idle
    @State private var paletteIndex = 0
    @State private var voice = 0.0
    @State private var dark = true
    @State private var touring = false
    @State private var tourTask: Task<Void, Never>?

    private var palette: OrbPalette { OrbPalette.all[paletteIndex].palette }
    private var ink: Color { dark ? .white : .black }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            Orb(state: state, palette: palette, audioLevel: voice)
                .frame(width: 280, height: 280)

            Text(caption)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ink.opacity(0.55))
                .contentTransition(.opacity)
                .animation(.smooth, value: state)
                .padding(.top, 8)

            Spacer(minLength: 24)

            ChatStrip(state: state, palette: palette, voice: voice, ink: ink)
                .padding(.bottom, 22)

            controls
                .padding(.horizontal, 24)
                .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(dark ? Color(orbHex: 0x09090B) : Color(orbHex: 0xF5F5F7))
        .animation(.smooth(duration: 0.3), value: dark)
        .task { await simulateVoice() }
        .onAppear {
            if UserDefaults.standard.bool(forKey: "tour") { startTour() }
            if let mode = UserDefaults.standard.string(forKey: "appearance") { dark = mode != "light" }
            if let raw = UserDefaults.standard.string(forKey: "state"), let s = OrbState(rawValue: raw) { state = s }
            paletteIndex = UserDefaults.standard.integer(forKey: "palette")
        }
    }

    private var caption: String {
        switch state {
        case .idle: "Ready when you are"
        case .listening: "Listening…"
        case .thinking: "Thinking…"
        case .speaking: "Speaking"
        case .done: "Done"
        case .error: "Something went wrong"
        }
    }

    private var controls: some View {
        HStack(spacing: 14) {
            HStack(spacing: 4) {
                ForEach(OrbState.allCases, id: \.self) { s in
                    Button(s.rawValue.capitalized) {
                        stopTour()
                        state = s
                    }
                    .buttonStyle(Pill(selected: state == s, ink: ink))
                }
            }
            .padding(4)
            .background(Capsule().fill(ink.opacity(0.06)))

            Spacer()

            HStack(spacing: 8) {
                ForEach(OrbPalette.all.indices, id: \.self) { i in
                    let p = OrbPalette.all[i].palette
                    Button { paletteIndex = i } label: {
                        Circle()
                            .fill(AngularGradient(colors: [p.primary, p.secondary, p.accent, p.primary], center: .center))
                            .frame(width: 20, height: 20)
                            .padding(3)
                            .overlay(Circle().strokeBorder(ink.opacity(paletteIndex == i ? 0.8 : 0), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .pointerStyle(.link)
                    .help(OrbPalette.all[i].name)
                }
            }

            Button { dark.toggle() } label: {
                Image(systemName: dark ? "sun.max.fill" : "moon.fill")
                    .foregroundStyle(ink.opacity(0.7))
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(ink.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .pointerStyle(.link)

            Button { touring ? stopTour() : startTour() } label: {
                Image(systemName: touring ? "stop.fill" : "play.fill")
                    .foregroundStyle(ink.opacity(0.7))
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(ink.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .pointerStyle(.link)
            .help("Play a tour through every state")
        }
    }

    /// A speech-like loudness curve: syllables riding on slower phrases.
    private func simulateVoice() async {
        let start = Date()
        while !Task.isCancelled {
            let t = Date().timeIntervalSince(start)
            if state == .listening || state == .speaking {
                let syllables = pow(abs(sin(t * (state == .speaking ? 9.0 : 6.5))), 1.6)
                let phrase = 0.55 + 0.45 * sin(t * 1.1)
                let gap = sin(t * 0.7) > -0.6 ? 1.0 : 0.15
                voice = min(1, syllables * phrase * gap * 0.9 + Double.random(in: 0...0.08))
            } else {
                voice = 0
            }
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    private func startTour() {
        touring = true
        tourTask?.cancel()
        tourTask = Task {
            let steps: [(OrbState, Double)] = [(.idle, 1.8), (.listening, 2.8), (.thinking, 3.0), (.speaking, 3.0), (.done, 1.6), (.idle, 1.2), (.thinking, 1.6), (.error, 1.8)]
            repeat {
                for (s, seconds) in steps {
                    state = s
                    try? await Task.sleep(for: .seconds(seconds))
                    if Task.isCancelled { return }
                }
            } while !Task.isCancelled
        }
    }

    private func stopTour() {
        touring = false
        tourTask?.cancel()
    }
}

/// The orb at real-world sizes: an assistant avatar in a chat.
private struct ChatStrip: View {
    let state: OrbState
    let palette: OrbPalette
    let voice: Double
    let ink: Color

    var body: some View {
        HStack(spacing: 28) {
            ForEach([24.0, 36.0, 56.0], id: \.self) { size in
                HStack(spacing: 10) {
                    Orb(state: state, palette: palette, audioLevel: voice)
                        .frame(width: size, height: size)
                    if size == 36 {
                        Text(state == .thinking ? "Thinking…" : "Assistant")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(ink.opacity(0.6))
                            .frame(width: 80, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Capsule().fill(ink.opacity(0.05)))
    }
}

private struct Pill: ButtonStyle {
    let selected: Bool
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(ink.opacity(selected ? 1 : 0.55))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(Capsule().fill(ink.opacity(selected ? 0.12 : 0)))
            .contentShape(Capsule())
            .animation(.smooth(duration: 0.2), value: selected)
            .pointerStyle(.link)
    }
}
