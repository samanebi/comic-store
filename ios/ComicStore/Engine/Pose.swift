import simd

/// One body position. Every field is a number, so two poses can always be blended.
struct Pose {
    var root = V3.zero                  // pelvis offset (forward, left, up)
    var pelvis = V3.zero                // pitch, roll, yaw
    var spine = V3.zero                 // chest against pelvis
    var head = V3.zero                  // head against the body direction
    var footL = V3(0.4, 3.4, 0), footR = V3(-0.4, -3.4, 0)
    var toeL = V2(0, 0.16), toeR = V2(0, -0.16)      // pitch (heel up < 0), turn out
    var handL = V3(1.8, 1.4, -19.6), handR = V3(1.8, -1.4, -19.6)    // from the shoulder
    var elbow = V2(0.35, 0.35)          // how far the elbows point outwards
    var hop: Float = 0
    var mouth: Float = 0                // 0 closed, 1 open
    var brow: Float = 0                 // < 0 angry

    static let count = MemoryLayout<Pose>.size / 4
    static func combine(_ a: Pose, _ b: Pose, _ f: (Float, Float) -> Float) -> Pose {
        var out = a, b = b
        withUnsafeMutableBytes(of: &out) { o in withUnsafeBytes(of: &b) { q in
            let x = o.bindMemory(to: Float.self), y = q.bindMemory(to: Float.self)
            for i in 0..<count { x[i] = f(x[i], y[i]) }
        } }
        return out
    }
    static func + (a: Pose, b: Pose) -> Pose { combine(a, b) { $0 + $1 } }
    static func - (a: Pose, b: Pose) -> Pose { combine(a, b) { $0 - $1 } }
    static func * (a: Pose, k: Float) -> Pose { combine(a, a) { x, _ in x * k } }
    static func mix(_ a: Pose, _ b: Pose, _ t: Float) -> Pose { t <= 0 ? a : t >= 1 ? b : combine(a, b) { $0 + ($1 - $0) * t } }
    func with(_ f: (inout Pose) -> Void) -> Pose { var p = self; f(&p); return p }
}

enum Body {                                 // sizes in model units; a grown-up is about 61 tall
    static let hip: Float = 30.5, hipWide: Float = 3.4, thigh: Float = 14.6, shin: Float = 14.2, ankle: Float = 2.6
    static let shoulder: Float = 14.2, shoulderWide: Float = 7.0, neck: Float = 16.6, arm: Float = 10.6, fore: Float = 10.4
}

struct Skeleton {
    var pelvis, chest: V3, rp, rc, rh: M3
    var hipL, hipR, kneeL, kneeR, ankleL, ankleR: V3
    var shL, shR, elL, elR, handL, handR, neck, head: V3

