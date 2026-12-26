import simd

/// The event hall: the biggest room there is, behind the wall with the comics. Two high walls full of pictures, a stage, and things out of comics everywhere.
extension StoreScene {
    private static let tall: Float = 88, low: Float = 14

    func addHall() {
        let a = layout.space(.hall), e = -layout.pull, stars = rooms[.hall] ?? 1
        let gates = layout.openDoors.filter { $0.room == .hall }
        let far = self.far as (V3) -> UInt16
        let top = Ramp.abgr(0x4d5a79), rim = Ramp.abgr(0x353c49), edge = Ramp.abgr(0x404b65), sand = Ramp.abgr(0xe6d394), sun = Ramp.abgr(0xfbde9d), foot = Ramp.abgr(0xaaa499)
        for i in 0..<W * H {
            let q = ray(i)
            var best: (UInt32, UInt16)?
            func lay(_ c: UInt32, _ p: V3) { let v = far(p); if v + 1 >= best?.1 ?? 0 { best = (c, v) } }
            // the wall to the store, and the doors in it
            let w = onX(q, e), here = depth0[i] > 0
            if here {
                let p = world(i, depth0[i]), out = gates.contains { p.x < e + 1.4 && p.x > e - 7 && w.y > $0.at.y - $0.half && w.y < $0.at.y + $0.half && w.z > -0.5 && w.z < 58 }
                if out { for g in gates { let j = onY(q, g.at.y - g.half); if j.x < e, j.x > e - 6, j.z > 0, j.z < 58 { lay(Ramp.abgr(0x6d3b80), j) } } }
                else { best = (color0[i], depth0[i]) }
            }
            let f = onTop(q, 0)
            if f.x > a.lo.x, f.x < a.hi.x, f.y > a.lo.y, f.y < a.hi.y {
                // it is darker along the walls
                let near = min(f.x - a.lo.x, f.y - a.lo.y), c = Ramp.abgr(planks(f.x - a.lo.x, f.y - a.lo.y, stars))
                lay(near < 4 ? Self.shade(c, 0.8) : near < 9 ? Self.shade(c, 0.9) : c, f)
            } else if f.x >= a.hi.x - 0.5, f.x < e + 2, gates.contains(where: { f.y > $0.at.y - $0.half && f.y < $0.at.y + $0.half }) { lay(Ramp.abgr(0x7c5233), f) }
            // the two high walls
            let l = onX(q, a.lo.x), b = onY(q, a.lo.y)
            if l.y > a.lo.y, l.y < a.hi.y + 6, l.z > 0, l.z < Self.tall { lay(Self.left[l.y, l.z], l) }
            if b.x > a.lo.x, b.x < a.hi.x, b.z > 0, b.z < Self.tall { lay(Self.back[a.hi.x - a.lo.x - (b.x - a.lo.x), b.z], b) }
            let t = onTop(q, Self.tall)
            if t.x > a.lo.x - 6, t.x < a.hi.x + 1, t.y > a.lo.y - 6, t.y < a.hi.y + 6, t.x < a.lo.x || t.y < a.lo.y { lay(t.x < a.lo.x - 5 || t.y < a.lo.y - 5 || t.y > a.hi.y + 5 ? rim : top, t) }
            // the low wall in front, and the outside of the house
            let s = onTop(q, Self.low)
            if s.x > a.lo.x, s.x < a.hi.x + 6, s.y > a.hi.y, s.y < a.hi.y + 6 { lay(s.y < a.hi.y + 1 || s.y > a.hi.y + 5 ? rim : top, s) }
            let o = onY(q, a.hi.y + 6)
            if o.x > a.lo.x - 6, o.x < a.hi.x + 6, o.z > -7, o.z < (o.x < a.lo.x ? Self.tall : Self.low) {
                let h = o.x < a.lo.x ? Self.tall : Self.low
                lay(o.z < 0 ? Ramp.abgr((i % W + i / W) % 2 == 0 ? 0x95846f : 0x847563) : o.z > h - 1 ? edge : o.z > h - 2.4 ? sun : o.z < 3 ? foot : sand, o)
            }
            if let best { color0[i] = best.0; depth0[i] = best.1; if !here { glass0[i] = 0 } } else if here { color0[i] = 0; depth0[i] = 0; glass0[i] = 0 }
        }
    }
    /// Dark wood, a floor of lights to dance on, and the shield of some hero.
    private func planks(_ x: Float, _ y: Float, _ stars: Int) -> UInt32 {
        func noise(_ i: Int, _ j: Int) -> Int { abs((i &* 73856093) ^ (j &* 19349663)) % 97 }
        let r = simd_length(V2(x - 66, y - 78)) * 0.8
        if stars < 2, r < 22 {
            let a = atan2(x - 66, 78 - y), k = (a / (2 * .pi) * 5 + 5).truncatingRemainder(dividingBy: 1), u = abs(k - 0.5) * 2          // a star with five points
            if r < 10.5 { return r < 4.1 + 6.4 * max(0, u * 1.9 - 0.9) ? 0xfff6da : 0x2468b4 }
            return r < 14 ? 0xcf3f33 : r < 18 ? 0xfdefcf : r < 21 ? 0xcf3f33 : 0x5c2416
        }
        let u = x - 36, v = y - 52
        if stars > 1, u > -1, v > -1, u < 61, v < 49 {
            if u.truncatingRemainder(dividingBy: 12) < 1 || v.truncatingRemainder(dividingBy: 12) < 1 || u < 0 || v < 0 { return 0x3a2f4a }
            return [0xec6f9a, 0x4fb0e0, 0xffd84a, 0x63c47a, 0xf27e2c, 0x9a74d8][(Int(u / 12) * 2 + Int(v / 12) * 3) % 6]
        }
        let row = Int((y / 7).rounded(.down)), long = x + Float(noise(row, 3) % 40)
        return y - Float(row) * 7 < 1 || long.truncatingRemainder(dividingBy: 40) < 1 ? 0x7c5233 : [0x9c6b45, 0x94633f, 0xa3714a, 0x8f5f3b][noise(row, Int(long / 40)) % 4]
    }

