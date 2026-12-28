import Foundation
import simd

struct Spark { var p: V3, v: V3, color: V3, size: Float, life: Float, t: Float = 0, paper = false }
struct Note { var p: V3, text: String, color: UInt32, big: Bool, life: Float, t: Float = 0 }
struct Ring { var p: V2, radius: Float, color: V3, life: Float = 0.5, t: Float = 0 }
struct Mark { var p: V2, first: Bool }
struct Tip { var icon: Icon, p: V3, alert = false, zoom: Float = 1 }
/// A tip somebody left. It hops out, rolls a little and waits to be picked up.
struct Coin: Identifiable { let id: Int; var p: V3, v: V3; let value: Int; var t: Float = 0, taken: Float = -1, pull = false }
/// The long arm on its way. k: 0 folded, 1 all the way there.
struct Reach { var from: V3, to: V3, k: Float = 0 }
struct Decal: Identifiable { let id: Int; let kind: Int; let p: V2; var alpha: Float = 1 }

/// Something lying around: a box, a comic on the counter, a bag.
final class Thing {
    enum Kind: Equatable { case crate(Int), comic(UInt32), bag, robot(Int), figures(Int, Int), table(Int), figure(Int), covers([Int], Int), stacker(Int, Int), drone(Int), barista(Int), cat(Int), pile(Int), bucket, page, parcel }
    var big = false                          // comics on the floor are drawn larger, or nobody would see them
    var off = false, tag = 0                  // broken robots hang their heads; the tag says which page of the story it is
    var kind: Kind, p: V2, z: Float, yaw: Float, fade: Float = 1, folding = false, spin: Float = 0
    init(_ k: Kind, _ p: V2, z: Float = 0, yaw: Float = 180) { (kind, self.p, self.z, self.yaw) = (k, p, z, yaw) }
    private static let ramps = [Ramp(0xf2be80, 0xe5ac69, 0xc8904f, 0xa8773f, 0x85602f), Ramp(0xffe9b8, 0xffdc96, 0xe8c070, 0xd0a860, 0xa8834a), Ramp(0xfffdf6, 0xf2eada, 0xded7c9, 0xb4afa7, 0x8d8a86),
                                Ramp(0xe0523f, 0xcf3f33, 0xa8322a, 0x842720, 0x5f1c18), Ramp(0x4b4e55, 0x383a44, 0x25262e, 0x1b1d25, 0x121317), Ramp(0x3a86d8, 0x2468b4, 0x1d5290, 0x173f70, 0x102c50), Ramp(0xffd257, 0xeab32f, 0xc99427, 0xa2761f, 0x775616)]
    func draw(into cv: PixelCanvas, lift: Float = 0) {
        var b = Builder(yaw: rad(yaw)), extra: [Ramp] = []
        b.origin.z += lift
        let I = matrix_identity_float3x3
        switch kind {
        case .crate(let n):
            b.box(V3(0, 0, 7), V3(8.2, 9.4, 7), I, 0)
            b.part = 2
            b.box(V3(0, 0, 14.05), V3(7.2, 8.4, 0.3), I, 4)
            b.part = 3
            for k in 0..<min(6, (n + 2) / 3) { b.box(V3(-5.6 + Float(k) * 2.2, 0, 13.4), V3(0.8, 6.8, 2.2 + Float(k % 2) * 0.4), rotY(-0.12), [3, 5, 6, 2][k % 4]) }
            b.part = 4
            for sd in [Float(1), -1] { b.box(V3(0, 12.4 * sd, 14.6), V3(7.8, 3.4, 0.35), rotX(-0.35 * sd), 0, flat: 0.1); b.box(V3(10.8 * sd, 0, 14.4), V3(3.0, 9.0, 0.35), rotY(0.4 * sd), 0) }
        case .comic(let c):
            extra = [Ramp.from(c)]
            let k: Float = big ? 1.7 : 1
            b.box(V3(0, 0, 0.5), V3(4.3 * k, 3.0 * k, 0.5 * k), rotZ(0.3), 7)
            b.part = 2
            b.box(V3(1.9, 0.6, 0.9) * k, V3(1.1 * k, 2.3 * k, 0.3), rotZ(0.3), 6)
        case .bag:
            b.box(V3(0, 0, 5), V3(2.4, 4.2, 5), I, 2)
            b.part = 2
            b.box(V3(0.1, 0, 5), V3(2.5, 1.6, 1.7), I, 3)
        case .robot(let step):
            let bob = sin(spin * 0.7) * 0.35, body = step > 2 ? 3 : step > 1 ? 6 : 5
            for sd in [Float(1), -1] { b.part = 2; b.ball(V3(-2.5, 6.6 * sd, 3.2), V3(3.2, 1.3, 3.2), I, 4) }
            b.part = 1
            b.limb(V3(0, 0, 4.4 + bob), V3(0, 0, 8.8 + bob), 7.4, 6.8, body, side: V3(0, 1, 0), wide: 1, thin: 1)
            b.part = 3
            b.ball(V3(0, 0, 13.2 + bob), V3(5.8, 5.8, 4.4), I, 2, clip: SIMD4<Float>(0, 0, -1, 0.1))
            b.part = 4
            b.ball(V3(4.6, 0, 12.4 + bob), V3(2.4, 4.4, 2.2), I, 4)
            for sd in [Float(1.7), -1.7] { b.dot(V3(7.0, sd, 13.4 + bob), V3(1, 0, 0), 2, 2, 0x7ff0e4, slack: 3) }
            b.part = 5
            b.limb(V3(-2, 0, 17), V3(-2.8, 0, 22.5 + bob), 0.6, 0.5, 4); b.ball(V3(-2.8, 0, 23.4 + bob), V3(repeating: 1.5), I, 3, flat: 0.2)
            for k in 0..<6 { b.part = UInt8(6 + k % 2); let a = spin + Float(k) * .pi / 3; b.box(V3(8.6 + cos(a) * 2.6, sin(a) * 4.4, 1.3), V3(1.5, 1.7, 1.2), rotZ(a), k % 2 == 0 ? 6 : 2) }
            if step > 2 { b.part = 10; for a in 0..<5 { let q = Float(a) * 1.2566; b.limb(V3(cos(q) * 3.4, sin(q) * 3.4, 17 + bob), V3(cos(q) * 3.8, sin(q) * 3.8, 20 + bob), 1, 0.3, 6) } }
            if step > 1 { b.part = 9; b.box(V3(-6.6, 0, 9.4 + bob), V3(2.4, 4.4, 3.4), I, 0); b.box(V3(-6.6, 0, 12.4 + bob), V3(1.4, 3.6, 1.6), rotY(0.1), 5) }
        case .stacker, .drone, .barista, .cat, .pile, .bucket, .page, .parcel: gadget(&b)
        case .figures(let n, let stars):
            for q in Furniture.places(stars).prefix(n) { Toy.draw(&b, q.kind, q.p) }
        case .table(let n):
            for q in Furniture.table.prefix(n) { Toy.draw(&b, q.kind, q.p) }
        case .figure(let k):
            Toy.draw(&b, k, .zero)
        case .covers(let kinds, let stars):
            for (i, (k, p)) in zip(kinds, Furniture.covers(stars)).enumerated() { Furniture.cover(&b, k, i, p) }
        }
        let toys: Bool
        switch kind { case .figures, .table, .figure, .covers, .stacker, .drone, .barista, .cat, .pile, .bucket, .page, .parcel: toys = true; default: toys = false }
        for p in b.prims { cv.draw(p) }
        cv.finish(toys ? Tint.ramps : Self.ramps + extra, dots: b.dots)
    }
}

