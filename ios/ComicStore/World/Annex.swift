import simd

/// Builds rooms in front of the painted store. The street moves away, and what is between gets floors, low walls and doors.
extension StoreScene {
    private static let tall: Float = 14
    private static let top = Ramp.abgr(0x4d5a79), rim = Ramp.abgr(0x353c49), stone: [UInt32] = [0x404b65, 0xfbde9d, 0xe6d394, 0xd8d1c2, 0xaaa499].map(Ramp.abgr)

    func addRooms() {
        let D = Int(layout.deep), c1 = color0, d1 = depth0, g1 = glass0
        let doors = layout.openDoors.filter { $0.room != .hall }, rooms = layout.built.filter { $0 != .hall }.map { ($0, layout.space($0)) }
        // the bicycle leans on whatever is in front of it now
        let bike = rooms.filter { $0.1.lo.x < 40 && $0.1.hi.x > 16 }.map { Int($0.1.hi.y - Layout.front) + 6 }.max() ?? 0
        // 0 stays, 1 goes with the street, 2 is the bicycle
        var kind = [UInt8](repeating: 0, count: W * H)
        for i in 0..<W * H where d1[i] > 0 {
            let p = world(i, d1[i])
            guard p.y > 301.2 || (p.x < 262 && p.y > 299.3 && p.z < 1.2) else { continue }
            if p.z > 1, p.x > 255, p.y < 312 { continue }                  // the plant next to the door stays
            let old = p.x > 0 && p.x < 62 && p.y < 326 && (p.z > 1 || (c1[i] & 255) < 188)
            kind[i] = old ? 2 : 1
        }
        let walls = wallPlan(rooms.map(\.1), doors)
        func wall(_ x: Float, _ y: Float) -> Bool { walls.contains { x > $0.lo.x && x < $0.hi.x && y > $0.lo.y && y < $0.hi.y } }
        func hole(_ p: V3) -> Bool { doors.contains { !$0.across && p.x > $0.at.x - $0.half && p.x < $0.at.x + $0.half } }
        let e = -layout.pull
        for i in 0..<W * H {
            let q = ray(i), f = onTop(q, 0)
            var best: (UInt32, UInt16, UInt16) = (0, 0, 0)
            func lay(_ c: UInt32, _ v: UInt16, _ g: UInt16 = 0) { if v + 1 >= best.1 { best = (c, v, g) } }
            if d1[i] > 0, kind[i] == 0 {
                let p = world(i, d1[i])
                let painted = p.y > 297.5 && p.y < 301.2 && p.z < 14.6 && wall(p.x, 296)          // drawn anew, without the shadow of the bicycle
                if !painted, !(p.y > 292.3 && p.y < 301.2 && p.x < 262 && hole(p)) { best = (c1[i], d1[i], g1[i]) }
            }
            if let k = shifted(i, 0, -D), kind[k] == 1 { lay(c1[k], d1[k] + UInt16(D), g1[k]) }
            // a longer street
            if let c = street(i, q, f, (f.x < 262 ? 330 : 303) + Float(D), c1, d1) { lay(f.x < 312 && (wall(f.x, f.y - 4) || wall(f.x, f.y - 10)) ? Ramp.abgr(0xc8c2b7) : c.0, c.1) }
            if bike == 0 { if kind[i] == 2 { lay(c1[i], d1[i]) } } else if let k = shifted(i, 0, -bike), kind[k] == 2 { lay(c1[k], d1[k] + UInt16(bike)) }
            // floors
            if f.y > Layout.front - 0.5, let r = rooms.first(where: { f.x > $0.1.lo.x - 0.5 && f.x < $0.1.hi.x + 6 && f.y < $0.1.hi.y + 0.5 }) { lay(floor(r.0, r.1, f, wall), far(f) + 1) }
            else if f.y > 278, f.y <= Layout.front - 0.5, f.x > e, f.x < 262, best.1 == 0 { lay(f.y > 293 ? Ramp.abgr(f.y > 294 && f.y < 298 ? 0x8c5a34 : 0x714a22) : boards(i, f), far(f)) }
            // through the staff door one sees the foot of the shelf wall
            if best.1 == 0 { let s = onX(q, e); if s.y > 262, s.y < Layout.front, s.z > 0, s.z < 40 { lay(Ramp.abgr(s.z < 1.4 ? 0x8f8a80 : s.z < 7 ? 0xb9b3a6 : 0xd6cdb9), far(s)) } }
            // walls
            let t = onTop(q, Self.tall)
            if t.y > Layout.front - 7, wall(t.x, t.y) { lay(wall(t.x - 1, t.y) && wall(t.x + 1, t.y) && wall(t.x, t.y - 1) && wall(t.x, t.y + 1) ? Self.top : Self.rim, far(t)) }
            for w in walls {
                let a = onY(q, w.hi.y), b = onX(q, w.hi.x)
                if a.x > w.lo.x, a.x < w.hi.x, a.z > 0, a.z < Self.tall, !wall(a.x, a.y + 0.5) { lay(face(a, V2(a.x, a.y + 3), dark: false), far(a)) }
                if b.y > w.lo.y, b.y < w.hi.y, b.z > 0, b.z < Self.tall, !wall(b.x + 0.5, b.y) { lay(face(b, V2(b.x + 3, b.y), dark: true), far(b)) }
            }
            color0[i] = best.0; depth0[i] = best.1; glass0[i] = best.2
        }
    }
    /// All low walls, with a gap for every door.
    private func wallPlan(_ rooms: [Layout.Area], _ doors: [Doorway]) -> [Layout.Area] {
        var w: [Layout.Area] = []
        for a in rooms {
            w.append(Layout.Area(V2(a.lo.x - 6, a.hi.y), V2(a.hi.x + 6, a.hi.y + 6)))
            for x in [a.lo.x - 6, a.hi.x] {
                // starts under the wall of the store, so there is no gap in the corner
                var parts = [(Layout.front - 6, a.hi.y + 1)]
                for d in doors where d.across && abs(d.at.x - x - 3) < 1 { parts = parts.flatMap { p in d.at.y + d.half < p.0 || d.at.y - d.half > p.1 ? [p] : [(p.0, d.at.y - d.half), (d.at.y + d.half, p.1)] } }
                w += parts.filter { $0.1 > $0.0 }.map { Layout.Area(V2(x, $0.0), V2(x + 6, $0.1)) }
            }
        }
        // the front wall of the store between the doors. Where the bicycle was painted, there is none in the picture
        for a in rooms {
            var parts = [(max(a.lo.x - 6, -layout.pull), min(a.hi.x + 6, 262))]
            for d in doors where !d.across { parts = parts.flatMap { p in d.at.x + d.half < p.0 || d.at.x - d.half > p.1 ? [p] : [(p.0, d.at.x - d.half), (d.at.x + d.half, p.1)] } }
            w += parts.filter { $0.1 > $0.0 }.map { Layout.Area(V2($0.0, Layout.front - 6), V2($0.1, Layout.front)) }
        }
        return w
    }
    /// Inside a room the walls have its colour, outside they are like the rest of the house.
    private func face(_ p: V3, _ next: V2, dark: Bool) -> UInt32 {
        let z = p.z
        var c: UInt32
        if let r = layout.room(at: next) {
            let (a, b): (UInt32, UInt32) = r == .hall ? (0x8d4f9e, 0x6d3b80) : r == .figures ? (0x3f86c9, 0x2b659f) : (0x9fb4a6, 0x7d9486)
            c = z > 13 ? Self.stone[0] : Ramp.abgr(z < 2.4 ? 0x3a3f4d : z > 11.4 ? 0xf4f1ea : z > 7 ? a : b)
        } else { c = z > 13 ? Self.stone[0] : z > 12 ? Self.stone[1] : z > 5.6 ? Self.stone[2] : z > 4.6 ? Self.stone[3] : Self.stone[4] }
        if dark { c = Self.shade(c, 0.88) }
        return c
    }
    /// Slabs, curb and asphalt go on in the same pattern.
    private func street(_ i: Int, _ q: V2, _ f: V3, _ most: Float, _ c1: [UInt32], _ d1: [UInt16]) -> (UInt32, UInt16)? {
        if f.x > 351.4 {                                               // the side of the slab
            let s = onX(q, 351.6)
            guard s.z > -7.5, s.z < 0.4, s.y > 299.3, s.y < most else { return nil }
            return (Ramp.abgr((i % W + Int(s.y)) % 2 == 0 ? 0x95846f : 0x847563), far(s))
        }
        guard f.y > 299.3, f.y < most, f.x > -21 - layout.pull else { return nil }
        if f.x < 312 {
            let u = (f.x - 233 + 520).truncatingRemainder(dividingBy: 26), v = (f.y - 312 + 520).truncatingRemainder(dividingBy: 26)
            return (Ramp.abgr(v < 1 || (u < 2 && Int(f.y) % 2 == 0) ? 0xc8c2b7 : 0xd7d1c6), far(f))
        }
        let n = Int(((f.y - 330) / 26).rounded(.up))
        guard let k = shifted(i, 0, -26 * n), d1[k] > 0, world(k, d1[k]).z < 1 else { return nil }
        return (c1[k], UInt16(max(1, Int(d1[k]) + 26 * n)))
    }