    // ------------------------------------------------------------------ the pictures on the walls
    /// A painted wall. The first number counts from its right end, the way somebody inside sees it.
    struct Mural {
        var b: Bitmap
        let k: Float
        subscript(_ fromRight: Float, _ z: Float) -> UInt32 {
            let x = max(0, min(b.w - 1, b.w - 1 - Int(fromRight))), y = max(0, min(b.h - 1, b.h - 1 - Int(z))), c = b.px[y * b.w + x]
            return k == 1 ? c : StoreScene.shade(c, k)
        }
        init(_ w: Int, light: Float) {
            k = light; b = Bitmap(w, 88, ax: 0, ay: 0)
            b.fill(0, 0, w, 88, 0x46377a)
            for y in 0..<88 { for x in 0..<w where y > 46 && (x + (y / 4 % 2) * 2) % 4 < min(3, (y - 38) / 13) && y % 4 < min(3, (y - 38) / 13) { b.px[y * w + x] = Ramp.abgr(0x5b4a99) } }          // dots, like in old print
            b.fill(0, 82, w, 6, 0x2b2150); b.fill(0, 81, w, 1, 0x6d5bb0)
            for x in stride(from: 5, to: w, by: 9) { b.fill(x - 1, 2, 3, 3, 0xc98b2a); b.fill(x, 2, 1, 2, 0xfff3b8) }
        }
        mutating func oval(_ x: Int, _ y: Int, _ rx: Float, _ ry: Float, _ c: UInt32) {
            for v in -Int(ry) - 1...Int(ry) + 1 { for u in -Int(rx) - 1...Int(rx) + 1 where pow(Float(u) / rx, 2) + pow(Float(v) / ry, 2) <= 1 { b.fill(x + u, y + v, 1, 1, c) } }
        }
        mutating func burst(_ x: Int, _ y: Int, _ r: Float, _ points: Float, _ c: UInt32) {
            for v in -Int(r)...Int(r) { for u in -Int(r)...Int(r) {
                let a = atan2(Float(v), Float(u)) / (2 * .pi) * points + points, t = abs(a.truncatingRemainder(dividingBy: 1) - 0.5) * 2
                if simd_length(V2(Float(u), Float(v) * 1.25)) < r * (0.62 + 0.38 * t) { b.fill(x + u, y + v, 1, 1, c) }
            } }
        }
        mutating func text(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, big: Bool, shade: UInt32? = nil) {
            let g = Bitmap.glyphs(s, big: big)
            for (dx, dy, q) in [(1, 1, shade), (0, 0, c)] as [(Int, Int, UInt32?)] { if let q { for (j, r) in g.rows.enumerated() { for (i, on) in r.enumerated() where on { b.fill(x - g.w / 2 + i + dx, y + j + dy, 1, 1, q) } } } }
        }
        /// A giant comic in a frame.
        mutating func cover(_ k: Int, _ x: Int, _ y: Int) {
            let sky: [UInt32] = [0x2f7fd0, 0xf2b92c, 0x1f2547, 0xd8432f, 0x2bafa4], w = 34, h = 50
            b.fill(x + 2, y + 2, w, h, 0x2b2150); b.fill(x, y, w, h, 0x23262e); b.fill(x + 2, y + 2, w - 4, h - 4, 0xfffdf6); b.fill(x + 3, y + 3, w - 6, h - 6, sky[k])
            let m = x + w / 2
            switch k {
            case 0:                                                    // somebody flies over the town
                for (i, t) in [9, 14, 7, 12, 10, 15, 8].enumerated() { b.fill(x + 3 + i * 4, y + h - 3 - t, 4, t, i % 2 == 0 ? 0x1c3f7a : 0x24508f); b.fill(x + 4 + i * 4, y + h - 1 - t, 1, 1, 0xffe14a) }
                for i in 0..<13 { b.fill(m - 11 + i, y + 29 - i / 2, 9, 4, 0xd8432f) }
                b.fill(m - 3, y + 22, 9, 6, 0xffd84a); b.fill(m + 3, y + 17, 6, 6, 0xf2c9a0); b.fill(m + 3, y + 16, 6, 2, 0x3a2418); b.fill(m + 8, y + 13, 3, 10, 0xffd84a); b.fill(m + 8, y + 10, 4, 4, 0xf2c9a0)
            case 1:                                                    // a robot looks out of the page
                b.fill(m - 10, y + 18, 20, 18, 0x8d9aa8); b.fill(m - 10, y + 18, 20, 2, 0xb8c4d0); b.fill(m - 8, y + 23, 16, 6, 0x23262e); b.fill(m - 6, y + 24, 4, 4, 0x7ff0e4); b.fill(m + 2, y + 24, 4, 4, 0x7ff0e4)
                for i in 0..<5 { b.fill(m - 7 + i * 3, y + 32, 2, 3, 0x23262e) }; b.fill(m - 1, y + 13, 2, 5, 0x49525d); oval(m, y + 13, 2, 2, 0xd8432f); b.fill(m - 13, y + 38, 26, 9, 0x697583); b.fill(m - 3, y + 40, 6, 4, 0xd8432f)
            case 2:                                                    // a bat in front of the moon
                oval(m, y + 26, 11, 11, 0xffe9a0); oval(m + 4, y + 22, 2, 2, 0xe0c470); oval(m - 5, y + 31, 2.4, 2, 0xe0c470)
                for i in 0..<12 { let d = [5, 6, 7, 6, 5, 6, 6, 5, 4, 3, 2, 1][i]; b.fill(m + i, y + 24 - i / 4, 1, d, 0x14182c); b.fill(m - 1 - i, y + 24 - i / 4, 1, d, 0x14182c) }
                b.fill(m - 2, y + 21, 1, 3, 0x14182c); b.fill(m + 1, y + 21, 1, 3, 0x14182c); for i in 0..<4 { b.fill(x + 3 + i * 7, y + h - 9 + i % 2 * 2, 7, 6, 0x0f1326) }
            case 3:                                                    // a mask, and lightning
                for i in 0..<9 { b.fill(m + 4 - i, y + 13 + i, 4, 1, 0xffe14a); b.fill(m + 6 - i, y + 22 + i, 4, 1, 0xffe14a); b.fill(m + 2 - i, y + 31 + i, 3, 1, 0xffe14a) }
                oval(m, y + 27, 9, 6, 0x23262e); oval(m - 4, y + 27, 2.6, 2, 0xfffdf6); oval(m + 4, y + 27, 2.6, 2, 0xfffdf6)
            default:                                                   // a planet with a ring
                oval(m, y + 27, 9, 9, 0xf27e2c); oval(m - 2, y + 25, 6, 5, 0xf9b356); for i in -14...14 { b.fill(m + i, y + 28 - i / 4, 1, 2, 0xfff3b8) }; for (i, j) in [(5, 14), (26, 17), (8, 40), (25, 41), (14, 13)] { b.fill(x + i, y + j, 1, 1, 0xfffdf6) }
            }
            b.fill(x + 3, y + 3, w - 6, 8, 0xfffdf6); text(["SKY", "BOLT", "NIGHT", "ZAP", "ORBIT"][k], m, y + 3, [0xd8432f, 0x23385f, 0x57427c, 0xd8432f, 0x186761][k], big: false)
        }
    }
    /// Five covers, taller than anybody who looks at them.
    private static let left: Mural = {
        var m = Mural(216, light: 1)
        for k in 0..<5 { m.cover(k, 6 + k * 42, 18) }
        return m
    }()
    private static let back: Mural = {
        var m = Mural(192, light: 0.86)
        m.b.fill(17, 8, 98, 21, 0x23262e); m.b.fill(18, 9, 96, 19, 0xd8432f); m.text("COMIC HALL", 66, 11, 0xffe9a0, big: true, shade: 0x7a1f14)
        m.burst(136, 31, 26, 13, 0x23262e); m.burst(136, 31, 24, 13, 0xffd84a); m.burst(136, 31, 18, 13, 0xd8432f); m.text("POW!", 135, 24, 0xfffdf6, big: true, shade: 0x5c1812)
        return m
    }()
}

