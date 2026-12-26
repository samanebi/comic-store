import simd

/// Moves walls, the comic shelf and the checkout inside the painted store.
/// Every pixel knows its place in the room, so things can be lifted out, the gap is filled with floor and wall from next to it, and they are put down somewhere else.
extension StoreScene {
    private static let dark: Set<UInt32> = [Ramp.abgr(0x326685), Ramp.abgr(0x316685), Ramp.abgr(0x336685)]
    private struct Lump { var at: [Int] = [], color: [UInt32] = [], depth: [UInt16] = [] }

    // ------------------------------------------------------------------ looking through a pixel
    func ray(_ i: Int) -> V2 { V2(Float(i % W + d.c0) + 0.5, Float(i / W + d.r0) + 0.5) }
    var ox: Float { Float(d.ox) }
    var oy: Float { Float(d.oy) }
    var g: Float { Float(d.g) }
    /// Where the line of sight meets a flat top at height z, a wall at x or a wall at y.
    func onTop(_ q: V2, _ z: Float) -> V3 { let b = 2 * (q.y + g + z); return V3((q.x + b) / 2 - ox, (b - q.x) / 2 - oy, z) }
    func onX(_ q: V2, _ x: Float) -> V3 { let y = x + ox - oy - q.x; return V3(x, y, (x + ox + y + oy) / 2 - g - q.y) }
    func onY(_ q: V2, _ y: Float) -> V3 { let x = q.x + y + oy - ox; return V3(x, y, (x + ox + y + oy) / 2 - g - q.y) }
    func far(_ p: V3) -> UInt16 { UInt16(max(1, (p.x + p.y + p.z + ox + oy + g - 1.5).rounded())) }
    func index(_ p: V3) -> Int? {
        let c = Int(col(p.x, p.y).rounded(.down)), r = Int(row(p.x, p.y, p.z).rounded(.down))
        return c >= 0 && r >= 0 && c < W && r < H ? r * W + c : nil
    }
    /// The same pixel a step further along the floor. x + y has to be even.
    func shifted(_ i: Int, _ x: Int, _ y: Int) -> Int? {
        let c = i % W + x - y, r = i / W + (x + y) / 2
        return c >= 0 && r >= 0 && c < W && r < H ? r * W + c : nil
    }
    private func bare(_ i: Int) -> V3 { world(i, bareDepth[i]) }

    // ------------------------------------------------------------------ clean materials
    /// Boards run along x and are 8 units wide, so a jump of 8 in y stays on the pattern.
    func boards(_ i: Int, _ p: V3) -> UInt32 {
        var tries: [(Int, Int)] = []
        if p.x < 92 { tries += p.y < 212 ? [(30, 0)] : [(96, 0), (120, 0)] }
        if p.y < 40 { tries += p.x < 208 ? [(-104, 0)] : [(-160, 0)] }
        let dy = p.y < 40 ? 208 : p.y < 104 ? 176 : p.y < 168 ? 112 : p.y < 214 ? 48 : 0
        if p.x < 28, layout.back > 0 { let m = (p.y + 76).truncatingRemainder(dividingBy: 72), to = Int((212 + m - p.y).rounded()) / 8 * 8; tries = [(168, to), (160, to), (176, to)] }          // the clean boards in front of the door
        tries += p.x < 132 ? [(0, dy), (24, dy)] : p.x < 252 ? [(-40, dy), (-64, dy)] : [(-80, dy)]
        for (x, y) in tries { if let k = shifted(i, x, y), bareDepth[k] > 0 { let q = bare(k); if abs(q.z) < 0.8, q.x > 28, q.x < 216, q.y > 1, q.x < 61 || q.x > 135 || q.y < 83 || q.y > 186 { return bareColor[k] } } }
        return Ramp.abgr(0xd9ab7b)
    }
    /// Slabs are 26 units wide.
    func pavement(_ i: Int) -> UInt32 {
        for (x, y) in [(26, 0), (52, 0), (26, 26), (52, 26), (0, 26), (78, 0), (52, 52), (78, 26), (26, 52), (26, -26), (78, 52), (0, 52), (104, 0)] {
            if let k = shifted(i, x, y), bareDepth[k] > 0, abs(bare(k).z) < 0.8, bareColor[k] & 255 > 188, bare(k).x > 196 { return bareColor[k] }
        }
        return Ramp.abgr(0xd8d1c5)
    }
    func plaster(_ p: V3) -> UInt32 {                              // the wall behind the comic shelf
        let y = 13.5 + p.y.truncatingRemainder(dividingBy: 7)
        return index(V3(0, y, p.z)).map { bareColor[$0] } ?? Ramp.abgr(0xcfc7b8)
    }

