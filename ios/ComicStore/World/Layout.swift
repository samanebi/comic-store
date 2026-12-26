import simd

/// Where things stand. Everything moves by whole floor squares, counted from the place it had on the first day.
struct Layout: Codable, Equatable {
    static let square: Float = 12
    enum Piece: String, CaseIterable, Codable, Identifiable {
        case shelf, till, bin, chairs, jukebox, heater, figures, island, can, coffee, mirror, desk, till2, glass, stage, arcade, print, parcels, island2, island3, table, giant
        var id: String { rawValue }
        var name: String { ["Comic shelf", "Checkout", "Bargain bin", "Reading corner", "Jukebox", "Heater", "Figure shelf", "Top 10 shelf", "Hungry bin", "Coffee bar", "Hero mirror", "Old comics desk", "Second checkout", "Glass case", "Stage", "Arcade corner", "Print corner", "Packing table", "New arrivals shelf", "Classics shelf", "Figure table", "Giant robot"][Self.allCases.firstIndex(of: self)!] }
        /// The floor it covers on the first day.
        var home: Area {
            switch self {
            case .shelf: Area(V2(0, 42), V2(18, 204))
            case .till: Area(V2(0, 225), V2(80, 288))
            case .bin: Area(V2(153, 276), V2(183, 292))
            case .chairs: Area(V2(65, 3), V2(118, 23))
            case .jukebox: Area(V2(3, 8), V2(23, 28))
            case .heater: Area(V2(154, 1), V2(180, 11))
            case .figures: Area(V2(122, 48), V2(168, 74))
            case .island: Area(V2(88, 51), V2(108, 107))
            case .island2: Area(V2(88, 135), V2(108, 191))
            case .island3: Area(V2(142, 57), V2(162, 113))
            case .table: Area(V2(100, 380), V2(136, 404))
            case .giant: Area(V2(120, 380), V2(136, 396))
            case .can: Area(V2(200, 275), V2(216, 291))
            case .coffee: Area(V2(188, 1), V2(232, 19))
            case .mirror: Area(V2(238, 1), V2(260, 9))
            case .desk: Area(V2(212, 52), V2(252, 70))
            case .till2: Area(V2(196, 162), V2(236, 196))
            case .glass: Area(V2(200, 104), V2(240, 122))
            case .stage: Area(V2(204, 102), V2(288, 138))
            case .arcade: Area(V2(-66, 1), V2(-18, 23))
            case .print: Area(V2(-66, 270), V2(-24, 290))
            case .parcels: Area(V2(-66, 222), V2(-24, 240))
            }
        }
        /// Where it stands inside the room it belongs to, once that is built.
        private var corner: V2 {
            switch self {
            case .figures: V2(1, 3)
            case .table: V2(8, 58)
            case .giant: V2(58, 74)
            case .stage: V2(24, 2)
            case .arcade: V2(64, 148)
            case .parcels: V2(24.4, 1)
            default: V2(1, 39)
            }
        }
        /// These things have a room of their own.
        var room: Room? { switch self { case .figures, .table, .giant: .figures; case .stage, .arcade: .hall; case .print, .parcels: .office; default: nil } }
        /// And these may stand in the event hall if somebody wants them there.
        var social: Bool { [.jukebox, .coffee, .mirror, .chairs, .can, .desk, .glass].contains(self) }
        func home(in l: Layout) -> Area {
            guard let room, l.has(room) else { return home }
            let lo = l.space(room).lo + corner
            return Area(lo, lo + home.hi - home.lo)
        }
        /// The shelves in the middle.
        static let islands: [Piece] = [.island, .island2, .island3]
        /// People do something there: they pay, play, pack or look at themselves.
        var station: Bool { let k = Self.allCases.firstIndex(of: self)!; return k >= Self.allCases.firstIndex(of: .can)! && k <= Self.allCases.firstIndex(of: .parcels)! }
        /// How high it is, for balloons and fingers.
        var tall: Float { switch self { case .can: 26; case .coffee: 42; case .mirror: 58; case .desk: 26; case .till2: 34; case .glass: 34; case .stage: 20; case .arcade: 50; case .print: 34; case .parcels: 28; default: 60 } }
    }
    struct Area: Equatable {
        var lo: V2, hi: V2
        init(_ a: V2, _ b: V2) { lo = a; hi = b }
        var center: V2 { (lo + hi) / 2 }
        func grown(_ k: Float) -> Area { Area(lo - V2(k, k), hi + V2(k, k)) }
        func has(_ p: V2) -> Bool { p.x > lo.x && p.x < hi.x && p.y > lo.y && p.y < hi.y }
        static func + (a: Area, d: V2) -> Area { Area(a.lo + d, a.hi + d) }
        func touches(_ b: Area, slack: Float = 1.5) -> Bool { lo.x < b.hi.x - slack && b.lo.x < hi.x - slack && lo.y < b.hi.y - slack && b.lo.y < hi.y - slack }
    }
    private(set) var moved: [String: [Int]] = [:]
    var built: [Room] = [], order: [Room] = [.office, .figures, .hall], doors: Set<String> = []           // the rooms, from left to right in front of the store, and where the doors are. `.hall` is the free place in that row
    var wall = 0, back = 0                                             // how many squares the window wall and the shelf wall went out