/// What stands around in the hall. More of it comes with every star.
extension Layout {
    static let exhibits: [(kind: Int, at: V2, star: Int)] = [(1, V2(13, 58), 1), (0, V2(13, 98), 1), (2, V2(13, 140), 1), (3, V2(34, 202), 1), (5, V2(14, 180), 2), (7, V2(46, 164), 2), (4, V2(64, 204), 2), (4, V2(86, 204), 2), (6, V2(126, 78), 3), (8, V2(110, 204), 3)]
    func exhibits(_ stars: Int) -> [(kind: Int, area: Area)] {
        guard has(.hall) else { return [] }
        let lo = space(.hall).lo
        return Self.exhibits.filter { $0.star <= stars }.map { let p = lo + $0.at; return ($0.kind, Area(p - V2(8, 8), p + V2(8, 8))) }
    }
}
extension Furniture {
    private static let I = matrix_identity_float3x3
    private typealias T = Tint

    static func exhibit(_ kind: Int, at p: V2) -> Furniture {
        if let s = [1: Style.space, 7: .retro, 8: .con][kind] { return mascot(s, at: p) }
        return Furniture(x: p.x, y: p.y, yaw: kind == 3 ? 60 : 45, half: V2(8, 8), shadow: 5) { b, r in
            r = Tint.ramps + [Ramp(0xffe99a, 0xf5c542, 0xcf982a, 0xa3741c, 0x775413), Ramp(0xe4f6ff, 0xbfe4f7, 0x9acbe4, 0x7fb0cc, 0x5f8dab)]
            let gold = T.tan + 1, pane = T.tan + 2
            switch kind {
            case 0:                                                    // the first hero of them all, in gold
                b.box(V3(0, 0, 5), V3(10, 10, 5), I, T.steel); b.part = 2; b.box(V3(0, 0, 10.8), V3(8.6, 8.6, 1), I, T.white); b.part = 3; b.box(V3(10.2, 0, 5.4), V3(0.3, 6.4, 2.4), I, gold)
                b.part = 4; for sd in [Float(1), -1] { b.limb(V3(0, 3.4 * sd, 12), V3(0, 2.8 * sd, 27), 2.4, 3, gold) }
                b.part = 5; b.limb(V3(-2.6, 0, 41), V3(-6.4, 0, 16), 5, 8.6, gold, side: V3(0, 1, 0), wide: 1.2, thin: 0.3, light: -0.2)
                b.part = 6; b.limb(V3(0, 0, 27), V3(0, 0, 41), 3.8, 6.4, gold); b.part = 7; b.ball(V3(0.6, 0, 48.6), V3(4.2, 4.2, 4.8), I, gold)
                b.part = 8; b.limb(V3(0, 7, 40), V3(2, 10, 50), 2.3, 2.2, gold); b.limb(V3(2, 10, 50), V3(3, 9, 61), 2.2, 2.4, gold); b.part = 9; b.limb(V3(0, -7, 40), V3(-1, -11, 33), 2.3, 2.2, gold); b.limb(V3(-1, -11, 33), V3(2.4, -5.4, 28), 2.2, 2.4, gold)
                b.dot(V3(6.2, 0, 37), V3(1, 0, 0), 3, 3, 0xd8432f, slack: 6); for sd in [Float(1), -1] { b.dot(V3(5, 1.7 * sd, 49), V3(1, 0, 0), 1, 1, 0x745313, slack: 5) }
            case 2:                                                    // where heroes change their clothes
                b.box(V3(0, 0, 1.4), V3(9.6, 9.6, 1.4), I, T.black); b.part = 2; b.box(V3(0, 0, 27), V3(8.6, 8.6, 24.6), I, T.red); b.part = 3; b.box(V3(0, 0, 53), V3(9.8, 9.8, 3.4), I, T.red); b.part = 4; b.box(V3(0, 0, 57.4), V3(7, 7, 1.2), I, T.red)
                for (k, c) in [V3(8.7, 0, 29), V3(0, 8.7, 29)].enumerated() { let q = k == 0; b.part = UInt8(5 + k); b.box(c, q ? V3(0.4, 6.2, 18) : V3(6.2, 0.4, 18), I, pane); b.part = UInt8(7 + k); for z in [Float(17), 26, 35] { b.box(V3(c.x, c.y, z + 1), q ? V3(0.8, 6.4, 0.6) : V3(6.4, 0.8, 0.6), I, T.red) }; b.box(c, q ? V3(0.8, 0.6, 18) : V3(0.6, 0.8, 18), I, T.red) }
                b.part = 10; b.box(V3(10, 0, 53), V3(0.3, 8, 2), I, T.white); b.part = 11; b.box(V3(0, 10, 53), V3(8, 0.3, 2), I, T.white); for y in -2...2 { b.dot(V3(10.6, Float(y) * 2.6, 53), V3(1, 0, 0), 1, 2, 0xaa3022, slack: 4) }
                b.part = 12; b.limb(V3(9.6, 5, 0.6), V3(9.8, 9.6, 6), 3, 0.6, T.blue)          // somebody was in a hurry
            case 3:                                                    // a comic as big as a door
                for sd in [Float(1), -1] {
                    let t = rotZ(0.42 * sd)
                    b.part = sd > 0 ? 1 : 2; b.box(t * V3(0, 10.4 * sd, 0) + V3(-1, 0, 17), V3(0.9, 10.4, 16), t, T.red); b.part = sd > 0 ? 3 : 4; b.box(t * V3(1.3, 9.8 * sd, 0) + V3(-1, 0, 17), V3(0.6, 9.4, 15), t, T.white)
                    let ink: [UInt32] = sd > 0 ? [0x4fb0e0, 0xf2b92c, 0xd8432f, 0x63b553] : [0xec6f9a, 0x2bafa4, 0x8f64c8, 0xf27e2c]
                    for (k, c) in ink.enumerated() { let y = (k % 2 == 0 ? Float(5.4) : 14) * sd, z = Float(k < 2 ? 25 : 10); b.dot(t * V3(2.2, y, 0) + V3(-1, 0, z), t * V3(1, 0, 0), 5, 10, c, slack: 4); b.dot(t * V3(2.4, y, 0) + V3(-1, 0, z + 1), t * V3(1, 0, 0), 2, 3, 0xfffdf6, slack: 5) }
                }
            case 4:                                                    // a suit nobody may touch
                let c = p.x.truncatingRemainder(dividingBy: 4) > 2 ? T.purple : T.teal
                b.box(V3(0, 0, 4), V3(9, 9, 4), I, T.black); b.part = 2; b.box(V3(9.2, 0, 4), V3(0.3, 5, 1.6), I, gold)
                b.part = 3; for sd in [Float(1), -1] { b.limb(V3(0, 3 * sd, 8), V3(0, 2.6 * sd, 22), 2.2, 2.6, c); b.part = 4; b.limb(V3(0, 5.6 * sd, 33), V3(1, 8 * sd, 23), 2, 1.8, c) }
                b.part = 5; b.limb(V3(0, 0, 21), V3(0, 0, 34), 3.6, 5.6, c); b.part = 6; b.limb(V3(-2.4, 0, 34), V3(-4.6, 0, 11), 4.6, 7, T.yellow, side: V3(0, 1, 0), wide: 1.1, thin: 0.3); b.part = 7; b.ball(V3(0, 0, 40), V3(3.6, 3.6, 4.2), I, T.black); for sd in [Float(1), -1] { b.dot(V3(3.7, 1.5 * sd, 40.4), V3(1, 0, 0), 1, 1, 0xfffdf6, slack: 5) }; b.dot(V3(5.4, 0, 30), V3(1, 0, 0), 3, 3, 0xffdc62, slack: 5)
                b.part = 8; for (x, y) in [(8.6, 8.6), (8.6, -8.6), (-8.6, 8.6)] as [(Float, Float)] { b.limb(V3(x, y, 8), V3(x, y, 48), 0.6, 0.6, T.steel) }; b.part = 9; b.box(V3(0, 0, 48.6), V3(9.2, 9.2, 0.9), I, T.steel)
                for k in 0..<5 { b.dot(V3(9, 5 - Float(k) * 1.4, 14 + Float(k) * 2.4), V3(1, 0, 0), 1, 2, 0xe8f7ff, slack: 9) }
            case 5:                                                    // it ate three cities, and it is very soft
                b.ball(V3(-1, 0, 16), V3(8.6, 9, 14), I, T.green); b.part = 2; b.ball(V3(3, 0, 14), V3(6.6, 6.4, 11), I, T.yellow, flat: 0.2); b.part = 3; b.ball(V3(2, 0, 34), V3(7, 6.6, 6.4), I, T.green); b.part = 4; b.ball(V3(7.6, 0, 32), V3(4.6, 5, 3.4), I, T.green)
                b.part = 5; for sd in [Float(1), -1] { b.ball(V3(4, 6.4 * sd, 3), V3(5, 4, 3), I, T.green); b.limb(V3(2, 8 * sd, 24), V3(8, 9.6 * sd, 22), 2.4, 1.8, T.green); b.part = 6; b.ball(V3(5.4, 3.8 * sd, 38.4), V3(1.8, 1.9, 2.2), I, T.white); b.dot(V3(7.4, 4 * sd, 38.6), V3(1, 0, 0), 1, 2, 0x23262e, slack: 5) }
                b.part = 7; for k in 0..<4 { let z = 40 - Float(k) * 8; b.limb(V3(-5 - Float(k) * 1.2, 0, z), V3(-10 - Float(k), 0, z + 4), 2.4, 0.4, T.orange) }; b.limb(V3(-7, 0, 5), V3(-14, -5, 2), 4, 1, T.green); for y in -2...2 { b.dot(V3(12, Float(y) * 1.6, 30.6), V3(1, 0, 0), 1, 1, 0xfffdf6, slack: 5) }
            default:                                                   // the light in the sky when somebody needs help
                b.limb(V3(0, 0, 0), V3(0, 0, 2.4), 9, 8.4, T.black); b.part = 2; for sd in [Float(1), -1] { b.box(V3(0, 10 * sd, 16), V3(1.6, 1, 12), I, T.steel) }
                let u = simd_normalize(V3(1, 0, 0.5)); b.part = 3; b.limb(V3(0, 0, 22) - u * 9, V3(0, 0, 22) + u * 6, 6, 9.4, T.steel); b.part = 4; b.limb(V3(0, 0, 22) + u * 6, V3(0, 0, 22) + u * 7.4, 9.6, 9.6, T.black); b.part = 5; b.limb(V3(0, 0, 22) + u * 7.4, V3(0, 0, 22) + u * 7.8, 8.4, 8.4, gold, light: 0.6)
                for (y, h) in [(0, 5), (-2, 3), (2, 3), (-4, 1), (4, 1)] as [(Int, Int)] { b.dot(V3(0, 0, 22) + u * 8.2 + V3(0, Float(y), 0), u, 2, h, 0x23262e, slack: 5) }
            }
        }
    }
}
