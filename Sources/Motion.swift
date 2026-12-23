import AppKit

enum Stage: Int, CaseIterable {
    case mist = 10, gold = 20, ember = 30, flare = 60

    static let breath = 4.8
    var index: Int { Self.allCases.firstIndex(of: self)! }
    var duration: Double { [4, 8, 12, 20][index] }
    var width: CGFloat { [44, 58, 74, 94][index] }
    var height: CGFloat { [27, 45, 59, 77][index] }
    var title: String { ["Shy", "Curious", "Impatient", "Grumpy"][index] }
    var accent: NSColor {
        let rgb = [0x88E4D7, 0xFFD476, 0xFF985F, 0xFF5364][index]
        return NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }

    var retreatDuration: Double { index < 2 ? 0.52 : 0.88 }
    var reactionDuration: Double { SaveExpression.ready + 1.5 + retreatDuration }

    func reactionTime(from start: Double, after seconds: Double) -> Double {
        let retreat = duration - retreatDuration
        let home = seconds - (reactionDuration - retreatDuration)
        if home >= 0 { return retreat + home }
        // Finish emerging if the shortcut arrived early. A late save gently
        // reverses any retreat already in progress.
        if start > retreat {
            return retreat + (start - retreat) * pow(max(0, 1 - seconds / 0.48), 2)
        }
        return min(start + seconds, retreat)
    }

    struct Frame: Equatable {
        var spread = 1.0
        var descent = 1.0
        var strain = 0.0
        var pinch = 1.0
        var release = 1.0
        var pulse = 0.0
        var reach = 0.0
        var pull = 0.0
        var messageProgress = 0.0
    }

    func frame(at elapsed: Double, reduced: Bool) -> Frame {
        let t = reduced ? 2.9 : elapsed
        func ease(_ start: Double, _ end: Double) -> Double {
            let u = max(0, min(1, (t - start) / (end - start)))
            return u * u * (3 - 2 * u)
        }

        let phase = elapsed * 2 * .pi / Self.breath
        let pulse = reduced ? 0 : pow((1 - cos(phase)) / 2, 3)

        // Pool against the icon first. Width leads height until the weight
        // pulls the chin down, then the cheeks catch up.
        let pool = ease(0, 0.33)
        let squash = -0.24 * (pool - ease(0.35, 0.58))
        if self == .mist || self == .gold {
            let delay = self == .mist ? 0.09 : 0
            let fall = ease(0.33 + delay, 0.65 + delay)
            let spread = (0.42 * pool + 0.58 * fall) * (1 - ease(duration - 0.52, duration))
            let stretch = 0.21 * (ease(0.38 + delay, 0.64 + delay) - ease(0.64 + delay, 0.93 + delay))
            let recoil = 0.05 * (ease(0.75 + delay, 0.94 + delay) - ease(0.94 + delay, 1.18 + delay))
            return Frame(spread: spread, descent: self == .mist ? 0 : 0.56 * spread,
                         strain: squash + stretch - recoil,
                         pinch: self == .mist ? 0 : 0.46 * spread, release: 0, pulse: pulse)
        }
        let message = self == .flare ? min(1, max(0, (t - 1.24) / 1.45)) : 0

        if reduced { return Frame(messageProgress: message) }

        // The crown docks first. Only then can the body accelerate up the neck.
        if t >= duration - 0.88 {
            let reach = ease(duration - 0.88, duration - 0.53)
            let pull = ease(duration - 0.47, duration)
            return Frame(spread: 1 - pull, pulse: pulse, reach: reach, pull: pull, messageProgress: reach == 1 ? 0 : message)
        }

        // Fill against the bar, hang on a narrowing thread, then break free.
        let fill = 0.46 * pool + 0.54 * ease(0.33, 0.61)
        let tension = ease(0.38, 0.76)
        let drop = ease(0.73, 0.95)
        let settle = ease(0.95, 1.22)
        return Frame(
            spread: 0.80 * fill + 0.06 * tension + 0.14 * ease(0.76, 0.94),
            descent: 0.33 * fill + 0.21 * tension + 0.62 * drop - 0.16 * settle,
            strain: squash + 0.18 * tension - 0.29 * ease(0.76, 0.91) + 0.14 * ease(0.91, 1.09) - 0.03 * ease(1.09, 1.30),
            pinch: 0.68 * tension + 0.32 * ease(0.72, 0.79),
            release: ease(0.79, 0.88),
            pulse: pulse, messageProgress: message
        )
    }
}