    static func joint(_ a: V3, _ b: V3, _ l1: Float, _ l2: Float, _ pole: V3) -> (V3, V3) {
        let v = b - a, d = max(0.01, simd_length(v)), u = v / d, L = min(d, (l1 + l2) * 0.998)
        let x = (l1 * l1 - l2 * l2 + L * L) / (2 * L), y = max(0, l1 * l1 - x * x).squareRoot()
        var p = pole - u * simd_dot(pole, u)
        p = simd_length(p) > 0.001 ? simd_normalize(p) : V3(1, 0, 0)
        return (a + u * x + p * y, a + u * L)
    }
    static func shoulders(_ p: Pose) -> (V3, V3, M3, M3, V3) {
        let rp = rotZ(p.pelvis.z) * rotY(p.pelvis.x) * rotX(p.pelvis.y), rc = rp * rotZ(p.spine.z) * rotY(p.spine.x) * rotX(p.spine.y)
        let o = V3(p.root.x, p.root.y, Body.hip + p.root.z + p.hop)
        return (o + rc * V3(0, Body.shoulderWide, Body.shoulder), o + rc * V3(0, -Body.shoulderWide, Body.shoulder), rp, rc, o)
    }
    init(_ p: Pose) {
        let (sl, sr, rp, rc, o) = Self.shoulders(p)
        (pelvis, self.rp, self.rc, shL, shR) = (o, rp, rc, sl, sr)
        chest = o + rc * V3(0, 0, Body.shoulder)
        neck = o + rc * V3(0, 0, Body.neck)
        rh = rotZ(p.head.z) * rotY(p.head.x) * rotX(p.head.y)
        head = neck + rc * V3(0.3, 0, 1.6) + rh * V3(0.5, 0, 6.0)
        hipL = o + rp * V3(0, Body.hipWide, 0); hipR = o + rp * V3(0, -Body.hipWide, 0)
        func ankle(_ f: V3, _ toe: V2) -> V3 {                      // the foot rolls over heel and ball
            let s = sin(toe.x), up = toe.x < 0 ? -s * 6.4 : s * 1.5, back = toe.x < 0 ? (1 - cos(toe.x)) * 3 : 0
            return f + V3(back, 0, Body.ankle + up + p.hop)
        }
        let fwd = rp * V3(1, 0, 0)
        (kneeL, ankleL) = Self.joint(hipL, ankle(p.footL, p.toeL), Body.thigh, Body.shin, fwd + V3(0, p.toeL.y * 0.8, 0.1))
        (kneeR, ankleR) = Self.joint(hipR, ankle(p.footR, p.toeR), Body.thigh, Body.shin, fwd + V3(0, p.toeR.y * 0.8, 0.1))
        (elL, handL) = Self.joint(sl, sl + p.handL, Body.arm, Body.fore, V3(-1, p.elbow.x * 2, -0.5))
        (elR, handR) = Self.joint(sr, sr + p.handR, Body.arm, Body.fore, V3(-1, -p.elbow.y * 2, -0.5))
    }
}

extension Pose {
    /// Puts a hand at a point in the person's own space (forward, left, height).
    mutating func reach(left: V3? = nil, right: V3? = nil) {
        let (sl, sr, _, _, _) = Skeleton.shoulders(self)
        if let left { handL = left + V3(0, 0, hop) - sl }
        if let right { handR = right + V3(0, 0, hop) - sr }
    }
    mutating func lean(_ pitch: Float, bend: Float = 0) { pelvis.x += rad(pitch) * 0.4; spine.x += rad(pitch) * 0.6; root.z -= bend; root.x -= rad(pitch) * 5 + bend * 0.12 }
}

/// Smooth in-betweens through a list of key poses.
func keys(_ t: Float, _ k: [(Float, Pose)]) -> Pose {
    guard let first = k.first, let last = k.last else { return Pose() }
    if t <= first.0 { return first.1 }
    if t >= last.0 { return last.1 }
    let i = k.lastIndex { $0.0 <= t }!, a = k[i], b = k[i + 1], u = (t - a.0) / (b.0 - a.0)
    let before = i > 0 ? k[i - 1] : a, after = i + 2 < k.count ? k[i + 2] : b
    let d = b.0 - a.0, m0 = i > 0 ? d / (b.0 - before.0) * 0.8 : 0, m1 = i + 2 < k.count ? d / (after.0 - a.0) * 0.8 : 0
    let u2 = u * u, u3 = u2 * u, h00 = 2 * u3 - 3 * u2 + 1, h10 = u3 - 2 * u2 + u, h01 = -2 * u3 + 3 * u2, h11 = u3 - u2
    return a.1 * h00 + (b.1 - before.1) * (h10 * m0) + b.1 * h01 + (after.1 - a.1) * (h11 * m1)
}

