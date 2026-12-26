import simd

/// The rooms that can be built: the office behind the checkout, the figure room in front of the store, and the big hall behind the wall with the comics.
enum Room: String, CaseIterable, Codable, Identifiable {
    case office, figures, hall
    var id: String { rawValue }
    var name: String { self == .office ? "Staff office" : self == .figures ? "Figure room" : "Event hall" }
    var sign: String { self == .office ? "STAFF ONLY" : self == .figures ? "FIGURES" : "HALL" }
    /// Along the street front of the store, and out to the front.
    var size: V2 { self == .office ? V2(66, 60) : self == .figures ? V2(78, 96) : V2(192, 216) }
    /// Next to the figure room there is space for one more. It can move over there.
    static let gap: Float = 114
    var front: Float { self == .hall ? Self.gap : size.x }
    var feature: Feature { self == .office ? .office : self == .figures ? .figureRoom : .hall }
    /// Where the wall to the store may have a door.
    var slots: [Float] { self == .office ? [17, 53] : self == .figures ? [61, 17] : [18, 219] }          // to the right and to the left of the comics
    func half(_ slot: Int) -> Float { self == .office && slot == 0 ? 9 : self == .office || (self == .hall && slot == 1) ? 12 : self == .hall ? 13 : 15 }
}

/// A place in a wall that can be a door.
struct Doorway: Equatable, Identifiable {
    let id: String, room: Room, other: Room?           // no other room: it leads to the store
    let at: V2, half: Float
    let across: Bool                                   // you walk through it along x
    /// The hole in the wall.
    var hole: Layout.Area { across ? Layout.Area(V2(at.x - 3, at.y - half), V2(at.x + 3, at.y + half)) : Layout.Area(V2(at.x - half, at.y - 3), V2(at.x + half, at.y + 3)) }
    /// Nothing may stand here. Behind the checkout there is only a little room, and that is enough for John.
    var clear: Layout.Area {
        let near: Float = room == .office ? 7 : 26, far: Float = room == .office ? 18 : 24
        return across ? Layout.Area(V2(at.x - 21, at.y - half + 2), V2(at.x + 21, at.y + half - 2)) : Layout.Area(V2(at.x - half + 2, at.y - near), V2(at.x + half - 2, at.y + far))
    }
    /// What it says over the door.
    var sign: String { room.sign }
}

extension Layout {
    static let front: Float = 299                      // where the rooms begin
    /// The inside of a room, also when it is not built yet.
    func space(_ r: Room) -> Area {
        if r == .hall { return Area(V2(-pull - 6 - r.size.x, 0), V2(-pull - 6, r.size.y)) }
        var x: Float = 262
        for q in order.reversed() { if q == r { return Area(V2(x - r.size.x, Self.front), V2(x, Self.front + r.size.y)) }; x -= q.front + 6 }
        return Area(.zero, .zero)
    }
    func has(_ r: Room) -> Bool { built.contains(r) }
    /// How far the street moves away from the store.
    var deep: Float { built.filter { $0 != .hall }.map { $0.size.y + 8 }.max() ?? 0 }
    /// Every place where a door is possible.
    var doorways: [Doorway] {
        var d: [Doorway] = []
        for r in order where has(r) { let a = space(r); for (k, x) in r.slots.enumerated() { d.append(Doorway(id: "\(r.rawValue)-\(k)", room: r, other: nil, at: r == .hall ? V2(-pull - 3, x) : V2(a.lo.x + x, 296), half: r.half(k), across: r == .hall)) } }
        for (l, r) in zip(order, order.dropFirst()) where has(l) && has(r) && l != .hall && r != .hall {
            let x = space(r).lo.x - 3, long = min(l.size.y, r.size.y), key = [l.rawValue, r.rawValue].sorted().joined(separator: "+")
            let ys: [Float] = long < 70 ? [long / 2] : [long - 19, 19], half = min(l.half(1), r.half(1))
            // the sign names the room with more secrets
            let (a, b) = l == .office ? (l, r) : (r, l)
            for (k, y) in ys.enumerated() { d.append(Doorway(id: "\(key)-\(k)", room: a, other: b, at: V2(x, Self.front + y), half: half, across: true)) }
        }
        return d
    }
    var openDoors: [Doorway] { doorways.filter { doors.contains($0.id) } }
    /// The room this spot is in, if it is one of them.
    func room(at p: V2) -> Room? { built.first { space($0).has(p) } }
    /// The same rooms, doors and walls, but everything else back in its first place.
    var fresh: Layout {
        var l = Layout(); l.built = built; l.order = order; l.doors = doors; l.wall = wall
        l = l.pulled(to: back)
        if has(.hall) { let (x, y) = l.hallCorner; l.put(.jukebox, x, y) }
        return l
    }
    /// The jukebox likes the back of the event hall.
    var hallCorner: (Int, Int) { let q = space(.hall).lo + V2(114, 5) - Piece.jukebox.home.lo; return (Int((q.x / Self.square).rounded()), Int((q.y / Self.square).rounded())) }
}