enum Sound: Hashable { case hush, alarm, chime(Int), beep, zip, gift, rush, bell, pop, coin, step, sweep, box, page, level, good, bad, angry, tap, open, close, stock, crash, zap, meow, fix, slow, cheer }

final class World {
    let scene: StoreScene
    private(set) var router: Router
    var time: Float = 0
    var people: [Person] = []
    var things: [Thing] = [], sparks: [Spark] = [], notes: [Note] = [], rings: [Ring] = [], marks: [Mark] = [], tips: [Tip] = [], decals: [Decal] = [], coins: [Coin] = []
    var reach: Reach?, pointer: V3?                    // the long arm, and the hand that shows a beginner where to tap
    var stockBar: Float = -1
    var sunny = true, dim = false
    var shake: Float = 0
    var sound: (Sound) -> Void = { _ in }
    private var ids = 0, tipZoom: [String: Float] = [:]

    init() { scene = StoreScene(); router = Router(scene) }
    /// Aisles where only one person fits. The floor plan finds them. Every aisle has a number, so people can wait until it is empty.
    private var lanes: [Int: Int] = [:]
    func setNarrow(_ at: [V2]) {
        lanes = [:]
        var group: [Int] = Array(at.indices)          // points close to each other are the same aisle
        for k in at.indices { for m in 0..<k where simd_distance(at[k], at[m]) < 18 && group[m] != group[k] { let old = group[k], new = group[m]; for n in 0...k where group[n] == old { group[n] = new } } }
        for (k, p) in at.enumerated() { let (i, j) = scene.cell(p.x, p.y); for a in -2...2 { for b in -2...2 { lanes[(j + b) * scene.gridW + i + a] = group[k] } } }
    }
    func lane(_ p: V2) -> Int? { if lanes.isEmpty { return nil }; let (i, j) = scene.cell(p.x, p.y); return lanes[j * scene.gridW + i] }
    func nextID() -> Int { ids += 1; return ids }
    func furnish(_ f: [Furniture], _ plan: Layout = Layout(), have: [Layout.Piece: Int] = [:], rooms: [Room: Int] = [:], style: Style = .home) { scene.furnish(f, plan, have: have, rooms: rooms, style: style); router.refresh() }

