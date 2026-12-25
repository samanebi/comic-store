import simd

// A tiny 3D renderer that draws at 1 pixel = 1 store pixel.
// Solid shapes (balls, tapered limbs, boxes) are hit exactly, shaded with a few flat colours and given a dark edge,
// so a posed 3D figure comes out looking like hand-made pixel art - at any angle and in any pose.

typealias V2 = SIMD2<Float>
typealias V3 = SIMD3<Float>
typealias M3 = simd_float3x3

func rad(_ d: Float) -> Float { d * .pi / 180 }
func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func clamp(_ v: Float, _ a: Float = 0, _ b: Float = 1) -> Float { min(b, max(a, v)) }
func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float { let t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t) }

/// Five colours from light to dark. The last one is the edge colour.
struct Ramp: Equatable {
    var c: [UInt32]
    init(_ hex: UInt32...) { c = hex.map(Ramp.abgr) }
    init(list: [UInt32]) { c = list }
    static func abgr(_ h: UInt32) -> UInt32 { 0xff000000 | (h & 0xff) << 16 | (h & 0xff00) | h >> 16 & 0xff }
    /// Makes a full ramp from one colour.
    static func from(_ hex: UInt32) -> Ramp {
        func f(_ k: Float, _ warm: Float) -> UInt32 {
            let r = Float(hex >> 16 & 255), g = Float(hex >> 8 & 255), b = Float(hex & 255)
            func q(_ v: Float) -> UInt32 { UInt32(max(0, min(255, v))) }
            return abgr(q(r * k + warm) << 16 | q(g * k) << 8 | q(b * k - warm))
        }
        return Ramp(list: [f(1.14, 6), f(1, 0), f(0.83, -2), f(0.68, -4), f(0.52, -6)])
    }
}

enum Mat { static let none = 255 }

struct Prim {
    enum Kind { case ball, cone, box }
    var kind: Kind
    var r1: Float = 1, r2: Float = 1, h: Float = 1
    var c: V3                       // centre, in camera space
    var inv: M3                     // camera space -> own space
    var ramp: Int
    var part: UInt8
    var lo: V2, hi: V2
    var clip = SIMD4<Float>(0, 0, 0, 1)   // own space: everything with dot(n, q) > d is cut away
    var clip2 = SIMD4<Float>(0, 0, 0, 1)
    var flat: Float = 0             // moves the light: > 0 brighter, < 0 darker
}

struct Dot { var p: V3; var n: V3; var w: Int; var h: Int; var color: UInt32; var slack: Float }

final class PixelCanvas {
    let w: Int, h: Int, ax: Int, ay: Int
    private(set) var color: UnsafeMutablePointer<UInt32>
    private(set) var depth: UnsafeMutablePointer<UInt16>    // store depth relative to the foot point, + 200. 0 = empty
    private let z: UnsafeMutablePointer<Float>
    private let part: UnsafeMutablePointer<UInt8>
    private let ramp: UnsafeMutablePointer<UInt8>
    private let tone: UnsafeMutablePointer<UInt8>
    private let used: UnsafeMutablePointer<UInt32>
    static let far: Float = -10_000

    init(w: Int, h: Int, ax: Int, ay: Int) {
        (self.w, self.h, self.ax, self.ay) = (w, h, ax, ay)
        let n = w * h
        color = .allocate(capacity: n); depth = .allocate(capacity: n); z = .allocate(capacity: n)
        part = .allocate(capacity: n); ramp = .allocate(capacity: n); tone = .allocate(capacity: n); used = .allocate(capacity: n)
        clear()
    }
    deinit { color.deallocate(); depth.deallocate(); z.deallocate(); part.deallocate(); ramp.deallocate(); tone.deallocate(); used.deallocate() }

    func clear() {
        let n = w * h
        color.initialize(repeating: 0, count: n); depth.initialize(repeating: 0, count: n)
        z.initialize(repeating: Self.far, count: n); part.initialize(repeating: 0, count: n)
        ramp.initialize(repeating: 0, count: n); tone.initialize(repeating: 0, count: n)
    }

    // light from the upper right front, as in the store picture
    static let light = simd_normalize(View3D.toCam(V3(0.42, 0.40, 0.82)))

    func draw(_ p: Prim) {
        let x0 = max(0, Int((p.lo.x + Float(ax)).rounded(.down))), x1 = min(w - 1, Int((p.hi.x + Float(ax)).rounded(.up)))
        let y0 = max(0, Int((p.lo.y + Float(ay)).rounded(.down))), y1 = min(h - 1, Int((p.hi.y + Float(ay)).rounded(.up)))
        guard x0 <= x1, y0 <= y1 else { return }
        let dq = p.inv.columns.2, nT = p.inv.transpose, L = Self.light
        for y in y0...y1 {
            for x in x0...x1 {
                let cam = V3(Float(x - ax) + 0.5 - p.c.x, Float(y - ay) + 0.5 - p.c.y, -p.c.z)
                let q0 = p.inv * cam
                var n = V3.zero
                guard let t = hit(p, q0, dq, &n) else { continue }
                let i = y * w + x
                guard t > z[i] else { continue }
                let nn = simd_normalize(nT * n)
                let l = simd_dot(nn, L) + p.flat
                z[i] = t
                part[i] = p.part
                ramp[i] = UInt8(p.ramp)
                tone[i] = l > 0.76 ? 0 : l > 0.17 ? 1 : l > -0.24 ? 2 : 3
            }
        }
    }