    // ------------------------------------------------------------------ the work
    func remodel() {
        if layout.wall > 0 { pushWall(layout.wall * Int(Layout.square)) }
        if layout.back > 0 { pushShelfWall(layout.back * Int(Layout.square)) }
        let a = layout[.shelf], b = layout[.till]
        guard a != .zero || b != .zero else { return }
        let shelf = a == .zero ? nil : lift(isShelf), till = b == .zero ? nil : lift(isTill)
        if shelf != nil { clear(isShelf, V2(-1, 34), V2(31, 212), wall: 34...212, upTo: 96) }
        if till != nil { clear(isTill, V2(-1, 212), V2(94, 293), wall: 212...292, upTo: 15) }
        if var shelf {
            // the plant and the books hide a corner of it: every part of the shelf looks the same, so the next one helps out
            var has = Set(shelf.at)
            for i in 0..<W * H where bareDepth[i] > 0 && isTill(bare(i)) && !has.contains(i) {
                guard let k = shifted(i, 0, -40), isShelf(bare(k)), bare(k).z < 79, bare(k).y < 164 else { continue }
                has.insert(i); shelf.at.append(i); shelf.color.append(bareColor[k]); shelf.depth.append(bareDepth[k] + 40)
            }
            shadow(V2(9, 123) + a, V2(9, 81), 5)
            put(shelf, a)
        }
        if var till {
            finishCounter(&till)
            for (p, h) in [(V2(41, 238), V2(39, 11)), (V2(69, 262), V2(10, 25)), (V2(14, 272), V2(6, 6))] as [(V2, V2)] { shadow(p + b, h, 5) }
            put(till, b)
        }
    }
    private func isShelf(_ p: V3) -> Bool { p.x > 0.9 && p.x < 17.6 && p.y > 41.4 && p.y < 204.6 && p.z > 0.6 && p.z < 90 }
    private func isTill(_ p: V3) -> Bool { p.y > 224 && p.y < 289.6 && p.x < 81 && (p.x > 5 && p.z > 0.6 && p.z < 30.6 || p.x > 5 && p.z >= 30.6 && p.z < 43) }

    private func lift(_ mine: (V3) -> Bool) -> Lump {
        var l = Lump()
        for i in 0..<W * H where bareDepth[i] > 0 && mine(bare(i)) { l.at.append(i); l.color.append(bareColor[i]); l.depth.append(bareDepth[i]) }
        return l
    }
    /// Only what is not behind something else.
    private func put(_ l: Lump, _ by: V2) {
        let near = Int(by.x + by.y)
        for (n, i) in l.at.enumerated() {
            guard let k = shifted(i, Int(by.x), Int(by.y)) else { continue }
            let v = Int(l.depth[n]) + near
            if v + 1 >= Int(depth0[k]), v > 0 { color0[k] = l.color[n]; depth0[k] = UInt16(v); glass0[k] = 0 }
        }
    }
    private func clear(_ mine: (V3) -> Bool, _ lo: V2, _ hi: V2, wall: ClosedRange<Float>, upTo top: Float) {
        for i in 0..<W * H where bareDepth[i] > 0 {
            let p = bare(i), floor = p.z < 0.7 && p.x > lo.x && p.x < hi.x && p.y > lo.y && p.y < hi.y
            guard mine(p) || floor || (p.x < 1.7 && p.x > -0.5 && wall.contains(p.y) && p.z < top) else { continue }
            let q = ray(i), f = onTop(q, 0), e = -layout.pull
            if f.x >= e + 1, f.y > 0.5 { color0[i] = boards(i, f); depth0[i] = far(f) }
            else if case let w = onX(q, e), w.y > 0 { if w.z < 88 { color0[i] = plaster(w); depth0[i] = far(w) } }
            else { let w = onY(q, 0); if w.z > 0, w.z < 87 { color0[i] = blue(V3(w.x - e, 0, w.z)); depth0[i] = far(w) } }
            glass0[i] = 0
        }
    }