    func squares(_ p: Piece) -> (Int, Int) { if let m = moved[p.rawValue], m.count == 2 { return (m[0], m[1]) }; return (0, 0) }
    mutating func put(_ p: Piece, _ x: Int, _ y: Int) { moved[p.rawValue] = x == 0 && y == 0 ? nil : [x, y] }
    subscript(_ p: Piece) -> V2 { let (x, y) = squares(p); return V2(Float(x), Float(y)) * Self.square }
    func area(_ p: Piece) -> Area { p.home(in: self) + self[p] }
    var push: Float { Float(wall) * Self.square }
    var pull: Float { Float(back) * Self.square }
    /// The inner side of the window wall.
    var edge: Float { 180 + push }
    static let most = 7, mostBack = 6                                                // then it is in line with the front door
    /// Inside the walls: the big room, and the entrance in front of it.
    func holds(_ a: Area, _ p: Piece) -> Bool {
        func within(_ r: Room) -> Bool { let q = space(r).grown(1.5); return a.lo.x > q.lo.x && a.lo.y > q.lo.y && a.hi.x < q.hi.x && a.hi.y < q.hi.y }
        if let r = p.room, has(r) { return within(r) }
        if p.social, has(.hall), within(.hall) { return true }
        guard a.lo.x > -1.5 - pull, a.lo.y > -1.5, a.hi.y < 293.5 else { return false }
        return a.hi.x < (a.lo.y < 205 ? edge : 262) + 1.5
    }
}
extension Layout {
    private enum Keys: String, CodingKey { case moved, wall, back, built, order, doors }
    init(from d: Decoder) throws {
        self.init()
        let c = try d.container(keyedBy: Keys.self)
        moved = (try? c.decode([String: [Int]].self, forKey: .moved)) ?? [:]
        wall = (try? c.decode(Int.self, forKey: .wall)) ?? 0; back = (try? c.decode(Int.self, forKey: .back)) ?? 0
        built = (try? c.decode([Room].self, forKey: .built)) ?? []; doors = (try? c.decode(Set<String>.self, forKey: .doors)) ?? []
        if let o = try? c.decode([Room].self, forKey: .order), Set(o).count == 3, o.first == .office { order = o }
    }
}
extension Layout {
    /// The shelf wall goes out by `n` squares. The comics go with it if they stood in front of it.
    func pulled(to n: Int) -> Layout {
        var l = self
        let (a, b) = squares(.shelf)
        if a == -back { l.put(.shelf, -n, b) }
        // what stands in the hall goes along with it
        if has(.hall) { let h = space(.hall).grown(3); for p in Piece.allCases where p.social && h.has(area(p).center) { let (x, y) = squares(p); l.put(p, x + back - n, y) } }
        l.back = n
        return l
    }
}