enum Gait {
    static let stance: Float = 0.60
    /// phase 0...1: one full cycle, two steps. stride: length of a cycle in model units. amount 0...1: how much of a walk it is.
    /// run 0...1: from a walk to a run, where both feet leave the floor between two steps.
    static func pose(phase: Float, stride: Float, amount a: Float, lean: Float = 5, arms: Float = 1, bounce: Float = 1, run: Float = 0) -> Pose {
        var p = Pose()
        let stance = mix(Self.stance, 0.40, run)
        let half = stride * stance / 2, tau = Float.pi * 2
        func foot(_ ph: Float) -> (Float, Float, Float) {              // forward, up, pitch
            let q = ph - ph.rounded(.down)
            if q < stance {                                            // on the ground: moves back exactly as fast as the body moves on
                let k = q / stance
                return (mixf(half, -half, k), 0, k < 0.16 ? rad(20) * (1 - k / 0.16) : k > 0.62 ? -rad(34) * smooth(0.62, 1.06, k) * 1.06 : 0)
            }
            let k = (q - stance) / (1 - stance), m = -(2 * half / stance) * (1 - stance), k2 = k * k, k3 = k2 * k
            let x = -half * (2 * k3 - 3 * k2 + 1) + m * (k3 - 2 * k2 + k) + half * (-2 * k3 + 3 * k2) + m * (k3 - k2)
            let up = (2.7 + 5.2 * run) * a * sin(.pi * pow(k, mix(0.9, 0.7, run))) * bounce
            let pitch = k < 0.3 ? mixf(-rad(34), -rad(42), smooth(0, 0.3, k)) : mixf(-rad(42), rad(20), smooth(0.3, 0.92, k))
            return (x, up, pitch)
        }
        func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
        let l = foot(phase), r = foot(phase + 0.5), narrow: Float = mix(3.4, 2.3, a)
        p.footL = V3(l.0, narrow, l.1); p.footR = V3(r.0, -narrow, r.1)
        p.toeL = V2(l.2 * a, 0.10); p.toeR = V2(r.2 * a, -0.10)
        let c = cos(tau * phase), s2 = cos(2 * tau * (phase - 0.055))
        p.root = V3(0.6 * a, 0.9 * sin(tau * (phase - 0.03)) * a, (-1.5 - 0.95 * s2 * bounce) * a)
        p.pelvis = V3(rad(lean) * 0.35 * a, rad(2.6) * sin(tau * phase) * a, -rad(8) * c * a)
        p.spine = V3(rad(lean) * 0.65 * a + rad(1.2) * s2 * a, -rad(3) * sin(tau * phase) * a, rad(14) * c * a)
        p.head = V3(rad(1.5) * cos(2 * tau * (phase - 0.12)) * a, 0, 0)
        func arm(_ ph: Float, _ side: Float) -> V3 {
            let sw = cos(tau * ph), th = rad(1 - 10 * run + 25 * sw * arms) * a, el = rad(13 + 11 * (sw + 1) + 62 * run) * mix(0.5, 1, a)
            return V3(sin(th) * Body.arm + sin(th + el) * Body.fore, side * (1.3 - 1.4 * max(0, sw) * a), -cos(th) * Body.arm - cos(th + el) * Body.fore)
        }
        p.handL = arm(phase + 0.5 - 0.035, 1); p.handR = arm(phase - 0.035, -1)
        if run > 0 { p.root.z += (1.7 * cos(2 * tau * (phase - 0.46)) - 0.8) * run * a }
        return p
    }
    /// How high somebody is in the air between two running steps, 0...1.
    static func flight(_ phase: Float) -> Float { max(0, cos(2 * 2 * .pi * (phase - 0.46)) - 0.15) / 0.85 }

