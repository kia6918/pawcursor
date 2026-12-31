import CoreGraphics
import Foundation

enum Pose: String, CaseIterable {
    case right, left, down, up, idle, sit, sleep, alert, click
}

struct Frame: Decodable {
    let image: String
    let index: Int
    let ms: Int
    init(from decoder: Decoder) throws {
        var values = try decoder.unkeyedContainer()
        image = try values.decode(String.self)
        index = try values.decode(Int.self)
        ms = try values.decode(Int.self)
        guard values.isAtEnd, (1...60000).contains(ms) else { throw InvalidPack() }
    }
}

struct InvalidPack: Error {}
struct Pack: Decodable {
    struct Grid: Decodable {
        let file: String
        let columns, rows: Int
    }
    let version: Int
    let anchor: [Double]
    let images: [String: Grid]
    let animations: [String: [Frame]]

    static func read(_ url: URL) throws -> Pack {
        let p = try JSONDecoder().decode(Pack.self, from: Data(contentsOf: url))
        guard p.version == 1, p.anchor.count == 2,
              p.anchor.allSatisfy({ (0...1).contains($0) }) else { throw InvalidPack() }
        for g in p.images.values {
            guard (1...256).contains(g.columns), (1...256).contains(g.rows),
                  !g.file.contains("/"), g.file.hasSuffix(".png") else { throw InvalidPack() }
        }
        guard Pose.allCases.allSatisfy({ p.animations[$0.rawValue] != nil }) else { throw InvalidPack() }
        for frames in p.animations.values {
            guard !frames.isEmpty else { throw InvalidPack() }
            for f in frames {
                guard let g = p.images[f.image], (0..<g.columns*g.rows).contains(f.index)
                else { throw InvalidPack() }
            }
        }
        return p
    }

    func duration(_ pose: Pose) -> Double {
        Double(animations[pose.rawValue]!.reduce(0) { $0 + $1.ms }) / 1000
    }

    func frame(_ pose: Pose, _ elapsed: Double) -> Frame {
        var t = Int(elapsed * 1000) % Int((duration(pose)*1000).rounded())
        let frames = animations[pose.rawValue]!
        for f in frames {
            t -= f.ms
            if t < 0 { return f }
        }
        return frames[0]
    }
}

struct Chase {
    var point: CGPoint?
    var mouse: CGPoint?
    var active = 0.0
    var pose = Pose.idle
    var since = 0.0

    mutating func tick(mouse m: CGPoint, bounds b: CGRect, size s: Double, speed: Double,
                       now: Double, dt: Double, click: Bool, pack: Pack?) {
        let half = min(s/2, b.width/2, b.height/2)
        let offset = half + 14
        let target = CGPoint(x: m.x + (m.x - offset < b.minX + half ? offset : -offset),
                             y: m.y - half * 0.55)
        func clamp(_ p: CGPoint) -> CGPoint {
            CGPoint(x: min(max(p.x,b.minX+half),b.maxX-half),
                    y: min(max(p.y,b.minY+half),b.maxY-half))
        }
        let goal = clamp(target)
        let start = clamp(point ?? goal)
        let dx = goal.x-start.x, dy = goal.y-start.y
        let running = hypot(dx,dy) > 1
        let fraction = running ? 1-exp(-speed*min(dt,0.1)) : 1
        point = CGPoint(x: start.x+dx*fraction, y: start.y+dy*fraction)
        if mouse != m || click || running { active = now }
        mouse = m
        let next: Pose
        if click { next = .click; since = now }
        else if pose == .sleep && active == now { next = .alert }
        else if (pose == .click || pose == .alert) && now-since < (pack?.duration(pose) ?? 0.3) { return }
        else if running { next = abs(dx) >= abs(dy) ? (dx > 0 ? .right : .left) : (dy > 0 ? .up : .down) }
        else { next = now-active >= 12 ? .sleep : now-active >= 2 ? .sit : .idle }
        if next != pose { pose = next; since = now }
    }
}