    private func cut(_ p: Prim, _ q: V3) -> Bool {
        q.x * p.clip.x + q.y * p.clip.y + q.z * p.clip.z > p.clip.w || q.x * p.clip2.x + q.y * p.clip2.y + q.z * p.clip2.z > p.clip2.w
    }

    @inline(__always)
    private func ballHit(_ o: V3, _ d: V3, _ r: Float) -> Float? {
        let a = simd_dot(d, d), b = simd_dot(o, d), c = simd_dot(o, o) - r * r, k = b * b - a * c
        return k < 0 ? nil : (-b + k.squareRoot()) / a
    }

    @inline(__always)
    private func hit(_ p: Prim, _ o: V3, _ d: V3, _ n: inout V3) -> Float? {
        switch p.kind {
        case .ball:
            guard let t = ballHit(o, d, 1) else { return nil }
            n = o + d * t
            return cut(p, n) ? nil : t
        case .box:
            var tf = Float.greatestFiniteMagnitude, tn = -Float.greatestFiniteMagnitude
            var ax = 0
            for k in 0..<3 {
                if abs(d[k]) < 1e-6 { if abs(o[k]) > 1 { return nil }; continue }
                let a = (-1 - o[k]) / d[k], b = (1 - o[k]) / d[k]
                let hiT = max(a, b), loT = min(a, b)
                if hiT < tf { tf = hiT; ax = k }
                tn = max(tn, loT)
            }
            if tn > tf { return nil }
            n = .zero
            n[ax] = d[ax] > 0 ? 1 : -1
            return tf
        case .cone:
            var best: Float? = nil
            if let t = ballHit(o, d, p.r1) { let q = o + d * t; if !cut(p, q) { best = t; n = q / p.r1 } }
            let ob = o - V3(0, 0, p.h)
            if let t = ballHit(ob, d, p.r2), t > best ?? Self.far { let q = ob + d * t; if !cut(p, q + V3(0, 0, p.h)) { best = t; n = q / p.r2 } }
            let s = clamp((p.r1 - p.r2) / p.h, -0.98, 0.98), co = (1 - s * s).squareRoot(), k = p.r1 / co, m = s / co
            // x2 + y2 = (k - m z)2
            let e = k - m * o.z, g = -m * d.z
            let a = d.x * d.x + d.y * d.y - g * g, b = o.x * d.x + o.y * d.y - e * g, c = o.x * o.x + o.y * o.y - e * e
            let disc = b * b - a * c
            if disc >= 0, abs(a) > 1e-9 {
                let r = disc.squareRoot()
                for t in [(-b + r) / a, (-b - r) / a] where t > best ?? Self.far {
                    let q = o + d * t
                    if q.z >= p.r1 * s, q.z <= p.h + p.r2 * s, k - m * q.z > 0, !cut(p, q) { best = t; n = V3(q.x, q.y, m * (k - m * q.z)) }
                }
            }
            return best
        }
    }

    /// Turns shapes into pixels: soft contact shadows, dark edges, then the small painted details.
    func finish(_ ramps: [Ramp], dots: [Dot], outline: Bool = true, floorShade: Bool = false) {
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                guard z[i] > Self.far else { continue }
                var t = Int(tone[i])
                let me = z[i], pt = part[i]
                var edge = false
                func look(_ dx: Int, _ dy: Int) {
                    let a = x + dx, b = y + dy
                    guard a >= 0, b >= 0, a < w, b < h else { edge = true; return }
                    if z[b * w + a] <= Self.far { edge = true }
                }
                look(1, 0); look(-1, 0); look(0, -1); look(0, 1)
                if y > 1 {                                         // something closer right above: its shadow falls here
                    let u = i - w, uu = i - 2 * w
                    if part[u] != pt && z[u] > me + 1.6 || part[uu] != pt && z[uu] > me + 2.4 { t += 1 }
                }
                if x > 0, x < w - 1, y < h - 1 {                   // a line where one part passes in front of another of the same colour
                    for j in [i - 1, i + 1, i + w] where z[j] > Self.far && part[j] != pt && ramp[j] == ramp[i] && z[j] < me - 2.6 { t += 1; break }
                }
                if edge && outline { t = max(t + 1, 4) }
                color[i] = ramps[Int(ramp[i])].c[min(4, t)]
            }
        }
        for d in dots where d.n.z > 0.12 {
            let cx = Int((d.p.x + Float(ax)).rounded(.down)), cy = Int((d.p.y + Float(ay)).rounded(.down))
            for y in cy..<(cy + d.h) { for x in cx..<(cx + d.w) where x >= 0 && y >= 0 && x < w && y < h {
                let i = y * w + x
                if z[i] > Self.far, z[i] < d.p.z + d.slack { color[i] = d.color }
            } }
        }
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                guard z[i] > Self.far else { continue }
                depth[i] = UInt16(max(1, 200 + 1.299 * z[i] - 0.25 * (Float(y - ay) + 0.5)))
            }
        }
    }
}