    // ------------------------------------------------------------------ floors
    private func floor(_ r: Room, _ a: Layout.Area, _ f: V3, _ wall: (Float, Float) -> Bool) -> UInt32 {
        let x = f.x - a.lo.x, y = f.y - a.lo.y, stars = rooms[r] ?? 1
        func noise(_ i: Int, _ j: Int) -> Int { abs((i &* 73856093) ^ (j &* 19349663)) % 97 }
        var c: UInt32
        switch r {
        case .hall: c = 0x9c6b45                                       // has a painting of its own
        case .figures:                                                 // a chess board in two light colours, and a red carpet later
            let i = Int(x / 13), j = Int(y / 12)
            c = x.truncatingRemainder(dividingBy: 13) < 1 || y.truncatingRemainder(dividingBy: 12) < 1 ? 0xcdbf9f : (i + j) % 2 == 0 ? 0xf4e8cc : 0xbfdce0
            if stars > 2, x > 4, x < 60, y > 34, y < 54 { c = x < 6 || x > 58 || y < 36 || y > 52 ? 0xf2b92c : 0xc8392f }
        case .office:
            c = x.truncatingRemainder(dividingBy: 16) < 1 || y.truncatingRemainder(dividingBy: 15) < 1 ? 0xaeb4b8 : noise(Int(x / 2), Int(y / 2)) < 9 ? 0xb9bfc3 : 0xc9ced1
        }
        // a soft shadow along the walls the light comes over
        let q = Ramp.abgr(c)
        return wall(f.x + 5, f.y) || wall(f.x, f.y + 5) ? Self.shade(q, 0.86) : q
    }
}

