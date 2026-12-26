import Foundation
import simd

/// Rooms and doors: what gets built, and what the player may change about it.
extension Game {
    /// The middle shelves that are there.
    var islands: [Layout.Piece] { Layout.Piece.islands.filter { Feature(rawValue: $0.rawValue).map(owns) ?? false } }
    /// The rooms the player knows about: built, or for sale.
    var knownRooms: [Room] { Room.allCases.filter { owns($0.feature) || level >= $0.feature.level } }
    func locked(_ f: Feature) -> Feature? { f.needs.flatMap { owns($0) ? nil : $0 } }

    /// The plan knows the rooms the player owns. New ones get their first door.
    func buildRooms() {
        // somebody with a stage from before there were rooms gets the room for free
        for f in Feature.allCases where owns(f) { if let n = f.needs, !owns(n) { s.stars[n.rawValue] = 1 } }
        for r in Room.allCases {
            if owns(r.feature), !s.layout.has(r) || !s.layout.openDoors.contains(where: { $0.room == r || $0.other == r }) { build(r) }
            else if !owns(r.feature), s.layout.has(r) {
                for d in s.layout.doorways where d.room == r || d.other == r { s.layout.doors.remove(d.id) }
                s.layout.built.removeAll { $0 == r }
                for p in Layout.Piece.allCases where p.room == r || (r == .hall && p.social && !s.layout.holds(s.layout.area(p), p)) { s.layout.put(p, 0, 0) }
            }
        }
    }
    private func build(_ r: Room) {
        if !s.layout.has(r) { s.layout.built.append(r) }
        for p in Layout.Piece.allCases where p.room == r { s.layout.put(p, 0, 0) }
        if r == .hall, owns(.music) { let (x, y) = s.layout.hallCorner; s.layout.put(.jukebox, x, y) }
        let all = s.layout.doorways.filter { !$0.across && $0.room == r } + s.layout.doorways.filter { $0.across && ($0.room == r || $0.other == r) }
        // first a door that works for the walls and the checkout, best of all with everything where it is
        for strict in [true, false] {
            hidden = strict ? [] : Set(pieces.filter { ![.shelf, .till].contains($0) })
            defer { hidden = [] }
            for d in all {
                var l = s.layout; l.doors.insert(d.id)
                if problem(with: l) == nil { s.layout = l; return }
            }
        }
        if let d = all.first { s.layout.doors.insert(d.id) }
    }

    // ------------------------------------------------------------------ what the player chooses
    /// A door more or a door less. Says why if that does not work.
    func toggle(_ d: Doorway) -> String? {
        var l = s.layout
        if l.doors.contains(d.id) { l.doors.remove(d.id) } else { l.doors.insert(d.id) }
        if let why = problem(with: l) {
            // a room with little space may only have one door: then the old one closes
            var one = l
            for q in l.openDoors where q.id != d.id && (q.room == d.room || q.other == d.room) && l.doors.contains(d.id) { one.doors.remove(q.id) }
            guard let better = makeWay(l) ?? makeWay(l, all: d.room) ?? makeWay(one) ?? makeWay(one, all: d.room) else {
                haptic(false); world.sound(.bad)
                let block = pieces.first { d.clear.touches(l.area($0)) }
                return l.doors.contains(d.id) ? block.map { "The \($0.name.lowercased()) is in the way." } ?? why : why
            }
            l = better
        }
        use(l); haptic(false); world.sound(l.doors.contains(d.id) ? .open : .close)
        world.spark(V3(d.at.x, d.at.y, 20), 16, [0xd8c4a4, 0xf0e4cc, 0xb89c78], up: 40, out: 26, size: 1.6)
        return nil
    }
    /// The same plan, but what stands in front of a door moves to the side.
    private func makeWay(_ l: Layout, all room: Room? = nil) -> Layout? {
        let old = s.layout, ways = l.openDoors.map(\.clear), loose = pieces.filter { ![.shelf, .till].contains($0) }
        s.layout = l
        defer { s.layout = old; hidden = [] }
        let off = loose.filter { p in let a = l.area(p); return !l.holds(a, p) || (room != nil && p.room == room) || ways.contains { $0.touches(a) } }
        hidden = Set(off)
        guard problem(with: s.layout) == nil else { return nil }
        for p in off { hidden.remove(p); if !findPlace(for: p) { return nil } }
        return s.layout
    }
    /// A small room gets one thing more: everything else in it goes back to where it belongs, and then there is a place.
    func refit(_ p: Layout.Piece) -> Bool {
        guard let r = p.room else { return false }
        let old = s.layout, all = pieces.filter { $0.room == r }
        for q in all { s.layout.put(q, 0, 0) }
        if problem(with: s.layout) == nil { return true }
        if let l = makeWay(s.layout, all: r) { s.layout = l; return true }
        s.layout = old
        return false
    }
    /// Two rooms next to each other change places, with everything in them. Doors that no longer fit are opened again somewhere else.
    func swap(_ k: Int) -> String? {
        let old = s.layout
        var l = old
        guard k > 0, l.order.indices.contains(k + 1) else { return nil }
        l.order.swapAt(k, k + 1)
        l.doors.formIntersection(l.doorways.map(\.id))
        if problem(with: l) == nil { return moveRooms(l) }
        // other doors, best of all where nothing has to move
        let sets = l.order.filter { l.has($0) }.map { r in l.doorways.filter { $0.room == r || $0.other == r }.sorted { !$0.across && $1.across } }
        var tries: [Set<String>] = [[]]
        for all in sets { tries = tries.flatMap { t in all.map { t.union([$0.id]) } } }
        var works: [Layout] = []
        hidden = Set(pieces.filter { ![.shelf, .till].contains($0) })
        for t in Set(tries).sorted(by: { ($0.count, $0.sorted().joined()) < ($1.count, $1.sorted().joined()) }) { var q = l; q.doors = t; if problem(with: q) == nil { works.append(q) } }
        hidden = []
        for q in works { if problem(with: q) == nil { return moveRooms(q) } }
        for q in works.prefix(6) { if let new = makeWay(q) ?? (q.openDoors.first.flatMap { makeWay(q, all: $0.room) }) { return moveRooms(new) } }
        haptic(false); world.sound(.bad)
        return works.isEmpty ? "Customers can't get in there. Move the checkout first." : "Too much stands in the way of these two rooms."
    }
    private func moveRooms(_ l: Layout) -> String? {
        guard use(l) else { return "There is no way to swap these two." }
        haptic(false); world.sound(.box); world.shake = 0.12
        for r in l.built { let a = l.space(r); for q in [a.lo, a.hi, V2(a.lo.x, a.hi.y), V2(a.hi.x, a.lo.y)] { world.spark(V3(q.x, q.y, 6), 8, [0xd8c4a4, 0xf0e4cc, 0xb89c78], up: 24, out: 30, size: 1.6) } }
        if phase == .evening { john.script.clear(); goHome() }
        return nil
    }
}
