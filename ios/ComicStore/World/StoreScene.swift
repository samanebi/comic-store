import CoreGraphics
import Foundation
import ImageIO
import simd

/// The store as pixels: colour, depth and glass for every store pixel, plus the parts that move or get built in.
/// World space: x runs along the back wall, y along the shelf wall, z is height. A pixel is column = x - y, row = (x + y) / 2 - z.
final class StoreScene {
    struct Data: Decodable {
        struct Part: Decodable { var at: [Int]; let y: Int }
        var w: Int, h: Int, c0: Int, r0: Int, ox: Int, oy: Int, g: Int, nx: Int, ny: Int
        var parts: [String: Part]
        let bays: [[Int]], grid: [String], light: [String]
    }
    let d: Data
    let W: Int, H: Int
    private(set) var color: [UInt32]
    private(set) var depth: [UInt16]
    private(set) var glass: [UInt16]
    private(set) var layout = Layout(), have: [Layout.Piece: Int] = [:], rooms: [Room: Int] = [:], style = Style.home           // where things stand, how many stars they have, and how the store is dressed
    private(set) var zone: [UInt8]            // what a tap on this pixel means (Spot number + 1)
    private(set) var glow: [UInt8]            // which spot lights up here
    private(set) var isFloor: [Bool], indoors: [Bool]
    private(set) var free: [Bool]             // walkable cells of 4 x 4 units
    let gridW: Int, gridH: Int
    /// Room at the left of the painting, for the wall behind the comic shelf when it moves out.
    /// The rooms in front of the store need more of it, and some below.
    static let pad = 200, above = 80, below = 56
    /// Far behind the shelf wall the numbers would get too small, so all of them are a little bigger.
    private static let lift = 256, wide = 344
    private static let rows = 26                           // more floor cells to the front, 4 units each
    private var gx: Int { d.ox + Self.wide }
    var color0: [UInt32], depth0: [UInt16], glass0: [UInt16]               // without doors and comics, with furniture
    let bareColor: [UInt32], bareDepth: [UInt16], bareGlass: [UInt16], bareFree: [Bool]                       // as it was painted
    private var sights: Layout?, seen: [Layout.Piece: Int] = [:]
    private(set) var middles: [(area: Layout.Area, tall: Float, spot: Spot)] = []           // the shelves people walk around
    private var stands: [(near: Layout.Area, on: Layout.Area, tall: Float, spot: Spot)] = []           // the new furniture, for fingers
    private var shell: (color: [UInt32], depth: [UInt16], glass: [UInt16], layout: Layout, style: Style)?          // walls, shelf and checkout where the plan wants them
    private let parts: [UInt32], partsD: [UInt8], partsW: Int
    private let light: [[Bool]]
    var dirty: (x0: Int, y0: Int, x1: Int, y1: Int)?

    init() {
        func url(_ n: String, _ e: String) -> URL { Bundle.main.url(forResource: n, withExtension: e) ?? URL(fileURLWithPath: "Resources/\(n).\(e)") }
        var q = try! JSONDecoder().decode(Data.self, from: Foundation.Data(contentsOf: url("scene", "json")))
        let old = q.w
        q.w += Self.pad; q.c0 -= Self.pad; q.h += Self.above + Self.below; q.r0 -= Self.above + Self.lift; q.g += Self.lift
        for k in q.parts.keys { q.parts[k]!.at[0] += Self.pad; q.parts[k]!.at[1] += Self.above }
        d = q; W = q.w; H = q.h
        func wider(_ p: [UInt32]) -> [UInt32] { var o = [UInt32](repeating: 0, count: Self.above * q.w); o.reserveCapacity(q.w * q.h); for y in 0..<q.h - Self.above - Self.below { o += .init(repeating: 0, count: Self.pad); o += p[y * old..<(y + 1) * old] }; o += .init(repeating: 0, count: Self.below * q.w); return o }
        let c = wider(Self.pixels(url("scene", "png")).0), dd = wider(Self.pixels(url("scene_d", "png")).0)
        color0 = c; depth0 = Self.depth(dd); glass0 = dd.map { Self.lifted(UInt16($0 >> 16 & 255) << 2) }
        let (p, pw, _) = Self.pixels(url("parts", "png")), (pd, _, _) = Self.pixels(url("parts_d", "png"))
        parts = p; partsW = pw
        partsD = pd.withUnsafeBufferPointer { q in q.withMemoryRebound(to: UInt8.self) { Array($0) } }
        gridW = d.grid[0].count + Self.wide / 4; gridH = d.grid.count + Self.rows
        free = d.grid.flatMap { [Bool](repeating: false, count: Self.wide / 4) + $0.map { $0 == "1" } } + [Bool](repeating: false, count: Self.rows * (d.grid[0].count + Self.wide / 4))
        light = d.light.map { $0.map { $0 == "1" } }
        bareColor = color0; bareDepth = depth0; bareGlass = glass0; bareFree = free
        color = color0; depth = depth0; glass = glass0
        zone = .init(repeating: 0, count: W * H); glow = zone; isFloor = .init(repeating: false, count: W * H); indoors = isFloor
        markAll()
    }

