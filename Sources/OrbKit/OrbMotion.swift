import Foundation

/// Everything the shader needs for one frame.
struct OrbFrame {
    var time: Float
    var flow: Float
    var energy: Float
    var wobble: Float
    var swirl: Float
    var flash: Float
    var alert: Float
    var scale: CGFloat
    var shake: CGFloat
}

/// Moves the orb's parameters toward each state's targets every frame, so any state change
/// (even mid-transition) blends smoothly instead of snapping.
final class OrbMotion {
    private struct Targets {
        var speed: Double
        var energy: Double
        var wobble: Double
        var swirlSpeed: Double
        var scale: Double
    }

    private var last: Double?
    private var start: Double?
    private var time = 0.0
    private var flow = 0.0
    private var speed = 0.2
    private var energy = 0.25
    private var wobble = 0.35
    private var swirl = 0.0
    private var swirlSpeed = 0.05
    private var scale = 1.0
    private var scaleVelocity = 0.0
    private var flash = 0.0
    private var alert = 0.0
    private var shakeTime: Double?
    private var audio = 0.0

    func enter(_ state: OrbState) {
        switch state {
        case .done:
            flash = 1
            scaleVelocity += 1.4
        case .error:
            shakeTime = 0
        case .thinking:
            scaleVelocity -= 0.6
        default:
            break
        }
    }

    func step(now: Double, state: OrbState, audio input: Double, reduceMotion: Bool) -> OrbFrame {
        let dt = min(max(now - (last ?? now), 0), 1.0 / 20)
        last = now
        if start == nil { start = now }
        time += dt

        // Fast attack, slower release, like a VU meter
        let level = min(max(input, 0), 1)
        let rate = level > audio ? 30.0 : 8.0
        audio += (level - audio) * min(1, dt * rate)

        let t = targets(for: state, audio: audio, time: time)
        let k = min(1, dt * 3.5)
        speed += (t.speed - speed) * k
        energy += (t.energy - energy) * min(1, dt * 5)
        wobble += (t.wobble - wobble) * min(1, dt * 7)
        swirlSpeed += (t.swirlSpeed - swirlSpeed) * k

        let motionScale = reduceMotion ? 0.25 : 1.0
        flow += dt * speed * motionScale
        swirl += dt * swirlSpeed * motionScale

        // A soft spring for size, so blooms and pulses overshoot a little
        let stiffness = 180.0, damping = 14.0
        scaleVelocity += ((t.scale - scale) * stiffness - scaleVelocity * damping) * dt
        scale += scaleVelocity * dt

        flash = max(0, flash - dt * 1.6)
        alert += ((state == .error ? 1 : 0) - alert) * min(1, dt * 4)

        var shake = 0.0
        if let s = shakeTime {
            let elapsed = s + dt
            shakeTime = elapsed < 0.7 ? elapsed : nil
            shake = sin(elapsed * 48) * exp(-elapsed * 6) * 7 * motionScale
        }

        return OrbFrame(
            time: Float(time * motionScale),
            flow: Float(flow),
            energy: Float(energy),
            wobble: Float(wobble * motionScale),
            swirl: Float(swirl),
            flash: Float(flash),
            alert: Float(alert),
            scale: CGFloat(scale),
            shake: CGFloat(shake)
        )
    }

    private func targets(for state: OrbState, audio a: Double, time t: Double) -> Targets {
        switch state {
        case .idle:
            Targets(speed: 0.18, energy: 0.25, wobble: 0.35, swirlSpeed: 0.05, scale: 1 + 0.018 * sin(t * 1.3))
        case .listening:
            Targets(speed: 0.45, energy: 0.42 + 0.5 * a, wobble: 0.45 + 1.2 * a, swirlSpeed: 0.12, scale: 1 + 0.07 * a)
        case .thinking:
            Targets(speed: 1.7, energy: 0.8, wobble: 0.55, swirlSpeed: 1.2, scale: 0.95 + 0.012 * sin(t * 5.5))
        case .speaking:
            Targets(speed: 0.7, energy: 0.5 + 0.5 * a, wobble: 0.4 + 1.4 * a, swirlSpeed: 0.25, scale: 1 + 0.09 * a)
        case .done:
            Targets(speed: 0.3, energy: 0.45, wobble: 0.3, swirlSpeed: 0.08, scale: 1)
        case .error:
            Targets(speed: 0.25, energy: 0.4, wobble: 0.25, swirlSpeed: 0.03, scale: 0.97)
        }
    }
}