struct SaveExpression {
    static let ready = 0.68
    let soften: Double
    let eyes: Double
    let smile: Double

    init(after elapsed: Double?, reduced: Bool) {
        let t = elapsed.map { reduced ? Self.ready : $0 } ?? 0
        func ease(_ start: Double, _ end: Double) -> Double {
            let u = min(1, max(0, (t - start) / (end - start)))
            return u * u * (3 - 2 * u)
        }
        soften = ease(0, 0.26)
        eyes = ease(0.16, 0.54)
        smile = ease(0.22, Self.ready)
    }
}

// One glyph for the app, menu bar and banner. The arrow lands in a flexible tray.
func drawSave(in rect: CGRect, pulse: CGFloat, color: NSColor) {
    let path = NSBezierPath()
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.minX + x * rect.width / 20, y: rect.minY + y * rect.height / 20)
    }
    let drop = 3 * pulse
    path.move(to: point(10, 1 + drop))
    path.line(to: point(10, 11 + drop))
    path.move(to: point(5.5, 7 + drop))
    path.line(to: point(10, 11.5 + drop))
    path.line(to: point(14.5, 7 + drop))
    path.move(to: point(1.5, 12))
    path.line(to: point(1.5, 15))
    path.curve(to: point(5, 18), controlPoint1: point(1.5, 17), controlPoint2: point(3, 18))
    path.curve(to: point(15, 18), controlPoint1: point(8, 18 + pulse), controlPoint2: point(12, 18 + pulse))
    path.curve(to: point(18.5, 15), controlPoint1: point(17, 18), controlPoint2: point(18.5, 17))
    path.line(to: point(18.5, 12))
    path.lineWidth = rect.width * 0.115
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    color.setStroke()
    path.stroke()
}

// A shortcut acknowledgment: the landing arrow relaxes into a pleased face.
// Coordinates follow drawSave's top-to-bottom convention, including on the cap.
func drawSaveFeedback(in rect: CGRect, elapsed: Double, reduced: Bool, color: NSColor) {
    let t = max(0, min(1.25, elapsed))
    let transition = reduced ? 1 : max(0, min(1, (t - 0.24) / 0.30))
    let smile = CGFloat(transition * transition * (3 - 2 * transition))
    let landing = reduced ? 0 : CGFloat(sin(min(1, t / 0.30) * .pi))
    let bounce = reduced ? 0 : CGFloat(sin(max(0, min(1, (t - 0.44) / 0.56)) * .pi))
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.minX + x * rect.width / 20,
                y: rect.minY + (y - bounce * 1.2) * rect.height / 20)
    }

    let arrow = NSBezierPath()
    let drop = landing * 3
    arrow.move(to: point(10, 1 + drop))
    arrow.line(to: point(10, 11 + drop))
    arrow.move(to: point(5.5, 7 + drop))
    arrow.line(to: point(10, 11.5 + drop))
    arrow.line(to: point(14.5, 7 + drop))
    arrow.lineWidth = rect.width * 0.115
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color.withAlphaComponent(color.alphaComponent * (1 - smile)).setStroke()
    arrow.stroke()

    // The tray narrows and lifts into a smile while two happy eyes appear.
    let mouth = NSBezierPath()
    let left = 1.5 + smile * 3
    let right = 18.5 - smile * 3
    mouth.move(to: point(left, 12))
    mouth.curve(to: point(10, 18 - smile * 2),
                controlPoint1: point(left, 18 - smile), controlPoint2: point(6, 18 - smile * 2))
    mouth.curve(to: point(right, 12),
                controlPoint1: point(14, 18 - smile * 2), controlPoint2: point(right, 18 - smile))
    mouth.lineWidth = rect.width * 0.115
    mouth.lineCapStyle = .round
    color.setStroke()
    mouth.stroke()

    let eyes = NSBezierPath()
    for x: CGFloat in [6.5, 13.5] {
        eyes.move(to: point(x - 1.3, 7.5))
        eyes.curve(to: point(x + 1.3, 7.5),
                   controlPoint1: point(x - 0.8, 5.5), controlPoint2: point(x + 0.8, 5.5))
    }
    eyes.lineWidth = rect.width * 0.115
    eyes.lineCapStyle = .round
    color.withAlphaComponent(color.alphaComponent * smile).setStroke()
    eyes.stroke()
}