extension Furniture {
    private static let I = matrix_identity_float3x3
    private typealias T = Tint
    private static let deep = Ramp(0x4b6fb0, 0x35568f, 0x294370, 0x1f3355, 0x16243d), plum = Ramp(0xb06fc4, 0x8d4f9e, 0x6d3b80, 0x522c61, 0x3a1e46), sage = Ramp(0xb9cbbf, 0x9fb4a6, 0x7d9486, 0x617769, 0x48594f), gild = Ramp(0xffe07a, 0xf2b92c, 0xc99427, 0xa2761f, 0x775616), glow = Ramp(0xfff3b8, 0xffe07a, 0xf5c04a, 0xd99a30, 0xb0761c), chalk = Ramp(0xffffff, 0xf4f1ea, 0xd8d6d4, 0xb0b0b4, 0x86878e)

    /// The frame around a door between two rooms, with its name on top.
    static func doorway(_ d: Doorway) -> Furniture {
        Furniture(x: d.at.x + (d.room == .hall ? 2.4 : 0), y: d.at.y, yaw: d.across ? 0 : 90, half: d.across ? V2(4, d.half) : V2(d.half, 4), shadow: 0, solid: false) { b, r in
            r = [d.room == .hall ? plum : d.room == .figures ? deep : sage, gild, chalk, glow]
            let W = d.half / View3D.floor + 1.6, H = (d.room == .hall ? 58 : 46) * View3D.up
            for y in [W, -W] { b.part = y > 0 ? 1 : 2; b.box(V3(0, y, H / 2), V3(4.6, 1.8, H / 2), I, 0); b.part = 3; b.box(V3(0, y, 1.6), V3(5.2, 2.4, 1.6), I, 1) }
            b.part = 4; b.box(V3(0, 0, H + 1), V3(5, W + 3, 1.6), I, 0)
            let lines = d.sign.split(separator: " ").map(String.init), wide = lines.map { Bitmap.glyphs($0, big: false).w }.max() ?? 0, tall = 6.2 * Float(lines.count) - (lines.count > 1 ? 1 : 0), half = max(W + 3, Float(wide) / 2 * View3D.floor + 3.4)
            b.part = 5; b.box(V3(0, 0, H + 2.8 + tall), V3(1.4, half, tall), I, d.room == .office ? 2 : 0)
            b.part = 6; for z in [H + 2.8, H + 2.8 + tall * 2] { b.box(V3(0.4, 0, z), V3(1.6, half + 0.6, 0.7), I, 1) }
            let two: Float = lines.count > 1 ? 1 : 0
            for (k, s) in lines.enumerated() { b.sign(s, x: 2.2, y: two * 1.6 - Float(Bitmap.glyphs(s, big: false).w) / 2 * View3D.floor, z: H + 1.6 - two * 2.2 + tall * 2 - Float(k) * 9.6, d.room == .office ? 0x23385f : 0xffffff) }
        }
    }