/// Directions. Model units are screen pixels: right 1 = one column, towards the viewer 1 = half a row, up 1 = .866 rows.
enum View3D {
    static func toCam(_ p: V3) -> V3 { V3(p.x, 0.5 * p.y - 0.866 * p.z, 0.866 * p.y + 0.5 * p.z) }
    /// own space (forward, left, up) of something looking along `yaw` (radians, on the store floor) -> camera space
    static func matrix(yaw: Float) -> M3 {
        let a = yaw + .pi / 4, c = cos(a), s = sin(a)
        return M3(toCam(V3(c, s, 0)), toCam(V3(s, -c, 0)), toCam(V3(0, 0, 1)))
    }
    static let floor: Float = 1.41421      // one floor unit in model units
    static let up: Float = 1.1547          // one store height unit in model units
}

/// Collects the shapes of one thing in its own space.
struct Builder {
    let view: M3
    var origin = V3.zero
    var prims: [Prim] = []
    var dots: [Dot] = []
    var part: UInt8 = 1
    init(yaw: Float) { view = View3D.matrix(yaw: yaw); prims.reserveCapacity(48) }

    mutating func ball(_ c: V3, _ r: V3, _ rot: M3 = matrix_identity_float3x3, _ ramp: Int, clip: SIMD4<Float>? = nil, clip2: SIMD4<Float>? = nil, flat: Float = 0) {
        let b = view * rot * M3(diagonal: r), cc = view * (c + origin), e = V2(simd_length(V3(b.columns.0.x, b.columns.1.x, b.columns.2.x)), simd_length(V3(b.columns.0.y, b.columns.1.y, b.columns.2.y)))
        var p = Prim(kind: .ball, c: cc, inv: b.inverse, ramp: ramp, part: part, lo: V2(cc.x, cc.y) - e, hi: V2(cc.x, cc.y) + e)
        if let clip { p.clip = clip }
        if let clip2 { p.clip2 = clip2 }
        p.flat = flat
        prims.append(p)
    }
    mutating func box(_ c: V3, _ half: V3, _ rot: M3 = matrix_identity_float3x3, _ ramp: Int, flat: Float = 0) {
        let b = view * rot * M3(diagonal: half), cc = view * (c + origin)
        let e = V2(abs(b.columns.0.x) + abs(b.columns.1.x) + abs(b.columns.2.x), abs(b.columns.0.y) + abs(b.columns.1.y) + abs(b.columns.2.y))
        var p = Prim(kind: .box, c: cc, inv: b.inverse, ramp: ramp, part: part, lo: V2(cc.x, cc.y) - e, hi: V2(cc.x, cc.y) + e)
        p.flat = flat
        prims.append(p)
    }
    /// A tapered limb from a to b. `flat` squeezes it: side is the direction of the wide axis.
    mutating func limb(_ a: V3, _ b: V3, _ r1: Float, _ r2: Float, _ ramp: Int, side: V3? = nil, wide: Float = 1, thin: Float = 1, clip: SIMD4<Float>? = nil, light: Float = 0) {
        var up = b - a
        let h = max(0.02, simd_length(up))
        up = h > 0.03 ? up / h : V3(0, 0, 1)
        var s = side ?? (abs(up.z) > 0.9 ? V3(0, 1, 0) : V3(0, 0, 1))
        s = simd_normalize(s - up * simd_dot(s, up))
        let f = simd_cross(s, up)
        let m = view * M3(f * thin, s * wide, up), ca = view * (a + origin), cb = view * (b + origin), g = max(1, max(wide, thin))
        let lo = simd_min(V2(ca.x, ca.y) - r1 * g, V2(cb.x, cb.y) - r2 * g), hi = simd_max(V2(ca.x, ca.y) + r1 * g, V2(cb.x, cb.y) + r2 * g)
        var p = Prim(kind: .cone, r1: r1, r2: r2, h: h, c: ca, inv: m.inverse, ramp: ramp, part: part, lo: lo, hi: hi)
        if let clip { p.clip = clip }
        p.flat = light
        prims.append(p)
    }
    mutating func dot(_ p: V3, _ n: V3, _ w: Int = 1, _ h: Int = 1, _ hex: UInt32, slack: Float = 1.6) {
        dots.append(Dot(p: view * (p + origin), n: simd_normalize(view * n), w: w, h: h, color: Ramp.abgr(hex), slack: slack))
    }
}

func rotX(_ a: Float) -> M3 { let c = cos(a), s = sin(a); return M3(V3(1, 0, 0), V3(0, c, s), V3(0, -s, c)) }
func rotY(_ a: Float) -> M3 { let c = cos(a), s = sin(a); return M3(V3(c, 0, -s), V3(0, 1, 0), V3(s, 0, c)) }   // > 0 leans forward
func rotZ(_ a: Float) -> M3 { let c = cos(a), s = sin(a); return M3(V3(c, s, 0), V3(-s, c, 0), V3(0, 0, 1)) }   // > 0 turns left