    // ------------------------------------------------------------------ the wall behind the comic shelf goes out, to the left
    private func pushShelfWall(_ by: Int) {
        let e = -Float(by), near = UInt16(by)
        func old(_ p: V3) -> Bool { p.x < 5 && p.y > 205 && p.y < 292 && p.z > 0.8 || p.x < 1.8 && p.y > 0.6 && p.y < 300 && p.z > 0.8 || p.x < 0.9 && p.y > 0.6 && p.y < 292 }
        var wall = Lump()
        for i in 0..<W * H where bareDepth[i] > 0 {
            let p = bare(i)
            if old(p), !isShelf(p), !isTill(p) { wall.at.append(i); wall.color.append(bareColor[i]); wall.depth.append(bareDepth[i]) }
        }
        for i in 0..<W * H {
            let c = i % W
            guard c < 408 + Self.pad else { continue }
            let there = bareDepth[i] > 0, p = there ? bare(i) : .zero, q = ray(i), f = onTop(q, 0)
            let gone = there && old(p), flat = there && abs(p.z) < 0.9
            var best: (UInt32, UInt16)?
            func lay(_ c: UInt32, _ p: V3) { let v = far(p); if v + 1 >= best?.1 ?? (there && !gone ? bareDepth[i] : 0) { best = (c, v) } }
            // the floor of the new part, and the old edge without its shadow
            if f.x > e + 0.5, f.x < (f.y > 34 && f.y < 292 ? 31 : 20), f.y > 0.5, f.y < 292, gone || flat || !there { best = (boards(i, f), far(f)) }
            // the street goes along with the house
            if f.y > 276, f.x < -8, f.x > e - 22, let k = shifted(i, 156, 0), bareDepth[k] > 156 {
                let r = bare(k)
                if r.y > 291, r.x < 156, r.z < 15 { let v = bareDepth[k] - 156; if v + 1 >= best?.1 ?? 0 { best = (bareColor[k], v) } }
            } else if f.y > 276, let k = shifted(i, 156, 0), bareDepth[k] > 156 {
                let r = bare(k)
                if r.y > 291, r.y < 301, r.x - 156 < 16, r.x - 156 > e, r.z > 0.8, r.z < 15, !there || gone || p.y < 301 { best = (bareColor[k], far(V3(r.x - 156, r.y, r.z))) }          // the low wall in front
                else if gone, r.y > 291 { lay(bareColor[k], V3(r.x - 156, r.y, r.z)) }
            }
            // the blue wall gets longer
            let w = onY(q, 0)
            if w.x > e, w.x < 27, w.z > 0, w.z <= 88, !there || gone || p.y < 0.9 && p.y > -0.9 || w.x < 0 { lay(blue(V3(w.x - e, 0, w.z)), w) }
            let t = onTop(q, 88)
            if t.x > e - 7, t.x < 1, t.y > -6, t.y < 0.5 { lay(Ramp.abgr(t.y < -5 ? 0x353c49 : 0x4d5a79), t) }
            if let best { color0[i] = best.0; depth0[i] = best.1; glass0[i] = 0 } else if gone { color0[i] = 0; depth0[i] = 0; glass0[i] = 0 }
        }
        // the wall itself with everything that hangs on it. Behind the shelf nobody has ever painted it.
        for i in 0..<W * H {
            let w = onX(ray(i), e)
            guard w.y > 0, w.y < 292, w.z > 0, w.z < 87.5 else { continue }
            let v = far(w)
            if v + 1 >= depth0[i] { color0[i] = plaster(w); depth0[i] = v; glass0[i] = 0 }
        }
        for (n, i) in wall.at.enumerated() {
            guard let k = shifted(i, -by, 0) else { continue }
            let v = wall.depth[n] - near
            if v + 2 >= depth0[k] { color0[k] = wall.color[n]; depth0[k] = v; glass0[k] = 0 }
        }
    }
    /// Blue paint of the wall with the doors: a little darker in the corner.
    func blue(_ p: V3) -> UInt32 {
        let x = p.x < 20 ? p.x + 0.5 : 14.5 + (p.x - 20).truncatingRemainder(dividingBy: 6)
        return index(V3(x, 0, p.z)).map { bareColor[$0] } ?? Ramp.abgr(0x3a769b)
    }

