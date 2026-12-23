import AppKit

// The top of the drawing overlaps the status button, including on notched displays.
final class MascotPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class Blob: NSView {
    override var isFlipped: Bool { true }
    let stage: Stage
    let idle: IdleMotion
    let line: SaveLine?
    let anchor: CGFloat
    let menuHeight: CGFloat
    var elapsed = 0.0
    var saveElapsed: Double?
    var gesture: SaveGesture?
    var reduced = false
    var pointer: CGPoint
    private var drift = 0.0

    func follow(_ local: CGPoint, at time: Double) {
        let dt = min(1.0 / 30, time - elapsed)
        elapsed = time
        pointer.x += (local.x - pointer.x) * (1 - exp(-9 * dt))
        pointer.y += (local.y - pointer.y) * (1 - exp(-9 * dt))
        // The chin follows the eyes with a slower, smooth return.
        let dx = pointer.x - anchor
        let range = hypot(dx, pointer.y - menuHeight - 40)
        let target = 7 * dx / max(30, range) * max(0, 1 - range / 150)
        drift += (target - drift) * (1 - exp(-4 * dt))
        needsDisplay = true
    }

    init(size: CGSize, anchor: CGFloat, stage: Stage, menuHeight: CGFloat, line: SaveLine?, idle: IdleMotion? = nil) {
        self.line = line
        self.idle = idle ?? IdleMotion(duration: stage.duration)
        self.anchor = anchor
        self.stage = stage
        self.menuHeight = menuHeight
        pointer = CGPoint(x: anchor, y: menuHeight + 120)
        super.init(frame: CGRect(origin: .zero, size: size))
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let expression = SaveExpression(after: saveElapsed, reduced: reduced)
        let time = saveElapsed.map { stage.reactionTime(from: elapsed, after: $0) } ?? elapsed
        let frame = stage.frame(at: time, reduced: reduced)
        let spread = frame.spread
        let t = reduced ? 0 : elapsed + (saveElapsed ?? 0)
        let pose = gesture?.pose(at: saveElapsed, reduced: reduced) ?? SaveGesture.Pose()
        let shy = stage == .mist
        let dx = pointer.x - anchor, dy = pointer.y - menuHeight - (shy ? 10 : stage.height * 0.65)
        let distance = hypot(dx, dy)
        let near = reduced ? 0 : max(0, 1 - distance / 105)
        let glance = idle.glance(at: t) * (1 - near)
        let gazeX = reduced ? 0 : (dx / max(30, distance) * (1 - abs(glance)) + glance) * (1 - frame.reach)
        let gazeY = reduced ? 0 : dy / max(30, distance) * (1 - frame.reach) - frame.reach
        let happy = stage.index < 2
        let phase = reduced ? 0 : t * 2 * .pi / idle.period + idle.offset
        let wiggle = reduced ? 0 : sin(phase) * 1.4 + idle.tilt * sin(t * 0.83) + glance
        let response: CGFloat = [-3, 5, -4, 12][stage.index]
        let lean = gazeX * (1 + near * response) + wiggle
        let margin = stage.width / 2 + 6
        let center = min(bounds.width - margin, max(margin, anchor + lean))
        let x = anchor + (center - anchor) * spread
        let stretch = (shy ? -5 : happy ? 4 : -2) * near + 2.4 * sin(phase * 0.83)
        // Narrow as the neck stretches, then flatten briefly on release.
        let ink = NSColor(srgbRed: 0.052, green: 0.055, blue: 0.075, alpha: 1)
        let strain = frame.strain + pose.strain
        let h = (stage.height + 8 + stretch) * spread * (1 + strain)
        let w = (stage.width / 2 - stretch * 0.42) * spread / (1 + strain)
        let gap = shy ? -5 : -10 + (29 + 2.5 * sin(phase)) * frame.descent
        let y = menuHeight + gap - (gap + 6) * frame.pull - pose.lift * (shy ? 0.35 : stage == .gold ? 0.5 : 1)
        let swing = (drift * 0.8 - wiggle * 1.6 - pose.tilt * 0.29) * spread
        let path = NSBezierPath()
        var rim: [CGPoint] = []
        for i in 0..<32 {
            let angle = Double(i) * .pi / 16
            let side = sin(angle)
            let depth = (1 - cos(angle)) / 2
            let wave = 3.1 * sin(3 * angle - phase)
            let ripple = reduced ? 0 : wave * spread * (shy ? 0.5 : 1)
            let reach = max(0, side * gazeX - cos(angle) * gazeY)
            let tug = near * pow(reach, 5) * response * spread
            let offset = (ripple + tug) * min(1, depth * 4)
            // Stretch just the crown, then feed the shoulders into the attachment
            // ahead of the chin. The lowest point hangs back until the last pull.
            let crown = frame.reach * exp(-depth * 15)
            let narrow = 1 - frame.pull * (1 - depth) * 0.85
            let px = x + (anchor - x) * crown + side * (w + offset) * narrow + swing * depth * depth
            let py = y + h * depth - offset * cos(angle) * 0.85
                - (gap + 6) * spread * crown + frame.pull * h * depth * depth * 0.6
            rim.append(CGPoint(x: px, y: py))
        }
        // The shy pose grows directly out of the sides of the icon. Keep the
        // lower half of the same liquid contour, with no crop at the bar edge.
        if shy {
            path.move(to: CGPoint(x: anchor - 12, y: menuHeight - 12))
            path.line(to: CGPoint(x: anchor + 12, y: menuHeight - 12))
            path.curve(to: rim[8], controlPoint1: CGPoint(x: anchor + 12, y: menuHeight + 2),
                       controlPoint2: CGPoint(x: rim[8].x, y: rim[8].y - 9))
        } else {
            path.move(to: rim[0])
        }
        for i in (shy ? 8..<24 : rim.indices) {
            let n = rim.count
            let a = rim[(i + n - 1) % n], b = rim[i], c = rim[(i + 1) % n], d = rim[(i + 2) % n]
            path.curve(to: c, controlPoint1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                       controlPoint2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
        }
        if shy {
            path.curve(to: CGPoint(x: anchor - 12, y: menuHeight - 12),
                       controlPoint1: CGPoint(x: rim[24].x, y: rim[24].y - 9),
                       controlPoint2: CGPoint(x: anchor - 12, y: menuHeight + 2))
        }
        path.close()
        ink.setFill()
        NSGraphicsContext.saveGraphicsState()
        if !shy {
            NSBezierPath(rect: CGRect(x: 0, y: menuHeight, width: bounds.width, height: bounds.height)).addClip()
        }
        path.fill()
        NSGraphicsContext.restoreGraphicsState()

        // Two curved lips meet at a narrowing waist. Once they separate, both
        // tips recede into their own surface instead of cutting the bridge off.
        let release = frame.release
        let waist = min(10, w) * (1 - frame.pinch)
        let middle = (anchor + x) / 2
        let seam = menuHeight + gap * 0.5
        let cap = NSBezierPath(roundedRect: CGRect(x: anchor - 12, y: menuHeight - 24, width: 24, height: 24),
                               xRadius: 10, yRadius: 10)
        cap.fill()
        if !shy && release < 1 && spread > 0.08 {
            for sign: CGFloat in [1, -1] {
                let origin = sign > 0 ? anchor : x
                let base = sign > 0 ? menuHeight - 6 : y + 7
                let tip = seam + (base - seam) * release
                let half = sign > 0 ? 11.0 : min(16, w * 0.65)
                let lip = NSBezierPath()
                lip.move(to: CGPoint(x: origin - half, y: base))
                lip.curve(to: CGPoint(x: middle - waist, y: tip),
                          controlPoint1: CGPoint(x: origin - half, y: base + sign * 5),
                          controlPoint2: CGPoint(x: middle - waist, y: tip - sign * 4))
                lip.line(to: CGPoint(x: middle + waist, y: tip))
                lip.curve(to: CGPoint(x: origin + half, y: base),
                          controlPoint1: CGPoint(x: middle + waist, y: tip - sign * 4),
                          controlPoint2: CGPoint(x: origin + half, y: base + sign * 5))
                lip.close()
                lip.fill()
            }
        }
        if let saveElapsed {
            drawSaveFeedback(in: CGRect(x: anchor - 8, y: menuHeight - 20, width: 16, height: 16),
                             elapsed: saveElapsed, reduced: reduced, color: Stage.mist.accent)
        } else if shy && spread > 0.48 {
            let cue = "⌘S" as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                                                             .foregroundColor: stage.accent]
            let size = cue.size(withAttributes: attributes)
            cue.draw(at: CGPoint(x: anchor - size.width / 2, y: menuHeight - 12 - size.height / 2),
                     withAttributes: attributes)
        } else if menuHeight >= 20 {
            drawSave(in: CGRect(x: anchor - 7, y: menuHeight - 19, width: 14, height: 14),
                     pulse: frame.pulse, color: stage.accent)
        }
        if expression.soften < 1, let line, frame.messageProgress > 0 && frame.reach < 1 {
            let request = line.text
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .medium),
                                                             .foregroundColor: NSColor.white]
            let width = ceil((request as NSString).size(withAttributes: attributes).width) + 26
            let left = min(bounds.width - width - 4, max(4, anchor - width / 2))
            let rise = pow(max(0, 1 - frame.messageProgress * 5), 3)
            let bubble = CGRect(x: left, y: menuHeight + 126 + 7 * rise, width: width, height: 32)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.cgContext.setAlpha(min(1, frame.messageProgress * 12) * (1 - frame.reach) * (1 - expression.soften))
            ink.setFill()
            NSBezierPath(roundedRect: bubble, xRadius: 15, yRadius: 15).fill()
            let tip = min(bubble.maxX - 18, max(bubble.minX + 18, x))
            let tail = NSBezierPath()
            tail.move(to: CGPoint(x: tip - 6, y: bubble.minY + 1))
            tail.line(to: CGPoint(x: tip, y: bubble.minY - 5))
            tail.line(to: CGPoint(x: tip + 6, y: bubble.minY + 1))
            tail.fill()
            let visible = line.visible(at: frame.messageProgress) as NSString
            visible.draw(at: CGPoint(x: left + 13, y: bubble.minY + 8), withAttributes: attributes)
            if frame.messageProgress < 1 {
                stage.accent.setFill()
                CGRect(x: left + 15 + visible.size(withAttributes: attributes).width,
                       y: bubble.minY + 9, width: 1.5, height: 14).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        guard spread > 0.48 else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        path.addClip()
        NSGraphicsContext.current?.cgContext.setAlpha(min(1, (spread - 0.48) / 0.32))
        let transform = NSAffineTransform()
        transform.translateX(by: x, yBy: y + h * (shy ? 0.58 : 0.35))
        transform.scale(by: spread * (stage == .flare ? 1.2 : 1))
        transform.rotate(byDegrees: (happy ? 1 : -1) * near * gazeX * 7 + wiggle + pose.tilt)
        transform.concat()

        let blink = idle.blink(at: t)
        let relax = expression.soften
        let smile = expression.smile
        let lift = reduced ? 0 : 2 * sin(smile * .pi)
        NSColor.white.blended(withFraction: smile, of: Stage.mist.accent)!.setStroke()
        for side: CGFloat in [-1, 1] {
            let opening = gesture?.side == side ? pose.wink : 0
            let eyes = expression.eyes * (1 - opening)
            let eyeX = side * (stage == .flare ? 11 : 8) + gazeX * 3 * (1 - relax)
            let eyeY = gazeY * 2 * (1 - relax) + (shy ? -2 : 4) * expression.eyes - lift - 2 * opening
            let wink = shy && side == 1 ? max(0, (near - 0.58) * 3) : 0
            let open = max(0, 1 - max(blink, wink) * (1 - relax)) * (1 - eyes)
            let tilt: CGFloat = [0, 0, 1.7, 2.6][stage.index]
            let eye = NSBezierPath()
            let half = open * (stage == .gold ? 3.2 : 2.3)
            // Relax the angled eyes to vertical before curling them into crescents.
            let slant = side * (tilt * open + 1.8 * (1 - open)) * (1 - relax)
            let dx = slant - 3 * eyes
            eye.move(to: CGPoint(x: eyeX + dx, y: eyeY - half))
            eye.curve(to: CGPoint(x: eyeX - dx, y: eyeY + half),
                      controlPoint1: CGPoint(x: eyeX + dx * 0.66, y: eyeY - half * 0.66 - 5 * eyes),
                      controlPoint2: CGPoint(x: eyeX - dx * 0.66, y: eyeY + half * 0.66 - 5 * eyes))
            eye.lineWidth = 2 + open * 2 + 0.4 * eyes
            eye.lineCapStyle = .round
            eye.stroke()
        }
        if shy && smile == 0 { return }
        let mouth = NSBezierPath()
        let bend: CGFloat = [3 + near * 1.5, 1.5, 0, -2.5][stage.index]
        let mx = gazeX * 2 * (1 - relax)
        let my = (shy ? 1 : 8.5 + smile * 2.5) - lift
        let radius = shy ? 4 * smile : 3 + 4 * smile
        let curve = bend * (1 - (bend < 0 ? relax : smile)) + radius * smile
        mouth.move(to: CGPoint(x: mx - radius, y: my))
        mouth.curve(to: CGPoint(x: mx + radius, y: my),
                    controlPoint1: CGPoint(x: mx - radius * 0.6, y: my + curve),
                    controlPoint2: CGPoint(x: mx + radius * 0.6, y: my + curve))
        mouth.lineWidth = shy ? 2.4 * smile : 1.6 + 0.8 * smile
        mouth.lineCapStyle = .round
        mouth.stroke()
        if shy || relax == 1 { return }
        transform.invert()
        transform.concat()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let shortcut = "⌘S" as NSString
        let size = shortcut.size(withAttributes: attributes)
        NSGraphicsContext.current?.cgContext.setAlpha(min(1, max(0, (spread - 0.66) / 0.22)) * (1 - relax))
        shortcut.draw(at: CGPoint(x: x + swing * 0.55 - size.width / 2, y: y + h * 0.68 - 4), withAttributes: attributes)
    }
}
