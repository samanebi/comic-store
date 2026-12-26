import Foundation
import simd

/// The store seen from above: what may stand where, and how people get through.
extension Game {
    /// Everything that can be moved right now.
    var pieces: [Layout.Piece] {
        var p: [Layout.Piece] = [.shelf, .till]
        if owns(.bin) { p.append(.bin) }
        if owns(.reading) { p.append(.chairs) }
        if owns(.music) { p.append(.jukebox) }
        if owns(.heater) { p.append(.heater) }
        if owns(.figures) { p.append(.figures) }
        for q in Layout.Piece.islands { if let f = Feature(rawValue: q.rawValue), owns(f) { p.append(q) } }
        if owns(.figureRoom), owns(.figures) { p.append(.table); if stars(.figureRoom) > 1 { p.append(.giant) } }
        for f in Feature.allCases where owns(f) { if let q = f.piece, q.station { p.append(q) } }
        return p
    }
    /// How far the window wall may go out.
    var wallMost: Int { Plan.squares[min(3, stars(.space))] }
    /// And the wall behind the comic shelf.
    var backMost: Int { Plan.squaresBack[min(3, stars(.space2))] }
    /// Back to the first day. What has no place there looks for one.
    func tidyAll(_ turn: Int = 0) {
        let old = s.layout
        s.layout = old.fresh
        if problem(with: s.layout) == nil { return }
        // one piece after the other finds its place
        let size = { [unowned self] (p: Layout.Piece) -> Float in let a = s.layout.area(p); return (a.hi.x - a.lo.x) * (a.hi.y - a.lo.y) }
        let all = turn == 0 ? pieces : pieces.sorted { turn == 1 ? size($0) > size($1) : size($0) < size($1) }
        hidden = Set(all.filter { ![.shelf, .till, .chairs, .heater].contains($0) })
        for p in all where hidden.contains(p) { hidden.remove(p); if !findPlace(for: p) { continue } }
        hidden = []
    }

    /// Nobody can stand here without blocking a door.
    static let doors = [Layout.Area(V2(28, 0), V2(60, 28)), Layout.Area(V2(118, 0), V2(154, 28)), Layout.Area(V2(220, 224), V2(262, 278))]