    /// Skating: one foot carries him, the other pushes out to the side and swings back.
    static func glide(phase: Float, lean: Float, power: Float = 1) -> Pose {
        var p = Pose()
        let tau = Float.pi * 2
        // forward, out to the side, up, toes out, pitch
        let k: [(Float, SIMD8<Float>)] = [(0, SIMD8(2.6, 2.6, 0, rad(4), 0, 0, 0, 0)), (0.30, SIMD8(0.8, 2.0, 0, rad(6), 0, 0, 0, 0)), (0.50, SIMD8(-2.4, 3.6, 0, rad(20), 0, 0, 0, 0)), (0.66, SIMD8(-7.6, 8.4, 0.2, rad(34), -rad(12), 0, 0, 0)),
                                          (0.78, SIMD8(-8.4, 7.4, 3.6, rad(24), -rad(28), 0, 0, 0)), (0.90, SIMD8(-1.6, 3.6, 3.0, rad(10), -rad(8), 0, 0, 0)), (1.0, SIMD8(2.6, 2.6, 0, rad(4), 0, 0, 0, 0))]
        func foot(_ ph: Float) -> SIMD8<Float> {
            let q = ph - ph.rounded(.down), i = min(k.count - 2, k.lastIndex { $0.0 <= q } ?? 0), n = k.count - 1
            let a = k[i], b = k[i + 1], z = i == 0 ? (k[n - 1].0 - 1, k[n - 1].1) : k[i - 1], c = i + 2 > n ? (k[1].0 + 1, k[1].1) : k[i + 2]
            let d = b.0 - a.0, u = (q - a.0) / d, u2 = u * u, u3 = u2 * u
            let m0 = (b.1 - z.1) * (d / (b.0 - z.0)), m1 = (c.1 - a.1) * (d / (c.0 - a.0))
            let h0 = 2 * u3 - 3 * u2 + 1, h1 = u3 - 2 * u2 + u, h2 = -2 * u3 + 3 * u2, h3 = u3 - u2
            return a.1 * h0 + m0 * h1 + b.1 * h2 + m1 * h3
        }
        let l = foot(phase), r = foot(phase + 0.5), sw = sin(tau * (phase + 0.02)), c2 = cos(2 * tau * (phase - 0.2))
        p.footL = V3(l[0], l[1] * power + 2.6 * (1 - power), max(0, l[2]) * power); p.footR = V3(r[0], -(r[1] * power + 2.6 * (1 - power)), max(0, r[2]) * power)
        p.toeL = V2(l[4] * power, l[3]); p.toeR = V2(r[4] * power, -r[3])
        p.root = V3(-1.0, 2.0 * sw * power, -3.6 - 0.7 * c2 * power)
        p.pelvis = V3(rad(lean) * 0.4, -rad(4) * sw * power, rad(6) * sw * power)
        p.spine = V3(rad(lean) * 0.6, rad(2) * sw * power, -rad(13) * sw * power)
        p.head = V3(-rad(2), 0, 0)
        func arm(_ s: Float, _ side: Float) -> V3 {                    // wide, slow swings
            let th = rad(-6 + 34 * s * power), el = rad(34 + 12 * s)
            return V3(sin(th) * Body.arm + sin(th + el) * Body.fore, side * (5.0 + 1.4 * abs(s)), -cos(th) * Body.arm - cos(th + el) * Body.fore)
        }
        p.handL = arm(-sw, 1); p.handR = arm(sw, -1); p.elbow = V2(0.8, 0.8)
        return p
    }
    /// Hanging under a propeller.
    static func fly(_ t: Float, lean: Float) -> Pose {
        var p = Pose()
        let w = sin(t * 5.2), v = sin(t * 4.1 + 1)
        p.pelvis.x = rad(lean) * 0.6; p.spine.x = rad(lean) * 0.4; p.head.x = -rad(6)
        p.root.z = 0.6 * sin(t * 6)
        p.footL = V3(-7.5 + 1.6 * w, 3.0, 4.6 + 0.8 * v); p.footR = V3(-9.5 - 1.6 * w, -3.0, 6.2 - 0.8 * v)
        p.toeL = V2(-rad(32), 0.1); p.toeR = V2(-rad(38), -0.1)
        p.reach(left: V3(5, 13.5 + v, 40), right: V3(5, -13.5 - w, 40)); p.elbow = V2(0.9, 0.9)
        return p
    }
}