    func spark(_ p: V3, _ n: Int, _ colors: [UInt32], up: Float = 60, out: Float = 34, paper: Bool = false, size: Float = 1.6) {
        for i in 0..<n {
            let a = Float.random(in: 0...6.283), r = out * Float.random(in: 0.35...1), h = colors[i % colors.count]
            sparks.append(Spark(p: p, v: V3(cos(a) * r, sin(a) * r, up * Float.random(in: 0.55...1.15)), color: V3(Float(h >> 16 & 255), Float(h >> 8 & 255), Float(h & 255)) / 255, size: paper ? 2.4 : size * Float.random(in: 0.7...1.3), life: (paper ? 1.2 : 0.6) + Float.random(in: 0...0.6), paper: paper))
        }
    }
    func trail(_ p: V3, back: V2, hot: Bool) {
        let c: V3 = !hot && people.first?.fig.look.gear.shoes == 5 ? V3(0.5, 0.94, 0.9) : hot ? [V3(1, 0.85, 0.35), V3(0.98, 0.55, 0.2), V3(0.85, 0.27, 0.18)].randomElement()! : V3(0.96, 0.94, 0.88), q = V2(-back.y, back.x) * Float.random(in: -3...3)
        sparks.append(Spark(p: p + V3(q.x, q.y, 0), v: V3(back.x * 26 + q.x, back.y * 26 + q.y, hot ? 14 : 9), color: c, size: hot ? 2.6 : 1.4, life: hot ? 0.34 : 0.28))
    }
    func float(_ p: V3, _ text: String, _ color: UInt32 = 0xffe07a, big: Bool = false) { notes.append(Note(p: p, text: text, color: color, big: big, life: big ? 1.9 : 1.25)) }
    func ring(_ p: V2, _ r: Float, _ c: V3) { rings.append(Ring(p: p, radius: r, color: c)) }
    func dropCoin(_ value: Int, from p: V3, toward d: V2) {
        let a = atan2(d.y, d.x) + Float.random(in: -0.75...0.75), r = Float.random(in: 20...42)
        coins.append(Coin(id: nextID(), p: p, v: V3(cos(a) * r, sin(a) * r, Float.random(in: 55...85)), value: value))
    }
    /// 0 to 2 are crumbs and crumpled paper, 3 to 5 is what children leave, 6 is a puddle.
    func addDirt(at p: V2, _ kind: Int? = nil) { decals.append(Decal(id: nextID(), kind: kind ?? Int.random(in: 0..<3), p: p)) }