    /// Exact bytes, without colour management.
    static func pixels(_ u: URL) -> ([UInt32], Int, Int) {
        let s = CGImageSourceCreateWithURL(u as CFURL, nil)!, im = CGImageSourceCreateImageAtIndex(s, 0, nil)!
        var px = [UInt32](repeating: 0, count: im.width * im.height)
        let c = CGContext(data: &px, width: im.width, height: im.height, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: im.colorSpace?.model == .rgb ? im.colorSpace! : CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setBlendMode(.copy); c.interpolationQuality = .none
        c.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: im.height))
        return (px, im.width, im.height)
    }
    private static func depth(_ p: [UInt32]) -> [UInt16] { p.map { lifted(UInt16($0 & 255) << 2 + UInt16($0 >> 14 & 3)) } }
    private static func lifted(_ v: UInt16) -> UInt16 { v > 0 ? v + UInt16(lift) : 0 }

    // ------------------------------------------------------------------ geometry
    func col(_ x: Float, _ y: Float) -> Float { x + Float(d.ox) - y - Float(d.oy) - Float(d.c0) }
    func row(_ x: Float, _ y: Float, _ z: Float) -> Float { (x + Float(d.ox) + y + Float(d.oy)) / 2 - z - Float(d.g) - Float(d.r0) }
    func base(_ x: Float, _ y: Float) -> Float { x + y + Float(d.ox + d.oy + d.g) }
    func world(_ i: Int) -> V3 { world(i, depth[i]) }
    func world(_ i: Int, _ far: UInt16) -> V3 {
        let c = Float(i % W + d.c0) + 0.5, r = Float(i / W + d.r0) + 0.5, q = Float(far) + 1.5, s = 2 * (r + q) / 3
        return V3((s + c) / 2 - Float(d.ox), (s - c) / 2 - Float(d.oy), q - s - Float(d.g))
    }
    /// The floor point under a store pixel.
    func ground(col c: Float, row r: Float) -> V2 {
        let a = c + Float(d.c0), b = 2 * (r + Float(d.r0) + Float(d.g))
        return V2((a + b) / 2 - Float(d.ox), (b - a) / 2 - Float(d.oy))
    }
    /// Under the roof nobody has painted.
    func inside(_ p: V2) -> Bool {
        if layout.has(.hall), layout.space(.hall).grown(7).has(p) { return true }
        if p.y > 296 { return layout.built.contains { layout.space($0).grown(7).has(p) } }
        return p.x > -9 - layout.pull && p.y > -72 && p.x < 278 && (p.x < layout.edge + 3 || p.y > 203)
    }
    func sunny(_ x0: Float, _ y0: Float) -> Bool {
        var x = x0, y = y0
        if x < -6 - layout.pull, y < 230 { return false }
        if y > 294, layout.deep > 0 { if x < 270 { return false }; y = max(294, y - layout.deep) }
        if layout.wall > 0, y < 204, x > 107, x < layout.edge { x -= layout.push; if x < 107 { return false } }          // the light moves with the window
        let i = max(0, min(light[0].count - 1, Int((x + Float(d.ox)) / 4))), j = max(0, min(light.count - 1, Int((y + Float(d.oy)) / 4)))
        return light[j][i]
    }

    // ------------------------------------------------------------------ changes
    private func mark(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
        if let q = dirty { dirty = (min(q.x0, x0), min(q.y0, y0), max(q.x1, x1), max(q.y1, y1)) } else { dirty = (x0, y0, x1, y1) }
    }
    private func classify(_ i: Int) {
        guard depth[i] > 0 else { isFloor[i] = false; indoors[i] = false; zone[i] = 0; glow[i] = 0; return }
        let p = world(i)
        isFloor[i] = abs(p.z.rounded()) < 2; indoors[i] = inside(V2(p.x, p.y))
        (zone[i], glow[i]) = spot(at: p)
    }
    private func markAll() {
        for i in 0..<W * H { classify(i) }
        dirty = (0, 0, W, H)
    }

    /// Shows or hides one part of the drawing. `only`: one comic on the shelf.
    private func paste(_ name: String, _ on: Bool, only: Int? = nil) {
        let p = d.parts[name]!, by = name == "shelf" ? layout[.shelf] : .zero, x0 = p.at[0] + Int(by.x - by.y), y0 = p.at[1] + Int(by.x + by.y) / 2, w = p.at[2], h = p.at[3], near = Int(by.x + by.y)
        var bx0 = w, by0 = h, bx1 = 0, by1 = 0
        for y in 0..<h { for x in 0..<w {
            let i = (y + y0) * W + x + x0, j = (y + p.y) * partsW + x
            if let only, Int(partsD[j * 4 + 2]) != only + 1 { continue }
            let far = Int(partDepth(j)) + near, seen = on && (only == nil || far + 2 >= Int(depth0[i]))
            color[i] = seen ? parts[j] : color0[i]
            depth[i] = seen ? UInt16(max(1, far)) : depth0[i]
            if only == nil { glass[i] = on ? Self.lifted(UInt16(partsD[j * 4 + 2]) << 2) : glass0[i] }
            classify(i)
            bx0 = min(bx0, x); by0 = min(by0, y); bx1 = max(bx1, x + 1); by1 = max(by1, y + 1)
        } }
        if bx1 > bx0 { mark(x0 + bx0, y0 + by0, x0 + bx1, y0 + by1) }
    }
    private func partDepth(_ j: Int) -> UInt16 { Self.lifted(UInt16(partsD[j * 4]) << 2 + UInt16(partsD[j * 4 + 1] >> 6)) }

    private(set) var comics = [[Bool]](repeating: .init(repeating: false, count: 16), count: 4)
    func setComic(_ bay: Int, _ slot: Int, _ on: Bool) {
        guard comics[bay][slot] != on else { return }
        comics[bay][slot] = on
        paste("shelf", on, only: d.bays[bay][slot])
    }

    // ------------------------------------------------------------------ doors: the drawn steps melt into each other
    enum Door: CaseIterable { case front, inventory, stairs }
    private var open: [Door: Float] = [:], shown: [Door: Float] = [:]
    var wanted: [Door: Bool] = [:]
    func openness(_ q: Door) -> Float { (open[q] ?? 0) / 2 }
    func updateDoors(_ dt: Float) {
        for q in Door.allCases {
            let now = open[q] ?? 0, goal: Float = wanted[q] == true ? 2 : 0
            guard now != goal else { continue }
            let step = dt * 9.5
            open[q] = now < goal ? min(goal, now + step) : max(goal, now - step)
            drawDoor(q)
        }
    }
    private func drawDoor(_ q: Door) {
        let v = open[q] ?? 0, a = Int(v.rounded(.down)), f = v - Float(a), t = f * f * (3 - 2 * f), b = min(2, a + 1)
        let names = q == .front ? ["front1", "front2"] : ["inv1", "inv2"], shift = q == .stairs ? -92 : 0
        let p1 = d.parts[names[0]]!, p2 = d.parts[names[1]]!
        let x0 = min(p1.at[0], p2.at[0]), y0 = min(p1.at[1], p2.at[1]), x1 = max(p1.at[0] + p1.at[2], p2.at[0] + p2.at[2]), y1 = max(p1.at[1] + p1.at[3], p2.at[1] + p2.at[3])
        func near(_ a: UInt32, _ b: UInt32) -> Bool { [0, 8, 16].allSatisfy { abs(Int(a >> $0 & 255) - Int(b >> $0 & 255)) < 7 } }
        func sample(_ s: Int, _ x: Int, _ y: Int, _ i: Int) -> (UInt32, UInt16, UInt16) {
            if s > 0 {
                let p = s == 1 ? p1 : p2, u = x - p.at[0], w = y - p.at[1]
                if u >= 0, w >= 0, u < p.at[2], w < p.at[3] { let j = (w + p.y) * partsW + u
                    // the drawing has the old walls around the door in it: only the door itself counts
                    if layout.wall > 0, q == .front, near(parts[j], bareColor[i]), abs(Int(partDepth(j)) - Int(bareDepth[i])) < 5 { return (color0[i], depth0[i], glass0[i]) }
                    return (parts[j], partDepth(j), Self.lifted(UInt16(partsD[j * 4 + 2]) << 2)) }
            }
            return (color0[i], depth0[i], glass0[i])
        }
        for y in y0..<y1 { for x in x0..<x1 {
            let i = (y + shift / 2) * W + x + shift
            if q != .front {                                         // only the doorway itself, not the letters above it
                let k = y * W + x, c = Float(k % W + d.c0) + 0.5, r = Float(k / W + d.r0) + 0.5
                let wx = c + Float(d.oy - d.ox), wz = (wx + Float(d.ox + d.oy)) / 2 - r - Float(d.g)
                if wx < 118 || wx > 154 || wz > 61 || wz < -17 { continue }
            }
            let m = sample(a, x, y, i), n = sample(b, x, y, i)
            color[i] = t == 0 ? m.0 : Self.lerp(m.0, n.0, t)
            let near = t < 0.5 ? m : n
            depth[i] = near.1 == depth0[i] ? depth0[i] : UInt16(max(1, Int(near.1) + shift)); glass[i] = near.2
            classify(i)
        } }
        mark(x0 + shift, y0 + shift / 2, x1 + shift, y1 + shift / 2)
    }
    private static func lerp(_ a: UInt32, _ b: UInt32, _ t: Float) -> UInt32 {
        if a >> 24 == 0 || b >> 24 == 0 { return t < 0.5 ? a : b }
        let k = UInt32(t * 256), q = 256 - k
        return ((a & 0xff00ff) * q + (b & 0xff00ff) * k) >> 8 & 0xff00ff | ((a >> 8 & 0xff) * q + (b >> 8 & 0xff) * k) & 0xff00 | 0xff000000
    }

    // ------------------------------------------------------------------ furniture
    /// Rebuilds the store with this furniture in it.
    func furnish(_ items: [Furniture], _ plan: Layout = Layout(), have: [Layout.Piece: Int] = [:], rooms: [Room: Int] = [:], style: Style = .home) {
        let same = rooms == self.rooms && plan.built == layout.built && plan.order == layout.order && plan.doors == layout.doors
        layout = plan; self.have = have; self.rooms = rooms; self.style = style
        middles = have.keys.compactMap { Layout.Piece.islands.contains($0) ? (plan.area($0), 60, .island) : $0 == .table ? (plan.area($0), 44, .figures) : nil }
        stands = have.keys.filter(\.station).map { (plan.area($0).grown(4), plan.area($0).grown(1), $0.tall, Spot($0)!) }
        if !same || shell == nil || shell!.layout[.shelf] != plan[.shelf] || shell!.layout[.till] != plan[.till] || shell!.layout.wall != plan.wall || shell!.layout.back != plan.back || shell!.style != style {
            color0 = bareColor; depth0 = bareDepth; glass0 = bareGlass
            remodel()
            if plan.has(.hall) { addHall() }
            if plan.deep > 0 { addRooms() }
            if style != .home { paint(style); flags(style) }
            shell = (color0, depth0, glass0, plan, style)
        } else { color0 = shell!.color; depth0 = shell!.depth; glass0 = shell!.glass }
        free = floor(plan, items)
        for f in items { build(f) }
        let before = depth, still = same && sights == plan && seen == have
        sights = plan; seen = have
        color = color0; depth = depth0; glass = glass0
        for (b, row) in comics.enumerated() { for (k, on) in row.enumerated() where on { paste("shelf", true, only: d.bays[b][k]) } }
        for q in Door.allCases where (open[q] ?? 0) > 0 { drawDoor(q) }
        // what a finger means only changes where the picture got nearer or farther
        if still { for i in 0..<W * H where depth[i] != before[i] { classify(i) }; dirty = (0, 0, W, H) } else { markAll() }
    }
    /// The cells people can walk on with this plan.
    func floor(_ plan: Layout, _ items: [Furniture]) -> [Bool] {
        var out = bareFree
        let e = plan.edge, push = plan.wall * 3
        func was(_ i: Int, _ j: Int) -> Bool { i >= 0 && j >= 0 && i < gridW && j < gridH && bareFree[j * gridW + i] }
        // the empty room first
        for j in 0..<gridH { for i in 0..<gridW {
            let p = cellCenter(i, j)
            if plan.back > 0, p.x > 5 - plan.pull, p.x < 28, p.y > 5, p.y < 288 { out[j * gridW + i] = true; continue }
            guard p.x > 4, p.y > 4, p.y < 288 else { continue }
            if p.x < 90, p.y > 36 { out[j * gridW + i] = true }
            else if plan.wall > 0, p.y < 207 {
                if p.x < e - 7 { if p.x > 170 { out[j * gridW + i] = true } } else if p.x < e + 13 { out[j * gridW + i] = false } else if p.x < 296 { out[j * gridW + i] = was(i, j) && was(i - push, j) }
            }
        } }
        if plan.has(.hall) {
            let a = plan.space(.hall).grown(-5), gates = plan.openDoors.filter { $0.room == .hall }.map { Layout.Area(V2($0.at.x - 11, $0.at.y - $0.half + 5), V2($0.at.x + 12, $0.at.y + $0.half - 5)) }
            for j in 0..<gridH { for i in 0..<gridW { let p = cellCenter(i, j); if a.has(p) || gates.contains(where: { $0.has(p) }) { out[j * gridW + i] = true } } }
        }
        // the rooms in front of the store, and the street that made room for them
        if plan.deep > 0 {
            let far = Int(plan.deep) / 4, inner = plan.built.filter { $0 != .hall }.map { plan.space($0).grown(-5) }
            let gates = plan.openDoors.filter { $0.room != .hall }.map { d in d.across ? Layout.Area(V2(d.at.x - 10, d.at.y - d.half + 5), V2(d.at.x + 10, d.at.y + d.half - 5)) : Layout.Area(V2(d.at.x - d.half + 5, d.at.y - 11), V2(d.at.x + d.half - 5, d.at.y + 10)) }
            for j in 0..<gridH { for i in 0..<gridW {
                let p = cellCenter(i, j)
                guard p.y > 284 else { continue }
                if p.y > 304 + plan.deep { out[j * gridW + i] = was(i, j - far) }
                else if p.y > 290 { out[j * gridW + i] = p.x > 272 ? p.x > 276 && p.y > 304 || was(i, j) : inner.contains { $0.has(p) } }
                if gates.contains(where: { $0.has(p) }) { out[j * gridW + i] = true }
            } }
        }
        func block(_ a: Layout.Area, _ gap: Float = 5) {
            let (i0, j0) = cell(a.lo.x - gap, a.lo.y - gap), (i1, j1) = cell(a.hi.x + gap, a.hi.y + gap)
            guard i1 >= 0, j1 >= 0, i0 < gridW, j0 < gridH else { return }
            for j in max(0, j0)...min(gridH - 1, j1) { for i in max(0, i0)...min(gridW - 1, i1) { let p = cellCenter(i, j); if p.x > a.lo.x - gap, p.x < a.hi.x + gap, p.y > a.lo.y - gap, p.y < a.hi.y + gap { out[j * gridW + i] = false } } }
        }
        block(plan.area(.shelf), 4.5)
        // the checkout is not a box: a desk at the side, the counter and a stool
        let t = plan[.till], di = Int(t.x) / 4, dj = Int(t.y) / 4
        let (u0, v0) = cell(-6, 212), (u1, v1) = cell(92, 292)
        for j in v0...v1 { for i in u0...u1 where !was(i, j) {
            let p = cellCenter(i, j)
            if p.x > -2, p.x < 88, p.y > 216, p.y < 288, i + di >= 0, i + di < gridW, j + dj >= 0, j + dj < gridH { out[(j + dj) * gridW + i + di] = false }
        } }
        for f in items where f.solid { block(Layout.Area(V2(f.x, f.y) - f.half, V2(f.x, f.y) + f.half)) }
        return out
    }
    private func build(_ f: Furniture) {
        let cv = PixelCanvas(w: 180, h: 180, ax: 90, ay: 130)
        var b = Builder(yaw: rad(f.yaw))
        var ramps: [Ramp] = []
        f.shape(&b, &ramps)
        for p in b.prims { cv.draw(p) }
        cv.finish(ramps, dots: b.dots)
        let cc = Int(col(f.x, f.y).rounded()), rr = Int(row(f.x, f.y, f.z).rounded()), dz = base(f.x, f.y) + f.z
        if f.shadow > 0 { shadow(V2(f.x, f.y), f.half, f.shadow) }
        for y in 0..<cv.h { for x in 0..<cv.w {
            let j = y * cv.w + x, q = cv.color[j]
            guard q != 0 else { continue }
            let c = cc + x - cv.ax, r = rr + y - cv.ay, i = r * W + c
            guard c >= 0, r >= 0, c < W, r < H else { continue }
            let v = Float(cv.depth[j]) - 200 + dz
            guard v + 2 >= Float(depth0[i]) else { continue }
            color0[i] = q; depth0[i] = UInt16(max(1, v)); glass0[i] = 0
        } }
    }
    /// The light comes in from the street, so shadows fall to the back left.
    func shadow(_ at: V2, _ half: V2, _ wide: Float) {
        let cc = Int(col(at.x, at.y).rounded()), rr = Int(row(at.x, at.y, 0).rounded()), w = Int(half.x + half.y + wide) + 4, h = w / 2 + 2
        for y in -h..<h { for x in -w..<w {
            let c = cc + x, r = rr + y, i = r * W + c
            guard c >= 0, r >= 0, c < W, r < H, depth0[i] > 0 else { continue }
            let u = Float(y) + Float(x) / 2, v = Float(y) - Float(x) / 2
            let q = V2(abs(u + 2) - half.x, abs(v - 1) - half.y), e = simd_length(simd_max(q, .zero))
            if e < wide, abs(world(i, depth0[i]).z) < 2 { color0[i] = Self.shade(color0[i], e < wide * 0.45 ? 0.72 : 0.86) }
        } }
    }
    static func shade(_ c: UInt32, _ m: Float) -> UInt32 {
        let k = UInt32(m * 256)
        // In Swift >> binds tighter than *, so every product needs its own brackets.
        let r = ((c & 0xff) * k) >> 8, g = ((c >> 8 & 0xff) * k) >> 8, b = min(255, (((c >> 16 & 0xff) * k) >> 8) + UInt32((1 - m) * 24))
        return r | g << 8 | b << 16 | c & 0xff000000
    }

    // ------------------------------------------------------------------ floor cells
    func cell(_ x: Float, _ y: Float) -> (Int, Int) { (Int(((x + Float(gx) - 2) / 4).rounded()), Int(((y + Float(d.oy) - 2) / 4).rounded())) }
    func cellCenter(_ i: Int, _ j: Int) -> V2 { V2(Float(i * 4 + 2 - gx), Float(j * 4 + 2 - d.oy)) }
    func isFree(_ i: Int, _ j: Int) -> Bool { i >= 0 && j >= 0 && i < gridW && j < gridH && free[j * gridW + i] }
    /// The nearest place somebody can stand.
    func open(near p: V2, if ok: (V2) -> Bool = { _ in true }) -> V2 {
        let (i, j) = cell(p.x, p.y)
        for r in 0..<40 {
            var best: (Float, V2)?
            for a in -r...r { for b in -r...r where max(abs(a), abs(b)) == r && isFree(i + a, j + b) { let c = cellCenter(i + a, j + b), l = simd_distance(c, p); if ok(c), best == nil || l < best!.0 { best = (l, c) } } }
            if let best { return best.1 }
        }
        return p
    }
    func isFree(at p: V2) -> Bool { let (i, j) = cell(p.x, p.y); return isFree(i, j) }
}

