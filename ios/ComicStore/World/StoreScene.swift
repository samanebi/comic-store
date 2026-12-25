import CoreGraphics
import Foundation
import ImageIO
import simd

/// The store as pixels: colour, depth and glass for every store pixel, plus the parts that move or get built in.
/// World space: x runs along the back wall, y along the shelf wall, z is height. A pixel is column = x - y, row = (x + y) / 2 - z.
final class StoreScene {
    struct Data: Decodable {
        struct Part: Decodable { let at: [Int]; let y: Int }
        let w: Int, h: Int, c0: Int, r0: Int, ox: Int, oy: Int, g: Int, nx: Int, ny: Int
        let parts: [String: Part], bays: [[Int]], grid: [String], light: [String]
    }
    let d: Data
    let W: Int, H: Int
    private(set) var color: [UInt32]
    private(set) var depth: [UInt16]
    private(set) var glass: [UInt16]
    private(set) var zone: [UInt8]            // what a tap on this pixel means (Spot number + 1)
    private(set) var glow: [UInt8]            // which spot lights up here
    private(set) var isFloor: [Bool]
    private(set) var free: [Bool]             // walkable cells of 4 x 4 units
    let gridW: Int, gridH: Int
    private var color0: [UInt32], depth0: [UInt16], glass0: [UInt16]       // without doors and comics, with furniture
    private let bareColor: [UInt32], bareDepth: [UInt16], bareGlass: [UInt16], bareFree: [Bool]
    private let parts: [UInt32], partsD: [UInt8], partsW: Int
    private let light: [[Bool]]
    var dirty: (x0: Int, y0: Int, x1: Int, y1: Int)?