    // ------------------------------------------------------------------ paint and carpet
    /// Gives the store the colours of a theme day.
    func paint(_ s: Style) {
        guard s != .home else { return }
        let l = s.colors, blue = V3(58, 119, 155), carpet = Self.carpet, new = l.rug.map(Ramp.abgr)
        func rgb(_ c: UInt32) -> V3 { V3(Float(c & 255), Float(c >> 8 & 255), Float(c >> 16 & 255)) }
        func pack(_ v: V3) -> UInt32 { let q = simd_clamp(v, .zero, V3(repeating: 255)); return UInt32(q.x) | UInt32(q.y) << 8 | UInt32(q.z) << 16 | 0xff000000 }
        let wall = rgb(Ramp.abgr(l.wall)), left = rgb(Ramp.abgr(l.plaster)) / 218
        for i in 0..<W * H where depth0[i] > 0 {
            let p = world(i, depth0[i]), c = rgb(color0[i])
            if abs(p.y) < 1, p.z > 1, p.z < 87.5, p.x > -layout.pull - 1, p.x < layout.edge + 1 {
                let k = simd_dot(c, blue) / simd_dot(blue, blue)
                if k > 0.7, k < 1.25, simd_length(c - blue * k) < 16 { color0[i] = pack(wall * k) }
            } else if p.x < 1 - layout.pull, p.x > -1 - layout.pull, p.y > 0, p.z > 5, p.z < 87.5 {
                if min(c.x, c.y, c.z) > 160, max(c.x, c.y, c.z) - min(c.x, c.y, c.z) < 40 { color0[i] = pack(c * left) }
            } else if abs(p.z) < 1, p.x > 61, p.x < 135, p.y > 83, p.y < 186 {
                var best = (30.0 as Float, 0)
                for (k, q) in carpet.enumerated() { let far = simd_length(c - q.0); if far < best.0 { best = (far, k) } }
                if best.0 < 30 { color0[i] = pack(rgb(new[carpet[best.1].1]) * (simd_length(c) / max(1, simd_length(carpet[best.1].0)))) }
            }
        }
    }
    private static let carpet: [(V3, Int)] = [(V3(39, 62, 102), 0), (V3(49, 78, 127), 0), (V3(242, 125, 46), 1), (V3(32, 157, 143), 2), (V3(37, 182, 166), 2), (V3(253, 239, 207), 3), (V3(237, 224, 194), 3), (V3(239, 179, 45), 4), (V3(115, 186, 216), 5), (V3(149, 218, 249), 5)]
    /// The low wall at the street hides the foot of the counter. It shows when the checkout moves back.
    private func finishCounter(_ l: inout Lump) {
        let has = Set(l.at)
        for i in 0..<W * H where !has.contains(i) {
            let q = ray(i), e = onY(q, 286), f = onX(q, 78)
            if e.x > 60, e.x < 78, e.z > 0, e.z < 8 { l.at.append(i); l.color.append(Ramp.abgr(e.z < 2 ? 0x8d877c : 0x123356)); l.depth.append(far(e)) }
            else if f.y > 260, f.y < 286, f.z > 0, f.z < 8 { l.at.append(i); l.color.append(Ramp.abgr(f.z < 2 ? 0xb9b3a7 : Int(f.y / 3) % 2 == 0 && f.z < 5 ? 0x5d96b2 : 0x1d558f)); l.depth.append(far(f)) }
        }
    }

