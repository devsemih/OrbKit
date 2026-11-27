<h1 align="center">OrbKit</h1>

<p align="center">
  <b>A glowing, liquid orb that shows what your AI is doing.</b><br>
  One SwiftUI view. Six states. Smooth by default.
</p>

<p align="center">
  <img alt="iOS 17+" src="https://img.shields.io/badge/iOS-17%2B-111111">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111111">
  <img alt="visionOS 1+" src="https://img.shields.io/badge/visionOS-1%2B-111111">
  <img alt="Swift Package Manager" src="https://img.shields.io/badge/SPM-compatible-111111">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-111111">
</p>

<p align="center">
  <img src="docs/demo.gif" width="640" alt="The orb moving through idle, listening, thinking, speaking, done and error, shown large and as small chat avatars">
</p>

## Why

Every app is adding an assistant, and most of them still say "thinking" with a spinner or three dots. OrbKit gives your AI a presence: an orb that breathes while it waits, ripples while it listens, swirls while it thinks and pulses while it speaks. Change one value and it glides to the next state.

## Install

Requires iOS 17, macOS 14 or visionOS 1, and Xcode 15 or later.

In Xcode, choose **File › Add Package Dependencies…** and enter:

```
https://github.com/devsemih/OrbKit
```

Or add it to `Package.swift`:

```swift
.package(url: "https://github.com/devsemih/OrbKit", from: "1.0.0")
```

## Usage

```swift
import OrbKit

struct AssistantView: View {
    @State private var state: OrbState = .idle

    var body: some View {
        Orb(state: state)
            .frame(width: 160, height: 160)
    }
}
```

That's it. Set `state` from your app's logic and the orb takes care of the motion.

### States

| State | What it looks like |
| --- | --- |
| `.idle` | Breathes slowly. Ready when you are. |
| `.listening` | Ripples with the microphone level. |
| `.thinking` | Currents speed up and swirl. |
| `.speaking` | Pulses with the voice. |
| `.done` | A short bloom, then back to calm. |
| `.error` | Shakes once and warms to red. |

Switch states as often as you like, even mid-transition. Every parameter eases toward its new target, so nothing ever snaps.

### Palettes

```swift
Orb(state: .thinking, palette: .sunset)
```

Built in: `.aurora` (default), `.ocean`, `.sunset`, `.meadow` and `.mono`. Or bring your brand colors:

```swift
let brand = OrbPalette(.indigo, .cyan, .pink, alert: .red)
Orb(state: .speaking, palette: brand)
```

### Reacting to voice

Pass a loudness between 0 and 1. The orb uses it while listening and speaking, and smooths it for you.

```swift
Orb(state: .listening, audioLevel: micLevel)
```

A simple microphone level with `AVAudioEngine`:

```swift
let engine = AVAudioEngine()
let input = engine.inputNode
input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
    guard let samples = buffer.floatChannelData?[0] else { return }
    let count = Int(buffer.frameLength)
    var sum: Float = 0
    for i in 0..<count { sum += samples[i] * samples[i] }
    let rms = sqrt(sum / Float(max(count, 1)))
    Task { @MainActor in micLevel = min(1, Double(rms) * 8) }
}
try engine.start()
```

### Any size

The orb is always square and fills the frame you give it. It works as a 24 pt avatar next to a chat message and as a full-screen hero.

## Details

- **Rendered on the GPU.** The orb is a single Metal shader applied with SwiftUI's `colorEffect`. No images, no video, no SpriteKit.
- **No Metal Toolchain needed.** Recent Xcode versions download the Metal compiler separately. OrbKit ships its shader precompiled for iOS, the iOS Simulator, macOS, visionOS and the visionOS Simulator (about 12 KB each), so it builds out of the box.
- **Accessible.** It honors Reduce Motion and tells VoiceOver what the assistant is doing ("Assistant is thinking").
- **Tiny.** Two Swift files and no dependencies.

## Demo app

`Demo/` contains a small macOS app to try every state and palette. You need [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
cd Demo
xcodegen generate
open OrbDemo.xcodeproj
```

Press ▶ to play a tour through every state.

## Changing the shader

The shader source lives in `Shaders/Orb.metal`. After editing it, rebuild the precompiled libraries (this step needs Xcode's Metal Toolchain):

```bash
xcodebuild -downloadComponent MetalToolchain   # once
scripts/build-shaders.sh
```

## License

MIT © 2026 Odin Studio