    init() {
        func url(_ n: String, _ e: String) -> URL { Bundle.main.url(forResource: n, withExtension: e) ?? URL(fileURLWithPath: "Resources/\(n).\(e)") }
        d = try! JSONDecoder().decode(Data.self, from: Foundation.Data(contentsOf: url("scene", "json")))
        W = d.w; H = d.h
        let (c, _, _) = Self.pixels(url("scene", "png")), (dd, _, _) = Self.pixels(url("scene_d", "png"))
        color0 = c; depth0 = Self.depth(dd); glass0 = dd.map { UInt16($0 >> 16 & 255) << 2 }
        let (p, pw, _) = Self.pixels(url("parts", "png")), (pd, _, _) = Self.pixels(url("parts_d", "png"))
        parts = p; partsW = pw
        partsD = pd.withUnsafeBufferPointer { q in q.withMemoryRebound(to: UInt8.self) { Array($0) } }
        gridW = d.grid[0].count; gridH = d.grid.count
        free = d.grid.flatMap { $0.map { $0 == "1" } }
        light = d.light.map { $0.map { $0 == "1" } }
        bareColor = color0; bareDepth = depth0; bareGlass = glass0; bareFree = free
        color = color0; depth = depth0; glass = glass0
        zone = .init(repeating: 0, count: W * H); glow = zone; isFloor = .init(repeating: false, count: W * H)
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
    private static func depth(_ p: [UInt32]) -> [UInt16] { p.map { UInt16($0 & 255) << 2 + UInt16($0 >> 14 & 3) } }

    // ------------------------------------------------------------------ geometry
    func col(_ x: Float, _ y: Float) -> Float { x + Float(d.ox) - y - Float(d.oy) - Float(d.c0) }
    func row(_ x: Float, _ y: Float, _ z: Float) -> Float { (x + Float(d.ox) + y + Float(d.oy)) / 2 - z - Float(d.g) - Float(d.r0) }
    func base(_ x: Float, _ y: Float) -> Float { x + y + Float(d.ox + d.oy + d.g) }
    func world(_ i: Int) -> V3 {
        let c = Float(i % W + d.c0) + 0.5, r = Float(i / W + d.r0) + 0.5, q = Float(depth[i]) + 1.5, s = 2 * (r + q) / 3
        return V3((s + c) / 2 - Float(d.ox), (s - c) / 2 - Float(d.oy), q - s - Float(d.g))
    }
    /// The floor point under a store pixel.
    func ground(col c: Float, row r: Float) -> V2 {
        let a = c + Float(d.c0), b = 2 * (r + Float(d.r0) + Float(d.g))
        return V2((a + b) / 2 - Float(d.ox), (b - a) / 2 - Float(d.oy))
    }
    func sunny(_ x: Float, _ y: Float) -> Bool {
        let i = max(0, min(gridW - 1, Int((x + Float(d.ox)) / 4))), j = max(0, min(gridH - 1, Int((y + Float(d.oy)) / 4)))
        return light[j][i]
    }

    // ------------------------------------------------------------------ changes
    private func mark(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
        if let q = dirty { dirty = (min(q.x0, x0), min(q.y0, y0), max(q.x1, x1), max(q.y1, y1)) } else { dirty = (x0, y0, x1, y1) }
    }
    private func classify(_ i: Int) {
        guard depth[i] > 0 else { isFloor[i] = false; zone[i] = 0; glow[i] = 0; return }
        let p = world(i)
        isFloor[i] = abs(p.z.rounded()) < 2
        (zone[i], glow[i]) = Spot.at(p)
    }
    private func markAll() {
        for i in 0..<W * H { classify(i) }
        dirty = (0, 0, W, H)
    }

    /// Shows or hides one part of the drawing. `only`: one comic on the shelf.
    private func paste(_ name: String, _ on: Bool, only: Int? = nil) {
        let p = d.parts[name]!, x0 = p.at[0], y0 = p.at[1], w = p.at[2], h = p.at[3]
        var bx0 = w, by0 = h, bx1 = 0, by1 = 0
        for y in 0..<h { for x in 0..<w {
            let i = (y + y0) * W + x + x0, j = (y + p.y) * partsW + x
            if let only, Int(partsD[j * 4 + 2]) != only + 1 { continue }
            color[i] = on ? parts[j] : color0[i]
            depth[i] = on ? partDepth(j) : depth0[i]
            if only == nil { glass[i] = on ? UInt16(partsD[j * 4 + 2]) << 2 : glass0[i] }
            classify(i)
            bx0 = min(bx0, x); by0 = min(by0, y); bx1 = max(bx1, x + 1); by1 = max(by1, y + 1)
        } }
        if bx1 > bx0 { mark(x0 + bx0, y0 + by0, x0 + bx1, y0 + by1) }
    }
    private func partDepth(_ j: Int) -> UInt16 { UInt16(partsD[j * 4]) << 2 + UInt16(partsD[j * 4 + 1] >> 6) }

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
        func sample(_ s: Int, _ x: Int, _ y: Int, _ i: Int) -> (UInt32, UInt16, UInt16) {
            if s > 0 {
                let p = s == 1 ? p1 : p2, u = x - p.at[0], w = y - p.at[1]
                if u >= 0, w >= 0, u < p.at[2], w < p.at[3] { let j = (w + p.y) * partsW + u; return (parts[j], partDepth(j), UInt16(partsD[j * 4 + 2]) << 2) }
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
    func furnish(_ items: [Furniture]) {
        color0 = bareColor; depth0 = bareDepth; glass0 = bareGlass; free = bareFree
        for f in items { build(f) }
        color = color0; depth = depth0; glass = glass0
        for (b, row) in comics.enumerated() { for (k, on) in row.enumerated() where on { paste("shelf", true, only: d.bays[b][k]) } }
        for q in Door.allCases where (open[q] ?? 0) > 0 { drawDoor(q) }
        markAll()
    }
    private func build(_ f: Furniture) {
        let cv = PixelCanvas(w: 180, h: 180, ax: 90, ay: 130)
        var b = Builder(yaw: rad(f.yaw))
        var ramps: [Ramp] = []
        f.shape(&b, &ramps)
        for p in b.prims { cv.draw(p) }
        cv.finish(ramps, dots: b.dots)
        let cc = Int(col(f.x, f.y).rounded()), rr = Int(row(f.x, f.y, f.z).rounded()), dz = base(f.x, f.y) + f.z
        if f.shadow > 0 {                                            // the light comes in from the street, so shadows fall to the back left
            for y in -60..<60 { for x in -90..<90 {
                let c = cc + x, r = rr + y, i = r * W + c
                guard c >= 0, r >= 0, c < W, r < H, depth0[i] > 0 else { continue }
                let u = Float(y) + Float(x) / 2, v = Float(y) - Float(x) / 2
                let q = V2(abs(u + 2) - f.half.x, abs(v - 1) - f.half.y), e = simd_length(simd_max(q, .zero))
                let was = depth[i]; depth[i] = depth0[i]; let high = world(i).z; depth[i] = was
                if abs(high) < 2, e < f.shadow { color0[i] = Self.shade(color0[i], e < f.shadow * 0.45 ? 0.72 : 0.86) }
            } }
        }
        for y in 0..<cv.h { for x in 0..<cv.w {
            let j = y * cv.w + x, q = cv.color[j]
            guard q != 0 else { continue }
            let c = cc + x - cv.ax, r = rr + y - cv.ay, i = r * W + c
            guard c >= 0, r >= 0, c < W, r < H else { continue }
            let v = Float(cv.depth[j]) - 200 + dz
            guard v + 2 >= Float(depth0[i]) else { continue }
            color0[i] = q; depth0[i] = UInt16(max(1, v)); glass0[i] = 0
        } }
        guard f.solid else { return }
        for j in 0..<gridH { for i in 0..<gridW {
            let p = cellCenter(i, j)
            if abs(p.x - f.x) < f.half.x + 5, abs(p.y - f.y) < f.half.y + 5 { free[j * gridW + i] = false }
        } }
    }
    static func shade(_ c: UInt32, _ m: Float) -> UInt32 {
        let k = UInt32(m * 256)
        // In Swift >> binds tighter than *, so every product needs its own brackets.
        let r = ((c & 0xff) * k) >> 8, g = ((c >> 8 & 0xff) * k) >> 8, b = min(255, (((c >> 16 & 0xff) * k) >> 8) + UInt32((1 - m) * 24))
        return r | g << 8 | b << 16 | c & 0xff000000
    }

    // ------------------------------------------------------------------ floor cells
    func cell(_ x: Float, _ y: Float) -> (Int, Int) { (Int(((x + Float(d.ox) - 2) / 4).rounded()), Int(((y + Float(d.oy) - 2) / 4).rounded())) }
    func cellCenter(_ i: Int, _ j: Int) -> V2 { V2(Float(i * 4 + 2 - d.ox), Float(j * 4 + 2 - d.oy)) }
    func isFree(_ i: Int, _ j: Int) -> Bool { i >= 0 && j >= 0 && i < gridW && j < gridH && free[j * gridW + i] }
    func isFree(at p: V2) -> Bool { let (i, j) = cell(p.x, p.y); return isFree(i, j) }
}

/// The places a tap can mean.
enum Spot: Int, CaseIterable, Codable {
    case inventory, shelf1, shelf2, shelf3, shelf4, till, door
    static let bayY: [Float] = [63, 103, 143, 183]
    static func bay(_ b: Int) -> Spot { Spot(rawValue: 1 + b)! }
    var bay: Int? { (1...4).contains(rawValue) ? rawValue - 1 : nil }
    /// where John stands to work there
    var stand: (x: Float, y: Float, yaw: Float) {
        switch self {
        case .inventory: (136, 18, 270)
        case .till: (44, 258, 0)
        case .door: (228, 250, 0)
        default: (40, Spot.bayY[bay!] + 7, 180)
        }
    }
    /// where a balloon hangs
    var tip: V3 {
        switch self {
        case .inventory: V3(136, 0, 78)
        case .till: V3(66, 252, 58)
        case .door: V3(256, 250, 92)
        default: V3(8, Spot.bayY[bay!], 88)
        }
    }
    static func at(_ p: V3) -> (UInt8, UInt8) {
        var s: Spot?, lit = false
        if p.x < 47, p.x > -7, p.y > 41, p.y < 205, p.z < 90 { s = .bay(min(3, Int((p.y - 42) / 40))); lit = p.x < 19 && p.z > 0 }
        else if (p.x > 112 && p.x < 181 && p.y > -7 && p.y < 27) || (p.y <= -7 && p.y > -69 && p.x > 91 && p.x < 181) { s = .inventory; lit = p.x > 117 && p.x < 155 && p.y > -5 && p.y < 4 && p.z < 61 }
        else if p.x > -7, p.x < 84, p.y > 218, p.y < 295 { s = .till; lit = p.x > 22 && p.x < 81 && p.y > 224 && p.y < 290 && p.z > 0 && p.z < 45 }
        else if p.x > 244, p.x < 276, p.y > 212, p.y < 290 { s = .door; lit = p.z > 2 && p.x > 250 }
        guard let s else { return (0, 0) }
        return (UInt8(s.rawValue + 1), lit ? UInt8(s.rawValue + 1) : 0)
    }
}
