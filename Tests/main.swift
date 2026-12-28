import Foundation
func time(_ minutes: Double) -> Date { Date(timeIntervalSince1970: minutes * 60) }
var r = Reminder()
r.observe(["a": false], at: time(0))
assert(r.due(at: time(90)) == nil)
r.observe(["a": true], at: time(100))
r.observe(["a": true, "b": true], at: time(105))
r.acknowledge(at: time(109))
assert(r.due(at: time(109.99)) == nil)
for level in [10,20,30,60] {
    assert(r.due(at: time(100 + Double(level))) == level)
    assert(r.due(at: time(100 + Double(level))) == nil)
}
r.observe(["a": false, "b": true], at: time(161))
assert(r.minutes(at: time(161)) == 56)
assert(r.due(at: time(165)) == 60)
r.observe([:], at: time(170))
assert(r.oldest == nil)
r.observe(nil, at: time(180))
r.observe(nil, at: time(185))
assert(r.due(at: time(190)) == 10)
r.acknowledge(at: time(191))
assert(r.due(at: time(200)) == nil)
assert(r.due(at: time(201)) == 10)
print("Reminder tests passed")

import JavaScriptCore
assert(AdobeMonitor.isCandidate(bundleID: "com.adobe.Acrobat.Pro", name: "Adobe Acrobat"))
assert(AdobeMonitor.isCandidate(bundleID: "com.adobe.Reader", name: "Reader"))
assert(!AdobeMonitor.isCandidate(bundleID: "com.adobe.LightroomCC", name: "Lr"))
assert(!AdobeMonitor.isCandidate(bundleID: "com.adobe.LightroomClassicCC7", name: "LrC"))
assert(!AdobeMonitor.isCandidate(bundleID: "com.adobe.lr", name: "Adobe Lightroom Classic"))
assert(!AdobeMonitor.isCandidate(bundleID: "com.adobe.Photoshop.helper", name: "Helper"))
assert(AdobeMonitor.isCandidate(bundleID: "com.adobe.Photoshop", name: "Adobe Photoshop 2026"))
assert(!AdobeMonitor.isCandidate(bundleID: "com.example.app", name: "Adobe Photoshop"))
let suite = "AdobeSaveTests." + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
assert(!AdobeMonitor.isWatched("com.adobe.Acrobat.Pro", defaults: defaults))
assert(!AdobeMonitor.isWatched("com.adobe.Reader", defaults: defaults))
assert(AdobeMonitor.isWatched("com.adobe.Photoshop", defaults: defaults))
defaults.set(true, forKey: "watch.com.adobe.acrobat.pro")
defaults.set(false, forKey: "watch.com.adobe.photoshop")
assert(AdobeMonitor.isWatched("com.adobe.Acrobat.Pro", defaults: defaults))
assert(!AdobeMonitor.isWatched("com.adobe.Photoshop", defaults: defaults))
defaults.removePersistentDomain(forName: suite)
let js = JSContext()!
js.evaluateScript(Automation.script)
js.evaluateScript("""
let docs = [];
function Application() { return {running: () => true, documents: docs}; }
""")
func read(_ fixture: String, _ app: String = "Photoshop") -> String {
    js.evaluateScript("docs = \(fixture); run(['com.adobe.\(app)'])")!.toString()
}
assert(read("[]") == "{}")
assert(read("[{name:()=> 'A', saved:()=>false}]") == #"{"A":true}"#)
assert(read("[{name:()=> 'B', modified:()=>true, saved:()=>true}]", "InDesign") == #"{"B":true}"#)
assert(read("[{saved:()=>true}]", "InDesign") == "")
assert(read("[{id:()=>1, modified:()=>false},{id:()=>2, modified:()=>true}]") == #"{"1":false,"2":true}"#)
let acrobat = Editor(pid: 42, name: "Acrobat", bundleID: "com.adobe.Acrobat.Pro")
assert(Automation.supports(acrobat))
assert(read("[{name:()=> 'A', modified:()=>false}]", "Acrobat.Pro") == #"{"A":false}"#)
assert(read("[{name:()=> 'A', modified:()=>true, fileAlias:()=>'/one/A'}]", "Acrobat.Pro") == #"{"/one/A":true}"#)
assert(read("[{saved:()=>true}]", "Acrobat.Pro") == "")
print("Editor filtering and simulated document tests passed")
r.observe(["x": true], at: time(210))
r.observe(nil, at: time(230))
r.acknowledge(at: time(231))
r.observe(["x": true], at: time(232))
assert(r.minutes(at: time(232)) == 1)

for stage in Stage.allCases {
    assert(stage.frame(at: 0, reduced: false).spread == 0)
    let entrance = (0...60).map { stage.frame(at: Double($0) / 60, reduced: false).spread }
    assert(entrance == entrance.sorted())
    let pooled = stage.frame(at: 0.33, reduced: false)
    let falling = stage.frame(at: 0.63, reduced: false)
    assert(pooled.strain < -0.2 && falling.strain > 0.1)
    let extensionAt: (Int) -> Double = { step in
        let f = stage.frame(at: Double(step) / 60, reduced: false)
        return f.spread * (1 + f.strain)
    }
    assert(extensionAt(34) - extensionAt(28) > 3 * (extensionAt(23) - extensionAt(17)))
    assert(stage.frame(at: 1, reduced: false).spread == 1)
    let returning = (0...60).map { stage.frame(at: stage.duration - 1 + Double($0) / 60, reduced: false).spread }
    assert(returning == returning.sorted(by: >))
    assert(returning.last == 0)
    if stage == .mist || stage == .gold {
        for step in 0...Int(stage.duration * 60) {
            let frame = stage.frame(at: Double(step) / 60, reduced: false)
            assert(frame.release == 0 && frame.pinch < 1)
        }
        assert(extensionAt(45) > 1.05 && extensionAt(60) < 1)
        let reduced = stage.frame(at: 0, reduced: true)
        assert(reduced.spread == 1 && reduced.release == 0 && reduced.pinch < 1)
    } else {
        let reaching = stage.frame(at: stage.duration - 0.65, reduced: false)
        let attached = stage.frame(at: stage.duration - 0.50, reduced: false)
        let suction = stage.frame(at: stage.duration - 0.21, reduced: false)
        assert(reaching.reach > 0 && reaching.reach < 1 && reaching.spread == 1)
        assert(attached.reach == 1 && attached.pull == 0 && attached.spread == 1)
        assert(suction.reach == 1 && suction.pull > 0.5 && suction.release == 1)
        assert(stage.frame(at: stage.duration, reduced: false).pull == 1)
        let held = stage.frame(at: 0.72, reduced: false)
        let split = stage.frame(at: 0.79, reduced: false)
        let free = stage.frame(at: 0.90, reduced: false)
        assert(held.pinch < 1 && held.strain > 0 && held.release == 0)
        assert(split.pinch == 1 && free.release == 1 && free.strain < 0)
        assert(free.descent - split.descent > 3 * (split.descent - held.descent))
        assert(stage.frame(at: 0.95, reduced: false).descent > 1)
        assert(abs(stage.frame(at: 1.31, reduced: false).strain) < 0.001)
        var reduced = Stage.Frame()
        reduced.messageProgress = stage == .flare ? 1 : 0
        assert(stage.frame(at: 0, reduced: true) == reduced)
    }
    if stage == .flare {
        let revealing = (0...180).map { stage.frame(at: Double($0) / 60, reduced: false).messageProgress }
        assert(revealing.first == 0 && revealing.last == 1)
        assert(revealing == revealing.sorted())
        let hiding = (0...Int((stage.duration - 3) * 60)).map {
            stage.frame(at: 3 + Double($0) / 60, reduced: false).messageProgress
        }
        assert(hiding == hiding.sorted(by: >) && hiding.last == 0)
        assert(stage.frame(at: stage.duration, reduced: true).messageProgress == 1)
    } else {
        for step in 0...Int(stage.duration * 60) {
            let elapsed = Double(step) / 60
            assert(stage.frame(at: elapsed, reduced: false).messageProgress == 0)
            assert(stage.frame(at: elapsed, reduced: true).messageProgress == 0)
        }
    }
}
for (a,b) in zip(Stage.allCases, Stage.allCases.dropFirst()) {
    assert(b.width > a.width && b.height > a.height && b.duration > a.duration)
}
print("Motion tests passed")

import AppKit
for text in SaveLine.lines {
    let line = SaveLine(text)
    let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .medium)]
    assert((text as NSString).size(withAttributes: attributes).width <= 204, text)
    let frames = (0...100).map { line.visible(at: Double($0) / 100) }
    assert(frames.first == "" && frames.last == text)
    assert(zip(frames, frames.dropFirst()).allSatisfy { $1.hasPrefix($0) })
    assert(line.visible(at: Stage.flare.frame(at: 0, reduced: true).messageProgress) == text)
}
print("Save message tests passed")

let initial = SaveExpression(after: 0, reduced: false)
assert(initial.soften == 0 && initial.eyes == 0 && initial.smile == 0)
let relaxing = SaveExpression(after: 0.18, reduced: false)
assert(relaxing.soften > relaxing.eyes && relaxing.smile == 0)
let grinning = SaveExpression(after: 0.42, reduced: false)
assert(grinning.eyes > grinning.smile && grinning.smile > 0)
assert(SaveExpression(after: SaveExpression.ready, reduced: false).smile == 1)
assert(SaveExpression(after: 0, reduced: true).smile == 1)
for stage in Stage.allCases {
    let start = 2.4
    assert(stage.reactionTime(from: start, after: 0) == start)
    for step in 0...90 {
        let t = stage.reactionTime(from: start, after: SaveExpression.ready + Double(step) / 60)
        let frame = stage.frame(at: t, reduced: false)
        assert(frame.spread == 1 && frame.reach == 0)
    }
    let end = stage.reactionTime(from: start, after: stage.reactionDuration)
    assert(abs(end - stage.duration) < 0.0001)
}
print("Save expression and hold tests passed")

for kind in SaveGesture.Kind.allCases {
    let gesture = SaveGesture(kind: kind)
    let middle = gesture.delay + gesture.duration / 2
    let pose = gesture.pose(at: middle, reduced: false)
    switch kind {
    case .wink: assert(pose.wink == 1 && pose.lift == 0)
    case .bounce: assert(pose.lift > 10 && pose.strain > 0)
    case .tilt: assert(abs(pose.tilt) > 15 && pose.wink == 0)
    }
    assert(gesture.pose(at: middle, reduced: true) == SaveGesture.Pose())
    assert(gesture.pose(at: SaveExpression.ready, reduced: false) == SaveGesture.Pose())
    assert(gesture.pose(at: SaveExpression.ready + 1.5, reduced: false) == SaveGesture.Pose())
    assert(gesture.pose(at: middle, reduced: false) == pose)
}
print("Happy gesture tests passed")
