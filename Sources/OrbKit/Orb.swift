import SwiftUI

/// What the assistant is doing right now. The orb glides between these on its own.
public enum OrbState: String, CaseIterable, Sendable {
    /// Waiting. Breathes slowly.
    case idle
    /// Hearing the user. Ripples with `audioLevel`.
    case listening
    /// Working on an answer. Currents speed up and swirl.
    case thinking
    /// Answering out loud. Pulses with `audioLevel`.
    case speaking
    /// Finished. A short bloom, then back to calm.
    case done
    /// Something went wrong. Shakes once and warms to the alert color.
    case error
}

/// A glowing, liquid orb that shows what your AI is doing.
///
/// ```swift
/// Orb(state: .thinking)
///     .frame(width: 120, height: 120)
///
/// Orb(state: .speaking, palette: .sunset, audioLevel: level)
/// ```
///
/// It renders with a Metal shader, stays square, and works from 24 pt avatars to full-screen hero views.
public struct Orb: View {
    public var state: OrbState
    public var palette: OrbPalette
    /// 0...1 loudness of the microphone or speech. Used while listening and speaking.
    public var audioLevel: Double

    @State private var motion = OrbMotion()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(state: OrbState = .idle, palette: OrbPalette = .aurora, audioLevel: Double = 0) {
        self.state = state
        self.palette = palette
        self.audioLevel = audioLevel
    }

    public var body: some View {
        TimelineView(.animation(paused: false)) { timeline in
            let frame = motion.step(
                now: timeline.date.timeIntervalSinceReferenceDate,
                state: state,
                audio: audioLevel,
                reduceMotion: reduceMotion
            )
            let palette = palette
            Rectangle()
                .fill(.white)
                .visualEffect { content, proxy in
                    content.colorEffect(
                        OrbShaders.library.aiOrb(
                            .float2(proxy.size),
                            .float(frame.time),
                            .float(frame.flow),
                            .float(frame.energy),
                            .float(frame.wobble),
                            .float(frame.swirl),
                            .float(frame.flash),
                            .float(frame.alert),
                            .float(0.72),
                            .color(palette.primary),
                            .color(palette.secondary),
                            .color(palette.accent),
                            .color(palette.alert)
                        )
                    )
                }
                .scaleEffect(frame.scale)
                .offset(x: frame.shake)
        }
        .aspectRatio(1, contentMode: .fit)
        .onChange(of: state) { _, new in motion.enter(new) }
        .accessibilityElement()
        .accessibilityLabel(Text(state.accessibilityLabel))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Precompiled per platform so apps don't need Xcode's Metal Toolchain (see scripts/build-shaders.sh).
enum OrbShaders {
    static let library: ShaderLibrary = {
        #if os(macOS)
        let sdk = "macosx"
        #elseif os(visionOS) && targetEnvironment(simulator)
        let sdk = "xrsimulator"
        #elseif os(visionOS)
        let sdk = "xros"
        #elseif targetEnvironment(simulator)
        let sdk = "iphonesimulator"
        #else
        let sdk = "iphoneos"
        #endif
        if let url = Bundle.module.url(forResource: "OrbKit-\(sdk)", withExtension: "metallib", subdirectory: "Resources") {
            return ShaderLibrary(url: url)
        }
        return .bundle(.module)
    }()
}

/// Three colors for the currents, plus the color the orb warms to on errors.
public struct OrbPalette: Equatable, Sendable {
    public var primary: Color
    public var secondary: Color
    public var accent: Color
    public var alert: Color

    public init(_ primary: Color, _ secondary: Color, _ accent: Color, alert: Color = Color(orbHex: 0xFF453A)) {
        self.primary = primary
        self.secondary = secondary
        self.accent = accent
        self.alert = alert
    }

    /// Violet, cyan and pink.
    public static let aurora = OrbPalette(Color(orbHex: 0x5B4BFF), Color(orbHex: 0x22D3EE), Color(orbHex: 0xF472B6))
    /// Deep blue, teal and mint.
    public static let ocean = OrbPalette(Color(orbHex: 0x1D4ED8), Color(orbHex: 0x06B6D4), Color(orbHex: 0x99F6E4))
    /// Orange, magenta and soft gold.
    public static let sunset = OrbPalette(Color(orbHex: 0xF0531C), Color(orbHex: 0xE0368F), Color(orbHex: 0xFDE68A))
    /// Emerald, lime and lemon.
    public static let meadow = OrbPalette(Color(orbHex: 0x047857), Color(orbHex: 0x84CC16), Color(orbHex: 0xFDE047))
    /// Graphite and silver, for calm monochrome interfaces.
    public static let mono = OrbPalette(Color(orbHex: 0x27272A), Color(orbHex: 0x9CA3AF), Color(orbHex: 0xFFFFFF))

    public static let all: [(name: String, palette: OrbPalette)] = [
        ("Aurora", .aurora), ("Ocean", .ocean), ("Sunset", .sunset), ("Meadow", .meadow), ("Mono", .mono),
    ]
}

public extension Color {
    init(orbHex hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension OrbState {
    var accessibilityLabel: String {
        switch self {
        case .idle: "Assistant is ready"
        case .listening: "Assistant is listening"
        case .thinking: "Assistant is thinking"
        case .speaking: "Assistant is speaking"
        case .done: "Assistant is done"
        case .error: "Assistant ran into a problem"
        }
    }
}