    func update(_ dt: Float) {
        time += dt
        shake = max(0, shake - dt)
        for p in people { p.watchOut(dt * p.rate) }
        for p in people { p.update(dt * p.rate) }
        for p in people {                                         // people fade in and out at the ends of the street
            guard p.pos.x > 284 else { p.fade = 1; continue }
            p.fade = clamp(min(p.pos.y + Float(scene.d.oy) - 4, Float(scene.d.ny - scene.d.oy) + scene.layout.deep - 2 - p.pos.y) / 15)
        }
        people.removeAll { $0.gone }
        let was = scene.wanted[.front] ?? false
        scene.wanted[.front] = people.contains { $0.pos.x > 232 && $0.pos.x < 318 && abs($0.pos.y - 250) < 30 && ($0.moving && !($0.pos.x > 300 && $0.speedNow > 0 && abs($0.pos.y - 250) > 14) || $0.pos.x > 254 && $0.pos.x < 290) }
        if !was, scene.wanted[.front] == true { sound(.bell) }
        scene.updateDoors(dt)
        for i in sparks.indices {
            sparks[i].t += dt
            sparks[i].v.z -= (sparks[i].paper ? 120 : 190) * dt
            if sparks[i].paper { sparks[i].v.z = max(-42, sparks[i].v.z); sparks[i].v.x += sin(time * 7 + Float(i)) * 40 * dt }
            sparks[i].p += sparks[i].v * dt
            if sparks[i].p.z < 0 { sparks[i].p.z = 0; sparks[i].v = V3(sparks[i].v.x * 0.8, sparks[i].v.y * 0.8, 0) }
        }
        sparks.removeAll { $0.t > $0.life }
        for i in notes.indices { notes[i].t += dt }
        notes.removeAll { $0.t > $0.life }
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > $0.life }
        for i in coins.indices {
            coins[i].t += dt
            if coins[i].pull, coins[i].taken < 0 { continue }          // the magnet has it
            if coins[i].taken >= 0 { coins[i].taken += dt; if !coins[i].pull { coins[i].p.z += 95 * dt }; continue }
            guard simd_length(coins[i].v) > 0.5 || coins[i].p.z > 0 else { continue }
            coins[i].v.z -= 230 * dt
            let q = coins[i].p + coins[i].v * dt
            if scene.isFree(at: V2(q.x, q.y)) { coins[i].p.x = q.x; coins[i].p.y = q.y } else { coins[i].v.x *= -0.5; coins[i].v.y *= -0.5 }
            coins[i].p.z = q.z
            if q.z <= 0 { coins[i].p.z = 0; let up = -coins[i].v.z * 0.45; coins[i].v = up > 14 ? V3(coins[i].v.x * 0.6, coins[i].v.y * 0.6, up) : .zero }
        }
        coins.removeAll { $0.taken > 0.34 }
        for t in things where t.folding { t.fade -= dt * 2.5 }
        things.removeAll { $0.fade <= 0 }
    }

    /// Balloons over places grow in and shrink away instead of blinking.
    func showTips(_ want: [Tip], _ dt: Float) {
        var out: [Tip] = [], seen = Set<String>()
        for t in want {
            let k = "\(t.icon.rawValue)|\(Int(t.p.x))|\(Int(t.p.y))|\(t.alert)"
            seen.insert(k)
            let z = min(1, (tipZoom[k] ?? 0) + dt * 5)
            tipZoom[k] = z
            var q = t; q.zoom = z < 1 ? max(0.05, z * (1 + 0.5 * (1 - z))) : 1
            out.append(q)
        }
        tipZoom = tipZoom.filter { seen.contains($0.key) }
        tips = out
    }

    /// Takes a picture of what is happening right now, for the comic page at night.
    func photo(center: V2, up: Float = 24, w: Int = 132, h: Int = 96) -> Bitmap {
        var b = Bitmap(w, h, ax: 0, ay: 0)
        let sc = scene, x0 = max(0, min(sc.W - w, Int(sc.col(center.x, center.y)) - w / 2)), y0 = max(0, min(sc.H - h, Int(sc.row(center.x, center.y, up)) - h / 2))
        var z = [Float](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w { let i = (y + y0) * sc.W + x + x0; b.px[y * w + x] = sc.color[i] >> 24 == 0 ? Ramp.abgr(0xb7c9d3) : sc.color[i]; z[y * w + x] = Float(sc.depth[i]) } }
        let cv = PixelCanvas(w: 100, h: 112, ax: 50, ay: 88)
        func stamp(_ p: V2, _ hh: Float) {
            let c = Int(sc.col(p.x, p.y).rounded()) - 50 - x0, r = Int(sc.row(p.x, p.y, hh).rounded()) - 88 - y0, dz = sc.base(p.x, p.y) + hh - 200
            for y in 0..<112 { for x in 0..<100 {
                let q = cv.color[y * 100 + x], a = c + x, d = r + y
                guard q != 0, a >= 0, d >= 0, a < w, d < h else { continue }
                let v = Float(cv.depth[y * 100 + x]) + dz
                if v + 3 >= z[d * w + a] { b.px[d * w + a] = q; z[d * w + a] = v }
            } }
        }
        for t in things { cv.clear(); t.draw(into: cv); stamp(t.p, t.z) }
        for p in people where p.fade > 0.5 { cv.clear(); p.fig.draw(into: cv); stamp(p.pos, 0) }
        return b
    }
}