    /// A round table with two steps, for figures to walk around.
    static func table(at p: V2, _ stars: Int) -> Furniture {
        Furniture(x: p.x, y: p.y, yaw: 90, half: V2(18, 12), shadow: 5) { b, r in
            r = [chalk, deep, gild, Ramp(0xf0604a, 0xd8432f, 0xaa3022, 0x82231a, 0x5f1812), glow]
            b.part = 1; b.box(V3(0, 0, 1.2), V3(16, 24.6, 1.2), I, 1)
            b.part = 2; b.box(V3(7.4, 0, 6), V3(8, 24, 4.6), I, 0); b.part = 3; b.box(V3(7.4, 0, 10.4), V3(8.6, 24.8, 0.7), I, 1); b.part = 4; b.box(V3(16, 0, 8.8), V3(0.4, 24.6, 0.6), I, 2)
            b.part = 5; b.box(V3(-7.6, 0, 9), V3(7.2, 24, 8), I, 0); b.part = 6; b.box(V3(-7.6, 0, 17.6), V3(7.8, 24.8, 0.7), I, 1); b.part = 7; b.box(V3(0.2, 0, 16), V3(0.4, 24.6, 0.6), I, 2)
            for y in stride(from: Float(-18), through: 18, by: 12) { b.part = 8; b.box(V3(15.8, y, 5.4), V3(0.3, 2.2, 1.2), I, 0, flat: 0.2); b.dot(V3(16.2, y, 5.4), V3(1, 0, 0), 2, 1, 0xd8432f, slack: 3) }
            if stars > 2 { b.part = 9; for y in stride(from: Float(-22), through: 22, by: 7.4) { b.ball(V3(16.2, y, 2.6), V3(repeating: 1.4), I, 4, flat: 0.6) } }
        }
    }
    /// Eight more figures: small ones in front, big ones behind.
    static let table: [(p: V3, kind: Int)] = {
        let front = [9, 5, 11, 7], back = [2, 10, 8, 0]
        let all = front.enumerated().map { (V3(7.4, 18 - 12 * Float($0.offset), 11.2), $0.element) } + back.enumerated().map { (V3(-7.6, 18 - 12 * Float($0.offset), 18.4), $0.element) }
        return (0..<8).map { let q = all[($0 * 3 + 1) % 8]; return (p: q.0, kind: q.1) }
    }()