/// The places a tap can mean.
enum Spot: Int, CaseIterable, Codable {
    case inventory, shelf1, shelf2, shelf3, shelf4, till, door, figures, island, can, coffee, mirror, desk, till2, glass, stage, arcade, print, parcels
    /// The piece of furniture behind it.
    var piece: Layout.Piece? { rawValue < Spot.figures.rawValue ? nil : Layout.Piece(rawValue: "\(self)") }
    init?(_ p: Layout.Piece) { guard let s = Self.allCases.first(where: { $0.piece == p }) else { return nil }; self = s }
    static let bayY: [Float] = [63, 103, 143, 183]
    static func bay(_ b: Int) -> Spot { Spot(rawValue: 1 + b)! }
    var bay: Int? { (1...4).contains(rawValue) ? rawValue - 1 : nil }
}
extension StoreScene {
    /// The middle of a part of the comic shelf. x is the wall behind it.
    func bay(_ b: Int) -> V2 { V2(0, Spot.bayY[b]) + layout[.shelf] }
    var till: V2 { layout[.till] }
    /// The middle of the shelf with the figures.
    var showcase: V2 { layout.area(.figures).center }
    var middle: V2 { layout.area(.island).center }
    /// Where a balloon hangs.
    func tip(_ s: Spot) -> V3 {
        switch s {
        case .inventory: V3(136, 0, 78)
        case .till: V3(66 + till.x, 252 + till.y, 58)
        case .door: V3(256, 250, 92)
        case .figures: V3(showcase.x, showcase.y, 74)
        case .island: V3(middle.x, middle.y, (have[.island] ?? 0) > 1 ? 56 : 44)
        case .can, .coffee, .mirror, .desk, .till2, .glass, .stage, .arcade, .print, .parcels: { let c = layout.area(s.piece!).center; return V3(c.x, c.y, s.piece!.tall + 8) }()
        default: V3(8 + layout[.shelf].x, bay(s.bay!).y, 88)
        }
    }
    func spot(at p: V3) -> (UInt8, UInt8) {
        var s: Spot?, lit = false
        let a = p - V3(layout[.shelf].x, layout[.shelf].y, 0), t = p - V3(till.x, till.y, 0), f = p - V3(showcase.x, showcase.y, 0)
        if have[.figures] != nil, abs(f.x) < 27, abs(f.y) < 17, p.z < 76 { s = .figures; lit = abs(f.x) < 24 && abs(f.y) < 14 && p.z > 0.5 }
        else if let q = middles.first(where: { p.z < $0.tall && $0.area.grown(4).has(V2(p.x, p.y)) }) { s = q.spot; lit = q.area.grown(1).has(V2(p.x, p.y)) && p.z > 0.5 }
        else if let q = stands.first(where: { p.z < $0.tall + 4 && $0.near.has(V2(p.x, p.y)) }) { s = q.spot; lit = p.z > 0.6 && q.on.has(V2(p.x, p.y)) }
        else if a.x < 47, a.x > -7, a.y > 41, a.y < 205, p.z < 90 { s = .bay(min(3, Int((a.y - 42) / 40))); lit = a.x < 19 && a.x > (layout[.shelf].x > -layout.pull ? 0.6 : -7) && p.z > 0 }
        else if (p.x > 112 && p.x < 181 && p.y > -7 && p.y < 27) || (p.y <= -7 && p.y > -69 && p.x > 91 && p.x < 181) { s = .inventory; lit = p.x > 117 && p.x < 155 && p.y > -5 && p.y < 4 && p.z < 61 }
        else if t.x > -7, t.x < 84, t.y > 218, t.y < 295, p.y < 293 { s = .till; lit = t.x > 22 && t.x < 81 && t.y > 224 && t.y < 290 && p.z > 0 && p.z < 45 }
        else if p.x > 244, p.x < 276, p.y > 212, p.y < 290 { s = .door; lit = p.z > 2 && p.x > 250 }
        guard let s else { return (0, 0) }
        return (UInt8(s.rawValue + 1), lit ? UInt8(s.rawValue + 1) : 0)
    }
}