func statusFeedbackGlyph(elapsed: Double, reduced: Bool) -> NSImage {
    let image = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { rect in
        drawSaveFeedback(in: rect.insetBy(dx: 2, dy: 2), elapsed: elapsed, reduced: reduced, color: .black)
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Save shortcut received"
    return image
}

func statusGlyph(stage: Stage? = nil) -> NSImage {
    let image = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { rect in
        let inset: CGFloat = 2
        drawSave(in: rect.insetBy(dx: inset, dy: inset), pulse: 0, color: stage?.accent ?? .black)
        return true
    }
    image.isTemplate = stage == nil
    image.accessibilityDescription = "AdobeSave"
    return image
}

// Pick gestures once per appearance so rendering never introduces random jitter.
struct IdleMotion {
    let period = Double.random(in: 4.3...5.8)
    let offset = Double.random(in: 0...(2 * .pi))
    let tilt = Double.random(in: -0.8...0.8)
    private var blinks: [Double] = []
    private var glances: [(time: Double, direction: Double)] = []

    init(duration: Double) {
        var time = Double.random(in: 1.35...2.6)
        while time < duration - 0.95 {
            blinks.append(time)
            if Int.random(in: 0..<5) == 0 { blinks.append(time + 0.27) }
            time += Double.random(in: 2.4...5.1)
        }
        time = Double.random(in: 1.1...2.2)
        while time < duration - 1.45 {
            glances.append((time, Bool.random() ? 1 : -1))
            time += Double.random(in: 2.5...4.6)
        }
    }

    func blink(at t: Double) -> Double {
        guard let time = blinks.first(where: { abs($0 - t) < 0.10 }) else { return 0 }
        return 1 - abs(t - time) / 0.10
    }

    func glance(at t: Double) -> Double {
        guard let look = glances.first(where: { t >= $0.time && t < $0.time + 0.85 }) else { return 0 }
        let u = (t - look.time) / 0.85
        return look.direction * min(1, u * 5, (1 - u) * 3)
    }
}

struct SaveLine {
    static let lines = [
        "Oh, come on. Save already!",
        "An hour?! Hit ⌘S, please.",
        "I’m out of patience. Save!",
        "Save now. Yes, right now.",
        "One tiny ⌘S. Please!",
        "Don’t make me ask again. ⌘S!",
        "Seriously. Save your work!",
        "I’m turning red. Hit ⌘S!"
    ]
    let text: String
    private let beats: [Double]

    init(_ text: String) {
        self.text = text
        // Sample the rhythm once. Pause between words and linger on punctuation.
        var time = 0.0
        beats = text.map { character in
            time += character.isPunctuation ? 4.5 : character.isWhitespace ? 2 : Double.random(in: 0.55...1.35)
            return time
        }
    }

    func visible(at progress: Double) -> String {
        let clock = progress * (beats.last ?? 0)
        let count = beats.prefix { $0 <= clock }.count
        return String(text.prefix(count))
    }
}

// A gesture plays during the smile hold. Choose its timing once per save.
struct SaveGesture {
    enum Kind: CaseIterable { case wink, bounce, tilt }

    let kind: Kind
    let side: Double = Bool.random() ? 1 : -1
    let delay = Double.random(in: 0.70...0.92)
    let duration = Double.random(in: 0.82...1.10)

    struct Pose: Equatable {
        var wink = 0.0
        var tilt = 0.0
        var lift = 0.0
        var strain = 0.0
    }

    func pose(at elapsed: Double?, reduced: Bool) -> Pose {
        guard let elapsed, !reduced else { return Pose() }
        let u = (elapsed - delay) / duration
        guard u > 0, u < 1 else { return Pose() }
        let arc = pow(sin(.pi * u), 2)
        switch kind {
        case .wink:
            // Keep one eye curled while the other opens to meet the pointer.
            return Pose(wink: min(1, arc * 1.65), tilt: side * 8 * arc)
        case .bounce:
            let flight = max(0, min(1, (u - 0.18) / 0.61))
            let jump = pow(sin(.pi * flight), 2)
            let squash = arc * cos(4 * .pi * (u - 0.5))
            return Pose(lift: 11 * jump, strain: 0.13 * squash)
        case .tilt:
            return Pose(tilt: side * 16 * arc, lift: 2 * arc)
        }
    }
}