    /// Taller than John, and very friendly.
    static func giant(at p: V2, gold: Bool) -> Furniture {
        Furniture(x: p.x, y: p.y, yaw: 60, half: V2(8, 8), shadow: 6) { b, r in
            r = Tint.ramps + [gild, glow]
            let body = gold ? r.count - 2 : T.steel, trim = gold ? T.red : T.blue, lamp = r.count - 1
            b.part = 1; b.limb(V3(0, 0, 0), V3(0, 0, 3), 11, 10.4, T.black); b.part = 2; b.limb(V3(0, 0, 3), V3(0, 0, 4), 10.4, 10.4, T.yellow)
            for sd in [Float(1), -1] {
                b.part = sd > 0 ? 3 : 4; b.box(V3(1, 5 * sd, 6.4), V3(4.8, 3.2, 2.4), I, trim); b.limb(V3(0, 5 * sd, 8), V3(0, 4.6 * sd, 24), 2.8, 3.4, body)
                b.part = sd > 0 ? 5 : 6; b.ball(V3(0, 11.4 * sd, 45), V3(4.2, 4, 4.2), I, trim)
                let hand = sd > 0 ? V3(5, 13, 64) : V3(4, -13, 27)
                b.limb(V3(0, 12 * sd, 43), (V3(0, 12 * sd, 43) + hand) / 2 + V3(0, 2 * sd, 0), 2.4, 2.6, body); b.limb((V3(0, 12 * sd, 43) + hand) / 2 + V3(0, 2 * sd, 0), hand, 2.6, 2.8, body)
                b.part = 7; b.ball(hand, V3(3.4, 3.4, 3.4), I, trim)
            }
            b.part = 8; b.box(V3(0, 0, 36), V3(6.4, 9.4, 11), I, body); b.part = 9; b.box(V3(6.2, 0, 40), V3(0.8, 6, 4.4), I, trim)
            b.part = 10; b.ball(V3(7, 0, 40), V3(1.4, 3, 3), I, lamp, flat: 0.7); b.part = 11; b.box(V3(6.4, 0, 30), V3(0.5, 5, 1.8), I, T.black); for y in [Float(-3), 0, 3] { b.dot(V3(7.2, y, 30), V3(1, 0, 0), 1, 2, [0xff5a46, 0xffd84a, 0x9ce07a][Int(y / 3) + 1], slack: 5) }
            b.part = 12; b.limb(V3(0, 0, 47), V3(0, 0, 50), 2.4, 2.4, T.black); b.part = 13; b.box(V3(0.4, 0, 56.4), V3(5.6, 6.8, 6), I, body)
            b.part = 14; b.box(V3(6, 0, 57.6), V3(0.6, 5.4, 2.4), I, T.black); for sd in [Float(1), -1] { b.dot(V3(7, 2.6 * sd, 57.8), V3(1, 0, 0), 2, 2, 0x7ff0e4, slack: 6) }; for y in -2...2 { b.dot(V3(6.6, Float(y) * 1.4, 52.8), V3(1, 0, 0), 1, 1, 0x23262e, slack: 6) }
            b.part = 15; for sd in [Float(1), -1] { b.limb(V3(0, 6.8 * sd, 57), V3(0, 9 * sd, 57), 2, 1.6, trim) }; b.limb(V3(0, 0, 62), V3(0, 0, 68), 0.7, 0.6, T.black); b.ball(V3(0, 0, 69), V3(repeating: 1.9), I, T.red)
        }
    }
}