    // ------------------------------------------------------------------ the window wall goes out
    private func pushWall(_ by: Int) {
        let push = Float(by), e = 180 + push, near = UInt16(by)
        func oldWall(_ p: V3) -> Bool { p.x > 179.6 && p.x < 188 && p.y > -0.6 && p.y < 204.6 && p.z < 17 && p.z > -0.1 }
        func machine(_ p: V3) -> Bool { p.x > 189 && p.x < 212 && p.y > 140 && p.y < 162 && p.z > 0.9 && p.z < 34 }
        func bucket(_ p: V3) -> Bool { p.x > 194 && p.x < 211 && p.y > 15 && p.y < 34 && p.z > 0.9 && p.z < 28 }
        func bench(_ p: V3) -> Bool { p.x > 188 && p.x < min(218, e + 8) && p.y > -2 && p.y < 9 && p.z > 0.9 }
        func pipe(_ p: V3) -> Bool { p.x > 187.4 && p.x < 190.5 && p.y > 174 && p.y < 181 && p.z > 0.9 && p.z < 16 }
        let moving = [lift(machine), lift(bucket)] + (by < 60 ? [lift(pipe)] : [])
        for i in 0..<W * H {
            let c = i % W
            guard c > 250 + Self.pad, c < 670 + Self.pad, bareDepth[i] > 0 || c > 540 + Self.pad else { continue }
            let there = bareDepth[i] > 0, p = there ? bare(i) : .zero, q = ray(i), f = onTop(q, 0)
            let gone = there && (oldWall(p) || (p.y > 197.2 && p.y < 206 && p.x > 179.6 && p.x < e + 0.3 && p.z < 14.8) || machine(p) || bucket(p) || pipe(p) || bench(p))
            let flat = there && p.z < 0.8 && p.z > -1
            var best: (UInt32, UInt16)?
            // 1. what lies on the ground
            if gone || flat {
                let inside = f.x < e + 3 && f.y > 0 && f.y < 212 && f.x > 106
                if inside, gone || f.x > 134.5 || f.y < 84 { best = (ground(i, f, push), far(f)) }
                else if gone { best = (f.y > 200 && f.x < 262 ? boards(i, f) : pavement(i), far(f)) }
                else if f.x > e, f.x < e + 20, f.y > 34, f.y < 198, let k = shifted(i, -by, 0), abs(bare(k).z) < 0.8, bare(k).x > 186 { best = (bareColor[k], far(f)) }      // the dark line along the foot of the wall
            }
            func lay(_ c: UInt32, _ p: V3) { let v = far(p); if v + 1 >= best?.1 ?? (there ? bareDepth[i] : 0) { best = (c, v) } }
            // 2. the back wall gets longer
            let w = onY(q, 0)
            if w.x >= 178.5, w.x <= e, w.z > 0, w.z <= 88 { lay(blue(w, e), w) }
            if there, w.x > 166, w.x < 178.5, abs(p.y) < 0.7, w.z > 0, w.z < 87, Self.dark.contains(bareColor[i]) { best = (index(V3(16.5, 0, w.z)).map { bareColor[$0] } ?? bareColor[i], bareDepth[i]) }          // no dark corner here any more
            let t = onTop(q, 88)
            if t.x > 172, t.x < e, t.y > -6, t.y < 0 { lay(Ramp.abgr(t.y < -5 || t.x > e - 0.6 ? 0x353c49 : 0x4d5a79), t) }
            let k = onX(q, e)
            if k.y > -6, k.y < 0, k.z > 0, k.z <= 88 { lay(Ramp.abgr(k.z > 87 ? 0x404b65 : 0xe4d398), k) }
            // 3. the window wall in its new place
            for s in [onTop(q, 14), onX(q, e + 6), onX(q, e + 7)] {
                guard s.y > -6, s.y < 204.4, s.z > -0.1, s.z <= 14, s.x > e - 0.1, s.x < e + 7.1 else { continue }
                if s.z == 14 ? s.x > e + 6 : s.x < e + 6.5 ? s.z < 5.9 : s.z > 5.9 { continue }
                if let c = wallStone(i, by, s) { lay(c, s) }
            }
            // the glass stands a little higher than the wall
            if let k = shifted(i, -by, 0), bareDepth[k] > 0, oldWall(bare(k)), bare(k).z > 13.9 || bare(k).y > 197 { let v = bareDepth[k] + near; if v + 1 >= best?.1 ?? (there ? bareDepth[i] : 0) { best = (bareColor[k], v) } }
            if let best { color0[i] = best.0; depth0[i] = best.1; glass0[i] = 0 }
        }
        for l in moving { put(l, V2(push, 0)) }
        shadow(V2(201 + push, 151), V2(6, 8), 5); shadow(V2(202 + push, 25), V2(5, 5), 4)
    }
    /// The floor of the bigger room. The light from the window moves along with it.
    private func ground(_ i: Int, _ f: V3, _ push: Float) -> UInt32 {
        let x = f.x - push
        if x > (f.y < 84 ? 107 : 134.5), let k = shifted(i, -Int(push), 0) { let p = bare(k); if abs(p.z) < 0.8, p.x < 180, p.y < 204 { return bareColor[k] } }
        let c = boards(i, f)
        guard x > 107, x < 135, f.y >= 84, f.y < 89 + 0.5 * (x - 107) else { return c }
        let r = min(255, (c & 255) * 295 >> 8), gg = min(255, (c >> 8 & 255) * 318 >> 8), b = min(255, (c >> 16 & 255) * 325 >> 8)
        return r | gg << 8 | b << 16 | 0xff000000
    }
    /// Blue paint: darker at the end, like in the other corner.
    private func blue(_ p: V3, _ e: Float) -> UInt32 {
        let left = e - p.x, x = left < 20 ? left + 0.5 : 14.5 + (left - 20).truncatingRemainder(dividingBy: 6)
        return index(V3(x, 0, p.z)).map { bareColor[$0] } ?? Ramp.abgr(0x3a769b)
    }
    private func wallStone(_ i: Int, _ by: Int, _ s: V3) -> UInt32? {
        func clean(_ k: Int?, _ z: Float) -> UInt32? { guard let k, bareDepth[k] > 0 else { return nil }; let p = bare(k); return p.x > 179.6 && p.x < 188 && abs(p.z - z) < 1.6 ? bareColor[k] : nil }
        if s.y > 10, let c = clean(shifted(i, -by, 0), s.z) { return c }
        let m = (s.y + 12).truncatingRemainder(dividingBy: 10), y = s.y < 70 || s.y > 136 ? (s.y > 150 && s.z < 13.5 ? 185 + m * 0.6 : 50 + m) : 98 + m
        return clean(index(V3(s.x - Float(by), y, s.z - 0.2)), s.z - 0.2) ?? Ramp.abgr(s.z > 13 ? 0x4d5a79 : s.z > 6 ? 0xfbde9d : 0xbab3a5)
    }
}