    /// Why this plan does not work, or nil if it does.
    func problem(with l: Layout) -> String? {
        guard l.wall >= 0, l.wall <= wallMost, l.back >= 0, l.back <= backMost else { return "The wall can't go that far." }
        let mine = pieces.filter { !hidden.contains($0) }, area = mine.map { l.area($0) }, open = l.openDoors, shown = l.exhibits(stars(.hall)).map(\.area)
        for (k, a) in area.enumerated() {
            if !l.holds(a, mine[k]) { if let r = mine[k].room, l.has(r) { return "The \(mine[k].name.lowercased()) belongs in the \(r.name.lowercased())." }; return l.holds(s.layout.area(mine[k]), mine[k]) ? "That is outside of the store." : "The \(mine[k].name.lowercased()) is in the way." }
            if shown.contains(where: { $0.touches(a) }) { return "Something stands there already." }
            if Self.doors.contains(where: { $0.touches(a) }) || open.contains(where: { $0.clear.touches(a) }) { return "That blocks a door." }
            for b in area.indices where b != k { if a.touches(area[b]) { return "Something stands there already." } }
        }
        // everything has to be in reach, from the front door
        let sc = world.scene, free = sc.floor(l, furniture(l)), W = sc.gridW, H = sc.gridH
        let (i0, j0) = sc.cell(228, 250)
        guard free[j0 * W + i0] else { return "That blocks a door." }
        var seen = [Bool](repeating: false, count: W * H)
        func flood(_ no: (V2) -> Bool) {
            seen = .init(repeating: false, count: W * H)
            var todo = [j0 * W + i0]
            seen[j0 * W + i0] = true
            while let k = todo.popLast() {
                let i = k % W, j = k / W
                for (a, b) in [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)] where a >= 0 && b >= 0 && a < W && b < H && free[b * W + a] && !seen[b * W + a] && !no(sc.cellCenter(a, b)) { seen[b * W + a] = true; todo.append(b * W + a) }
            }
        }
        flood { _ in false }
        func reach(_ p: V2) -> Bool { let (i, j) = sc.cell(p.x, p.y); for a in -1...1 { for b in -1...1 { let u = i + a, v = j + b; if u >= 0, v >= 0, u < W, v < H, seen[v * W + u] { return true } } }; return false }
        if !reach(V2(44, 20)) { return "John can't get to the stairs." }
        if !reach(V2(136, 18)) { return "John can't get to the back room." }
        if !reach(V2(44, 258) + l[.till]) || !reach(V2(92, 266) + l[.till]) { return "Nobody can get to the checkout." }
        for d in open where !reach(d.across ? V2(d.at.x - 12, d.at.y) : V2(d.at.x, d.at.y + 12)) || !reach(d.across ? V2(d.at.x + 12, d.at.y) : V2(d.at.x, d.at.y - 6)) { return "Something stands behind a door." }
        for r in l.built where !open.contains(where: { $0.room == r || $0.other == r }) { return "The \(r.name.lowercased()) needs a door." }
        for p in [Layout.Piece.print, .parcels] where mine.contains(p) && !Self.sides(l.area(p), p).contains(where: { reach(V2($0.x, $0.y)) }) { return "Nobody can get to the \(p.name.lowercased())." }
        if !l.built.isEmpty {
            // customers do not walk through the office, and not behind the checkout
            let office = l.has(.office) ? l.space(.office).grown(4) : nil, desk = Layout.Area(V2(0, 225), V2(80, 291)) + l[.till]
            flood { office?.has($0) == true || desk.has($0) }
            for r in l.built where r != .office { let a = l.space(r); if !open.contains(where: { d in (d.room == r || d.other == r) && reach(d.across ? V2(d.at.x + (d.at.x < a.center.x ? 12 : -12), d.at.y) : V2(d.at.x, d.at.y + 12)) }) { return "Customers can't get into the \(r.name.lowercased()). The checkout may be in the way." } }
        }
        for y in Spot.bayY where !reach(V2(34, y) + l[.shelf]) { return "Nobody can get to the comics." }
        if mine.contains(.chairs), !(0..<2).contains(where: { reach(V2(76 + Float($0) * 27, 34) + l[.chairs]) }) { return "Nobody can get to the chairs." }
        if mine.contains(.bin), !reach(V2(168, 264) + l[.bin]) { return "Nobody can get to the bargain bin." }
        for q in Layout.Piece.islands where mine.contains(q) && !Self.aroundIsland.contains(where: { reach(l.area(q).center + V2($0.x, $0.y)) }) { return "Nobody can get to the \(q.name.lowercased())." }
        if mine.contains(.figures), !Self.around.contains(where: { reach(l.area(.figures).center + V2($0.x, $0.y)) }) { return "Nobody can get to the figures." }
        if mine.contains(.table), !Self.aroundTable.contains(where: { reach(l.area(.table).center + V2($0.x, $0.y)) }) { return "Nobody can get to the figure table." }
        if mine.contains(.till2) { let c = l.area(.till2).center; if !reach(V2(c.x, c.y - 10)) || !reach(V2(c.x, c.y + 28)) { return "Nobody can get to the second checkout." } }
        for p in mine where p.station && p != .till2 && p != .print && p != .parcels && !Self.sides(l.area(p), p).contains(where: { reach(V2($0.x, $0.y)) }) { return "Nobody can get to the \(p.name.lowercased())." }
        return nil
    }
    /// From where somebody can use a piece of furniture. Most of them only work from the front.
    static func sides(_ a: Layout.Area, _ p: Layout.Piece) -> [V3] {
        let c = a.center, front = V3(c.x, a.hi.y + 11, 270)
        return [.can, .print, .parcels].contains(p) ? [front, V3(a.lo.x - 11, c.y, 0), V3(c.x, a.lo.y - 11, 90), V3(a.hi.x + 11, c.y, 180)] : [front]
    }
    /// Where people look at the figures from: the front if there is room.
    static let around: [V3] = [V3(0, 27, 270), V3(37, 0, 180), V3(-37, 0, 0), V3(0, -27, 90)]
    static let aroundTable: [V3] = [V3(0, 24, 270), V3(-30, 0, 0), V3(30, 0, 180), V3(0, -24, 90)]
    static let aroundIsland: [V3] = [V3(24, 10, 180), V3(24, -12, 180), V3(-24, 10, 0), V3(-24, -12, 0), V3(0, 42, 270), V3(0, -42, 90)]

    /// The plan of the first day, with the wall where it is now.
    var firstPlan: Layout { let l = s.layout.fresh; return problem(with: l) == nil ? l : s.layout }
    func startPlanning() { planning = true; world.sound(.open) }
    func stopPlanning() { planning = false; world.sound(.close); save() }
    /// Everything goes where it is least in the way, with the walls as they are. Says so when there is nothing to do.
    func tidyPlan() -> String? {
        let now = flow.narrow.isEmpty ? 0 : flow.spots
        guard let (new, n) = bestPlan(), new != s.layout, n <= now else { return "It can't get any tidier." }
        move(to: new); return nil
    }
    /// Tries a few ways to set things up and takes the one with the widest aisles.
    func bestPlan() -> (Layout, Int)? {
        let old = s.layout
        var best: (Layout, Int)?
        for turn in 0..<3 {
            s.layout = old; tidyAll(turn)
            guard problem(with: s.layout) == nil else { continue }
            furnish()
            let n = flow.spots + (flow.doorway ? 1 : 0)
            if n < best?.1 ?? 99 { best = (s.layout, n) }
            if n == 0 { break }
        }
        s.layout = old; furnish()
        return best
    }
    func feel() { haptic(true) }
    /// Somebody drags something in the evening. It lands with a bump, and John walks around it.
    func move(to l: Layout) {
        let old = s.layout
        guard use(l) else { haptic(false); world.sound(.bad); return }
        haptic(false); world.sound(.box)
        for p in pieces where old[p] != l[p] { let a = l.area(p); for q in [a.lo, a.hi, V2(a.lo.x, a.hi.y), V2(a.hi.x, a.lo.y)] { world.spark(V3(q.x, q.y, 3), 5, [0xd8c4a4, 0xf0e4cc, 0xb89c78], up: 12, out: 22, size: 1.5) } }
        if phase == .evening { john.script.clear(); goHome() }
    }
    /// Where John waits after closing. Mia has the place behind the checkout.
    func goHome() { let p = world.scene.open(near: tillStand + V2(0, clerk(0) == nil ? 0 : -20)); john.go(p.x, p.y, 0); john.face(0) }

    /// Moves things to a new plan. The pictures, the walkways and everybody's places follow.
    @discardableResult func use(_ l: Layout) -> Bool {
        guard problem(with: l) == nil else { return false }
        s.layout = l
        furnish()
        return true
    }

    // ------------------------------------------------------------------ people need room
    struct Flow { var ways: [[V2]] = [], narrow: [V2] = [], doorway = false
        var spots: Int { var n: [V2] = []; for p in narrow where !n.contains(where: { simd_distance($0, p) < 34 }) { n.append(p) }; return n.count }
        var words: String { doorway ? "The line at the checkout blocks the door." : spots == 0 ? "People can walk freely." : spots == 1 ? "One aisle is too narrow for two people." : "\(spots) aisles are too narrow for two people." }
        var good: Bool { !doorway && spots == 0 }
    }
    /// Sends somebody along every usual way and looks how much room there is.
    func measure() -> Flow {
        let sc = world.scene, r = world.router
        var f = Flow()
        let door = V2(228, 250), pay = queueSpots[0], gates = sc.layout.openDoors.map { $0.hole.grown(12) }
        var trips = openBays.flatMap { b -> [(V2, V2)] in let p = bayFront(b); return [(door, p), (p, pay)] }
        trips.append((pay, door))
        if owns(.figures) { let p = figureFront; trips += [(door, V2(p.x, p.y)), (V2(p.x, p.y), pay)] }
        for f in islandFronts { trips += [(door, V2(f.x, f.y)), (V2(f.x, f.y), pay)] }
        for p in [Layout.Piece.stage, .arcade] { if let f = fronts[p] { trips += [(door, V2(f.x, f.y)), (V2(f.x, f.y), pay)] } }
        if let f = tableFront { trips.append((door, V2(f.x, f.y))) }
        for (a, b) in trips {
            guard let way = r.route(from: a, to: b, heading: nil, end: nil, avoid: []) else { continue }
            f.ways.append(way)
            for k in 1..<max(1, way.count) {
                let u = way[k - 1], v = way[k], l = simd_distance(u, v), d = l > 0 ? (v - u) / l : V2(1, 0), n = V2(-d.y, d.x)
                for q in stride(from: Float(0), through: l, by: 4) {
                    let p = u + d * q
                    if simd_distance(p, a) < 26 || simd_distance(p, b) < 26 || p.x > 214 && p.y < 299 || gates.contains(where: { $0.has(p) }) { continue }
                    var room = 1
                    for side in [Float(1), -1] { for m in 1...4 { if sc.isFree(at: p + n * side * Float(m * 4)) { room += 1 } else { break } } }
                    if room < 4 { f.narrow.append(p) }
                }
            }
        }
        // the line must not stand where people come in
        let block = (queueSpots.prefix(3) + queueSpots2.prefix(2)).filter { $0.x > 192 && $0.y > 214 && $0.y < 290 }
        if !block.isEmpty { f.doorway = true; f.narrow += block }
        return f
    }
    /// After the furniture moved: where people read, wait and look.
    func settle() {
        let sc = world.scene, l = sc.layout, e = l.edge
        let ways = l.openDoors.map { $0.clear.grown(4) }                 // the line does not stand in front of a door
        func clear(_ p: V2) -> Bool { !ways.contains { $0.has(p) } }
        var q: [V2] = []
        for p in [V2(92, 266), V2(116, 266), V2(140, 266), V2(160, 246), V2(184, 246)] {
            var a = p + l[.till]
            if !sc.isFree(at: a) || !clear(a) || a.x > 236 || a.y > 290 || q.contains(where: { simd_distance($0, a) < 15 }) {
                // no room there: the line turns
                let last = q.last ?? a
                let turns = [V2(0, 22), V2(0, -22), V2(-22, 0), V2(22, 0), V2(-18, -18), V2(18, -18)].map { last + $0 }
                let fits = { (t: V2) in clear(t) && t.x < 236 && t.y < 284 && t.x > 4 && t.y > 4 && (t.x < e - 4 || t.y > 206) && !q.contains { simd_distance($0, t) < 15 } && !(t.x < 84 + l[.till].x && t.x > l[.till].x - 10 && t.y > 220 + l[.till].y) }
                a = turns.first { sc.isFree(at: $0) && fits($0) } ?? sc.open(near: last, if: fits)
            }
            q.append(a)
        }
        queueSpots = q
        var q2: [V2] = []
        if owns(.till2) {
            let c = l.area(.till2)
            q2 = [sc.open(near: V2(c.center.x, c.hi.y + 11))]
            for _ in 0..<3 {
                let last = q2.last!, fits = { (t: V2) in clear(t) && t.y < 284 && t.x > 4 && t.y > 4 && (t.x < e - 4 || t.y > 206) && !(t.x > 200 && t.y > 222) && !(q + q2).contains { simd_distance($0, t) < 17 } }
                q2.append([V2(-22, 0), V2(-16, 15), V2(-16, -15), V2(0, 22), V2(0, -22), V2(22, 0)].map { last + $0 }.first { sc.isFree(at: $0) && fits($0) } ?? sc.open(near: last, if: fits))
            }
        }
        queueSpots2 = q2
        fronts = [:]
        for p in pieces where p.station && p != .till2 { let o = Self.sides(l.area(p), p); fronts[p] = o.first { sc.isFree(at: V2($0.x, $0.y)) } ?? { let c = sc.open(near: V2(o[0].x, o[0].y)); return V3(c.x, c.y, o[0].z) }() }
        let taken = q2 + fronts.values.map { V2($0.x, $0.y) }
        var r: [V3] = [V3(112, 98, 90), V3(116, 130, 0), V3(112, 162, 0), V3(160, 62, 90), V3(160, 102, 90), V3(160, 142, 90), V3(84, 206, 45), V3(128, 218, 45)]
        if l.wall > 2 { r += [V3(e - 24, 56, 90), V3(e - 24, 128, 180)] }
        if l.wall > 4 { r += [V3(e - 26, 92, 180), V3(e - 28, 168, 90)] }
        if l.back > 2 { r += [V3(24 - l.pull, 236, 0), V3(30, 214, 45)] }
        if l.has(.hall) {
            // the audience, and people who listen to the jukebox
            let c = owns(.stage) ? l.area(.stage).center + V2(0, 18) : l.space(.hall).center, h = l.space(.hall)
            r += [V3(c.x - 24, c.y + 34, 270), V3(c.x, c.y + 40, 270), V3(c.x + 24, c.y + 34, 270), V3(h.lo.x + 34, h.lo.y + 96, 180), V3(h.lo.x + 34, h.lo.y + 140, 180), V3(h.lo.x + 122, h.lo.y + 38, 270), V3(h.lo.x + 104, h.lo.y + 126, 225)]
        }
        if l.has(.figures) { let h = l.space(.figures); r += [V3(h.hi.x - 12, h.lo.y + 44, 180), V3(h.lo.x + 12, h.hi.y - 10, 0)] }
        let shelves = (0..<4).map(bayFront)
        r = r.filter { p in sc.isFree(at: V2(p.x, p.y)) && clear(V2(p.x, p.y)) && !q.contains { simd_distance($0, V2(p.x, p.y)) < 18 } && !taken.contains { simd_distance($0, V2(p.x, p.y)) < 16 } && !shelves.contains { simd_distance($0, V2(p.x, p.y)) < 22 } && simd_distance(V2(136, 18), V2(p.x, p.y)) > 24 && !(owns(.figures) && simd_distance(sc.showcase + V2(0, 27), V2(p.x, p.y)) < 20) }
        if r.count < 4 { r += [V3(112, 98, 90), V3(150, 190, 45), V3(90, 200, 45)].map { let c = sc.open(near: V2($0.x, $0.y)); return V3(c.x, c.y, $0.z) } }
        readSpots = r
        let c = sc.showcase
        figureFront = Self.around.map { V3(c.x + $0.x, c.y + $0.y, $0.z) }.first { sc.isFree(at: V2($0.x, $0.y)) } ?? V3(c.x, c.y + 27, 270)
        islandFronts = islands.map { q in let m = l.area(q).center; return Self.aroundIsland.map { V3(m.x + $0.x, m.y + $0.y, $0.z) }.first { sc.isFree(at: V2($0.x, $0.y)) } ?? V3(m.x + 24, m.y, 180) }
        tableFront = pieces.contains(.table) ? { let m = l.area(.table).center; return Self.aroundTable.map { V3(m.x + $0.x, m.y + $0.y, $0.z) }.first { sc.isFree(at: V2($0.x, $0.y)) } }() : nil
        findPosts()
        flow = measure()
        world.setNarrow(level >= Feature.space.level ? flow.narrow : [])
    }
    func bayFront(_ b: Int) -> V2 { world.scene.bay(b) + V2(32, -1) }
    var tillStand: V2 { V2(44, 258) + world.scene.till }
}
