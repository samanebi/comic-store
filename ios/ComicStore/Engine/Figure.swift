import simd

/// What John bought for himself, as it shows on his body. The numbers are the steps, 0 = not there.
struct Gear: Equatable { var shoes = 0, strength = 0, cap = 0, tie = 0, specs = 0, arm = 0, magnet = 0, tools = 0, watch = 0, suit = 0 }

/// How somebody looks.
struct Look: Equatable {
    enum Hair { case short, ponytail, bob, bun, long, curly, cap, beanie, bald, swept }
    enum Top { case hoodie, open, coat, tee, sweater }
    /// Something on the head for a special day or a special person.
    enum Hat { case top, crown, witch, antenna, ears, santa, horns, helmet }
    var skin = Ramp(0xf3b88b, 0xdba47c, 0xc39270, 0xa98366, 0x7e5d47)
    var hair = Ramp(0x7a5036, 0x6c452e, 0x543324, 0x472f23, 0x38241d)
    var top = Ramp(0xf85d48, 0xd44f3d, 0xba3e31, 0x90342c, 0x712c26)
    var legs = Ramp(0x537bb3, 0x456697, 0x375278, 0x2f4467, 0x253654)
    var shoes = Ramp(0xfffff0, 0xf2eada, 0xded7c9, 0xb4afa7, 0x8d8a86)
    var inner = Ramp(0xfffff0, 0xf2eada, 0xded7c9, 0xb4afa7, 0x8d8a86)
    var extra = Ramp(0xfdc132, 0xeaaa2e, 0xd1982a, 0xb7842b, 0x836126)      // backpack, cap, apron
    var hairStyle = Hair.short, topStyle = Top.hoodie
    var shortSleeves = false, shorts = false, backpack = false, glasses = false, moustache = false, tie = false, apron = false
    var strings = false
    var size: Float = 1                 // 0.7 is a child
    var speed: Float = 1, cycle: Float = 33          // floor units per walk cycle
    var bounce: Float = 1
    var cover: UInt32 = 0x2468b4        // colour of the comic they carry
    var gear = Gear()
    var hat: Hat?, cape = false, mask = false, shades = false          // costumes. The colour is `extra`
}

enum Held: Equatable { case none, box(Int), comic, book, stack, bag, broom, cup, sign, scanner, toy(Int), wrench, camera, page }

/// A living pixel figure: pose, blending, and everything that swings along.
final class Figure {
    var look: Look
    var held = Held.none
    private(set) var pose = Pose()
    private var offset = Pose() - Pose(), offsetT: Float = 1, offsetLen: Float = 0.22
    private var lastTarget = Pose(), fresh = true
    var yaw: Float                      // radians, on the store floor
    private var tail = V3.zero, tailV = V3.zero, lastHead: V3?          // hair, coat and bag follow late
    private var blinkIn: Float = 2, blink: Float = 0
    var lookAt: Float = 0               // extra head turn
    private var headTurn: Float = 0
    private(set) var spin: Float = 0, life: Float = 0       // the propeller, and a clock for everything else that moves by itself
    var flying: Float = 0               // 0 on the ground, 1 in the air
    var work: Float = 0                 // how far the steel arms reach out to the shelf
    /// Springs and wheels lift him off the floor a little.
    var heel: Float { [0, 0, 2.6, 2.7, 2.9, 4.4][min(5, look.gear.shoes)] }

    init(look: Look, yaw: Float) { self.look = look; self.yaw = yaw; blinkIn = Float.random(in: 0.5...4) }

    /// Call when the action changes: the old position melts into the new one instead of jumping.
    func blend(_ seconds: Float = 0.24) { offsetT = 0; offsetLen = seconds; pending = true }
    private var pending = false

    func update(_ target: Pose, dt: Float, velocity: V2, turnRate: Float) {
        if fresh { pose = target; fresh = false; pending = false; offsetT = 1 }
        if pending { offset = pose - target; pending = false }
        offsetT = min(1, offsetT + dt / offsetLen)
        let k = 1 - offsetT, w = k * k * (3 - 2 * k)
        pose = w > 0 ? target + offset * w : target
        spin = (spin + dt * (9 + 34 * flying)).truncatingRemainder(dividingBy: 2 * .pi)
        life += dt
        headTurn += (lookAt - headTurn) * (1 - exp(-dt * 9))
        blinkIn -= dt
        if blinkIn < 0 { blinkIn = Float.random(in: 1.6...5); blink = 0.13 }
        blink = max(0, blink - dt)
        // a soft spring, driven by how the body moves
        let s = Skeleton(pose), a = yaw + .pi / 4, c = cos(a), sn = sin(a), v = velocity * View3D.floor / look.size
        let fwdV = v.x * c + v.y * sn, sideV = v.x * sn - v.y * c
        let h = s.head, bob = lastHead.map { h - $0 } ?? .zero
        lastHead = h
        let want = V3(-fwdV * 0.045, -sideV * 0.045 + turnRate * 0.55, 0)
        if dt > 0 {
            let n = max(1, Int((dt / 0.009).rounded(.up))), d = dt / Float(n)
            tailV -= bob * 9
            for _ in 0..<n { tailV += ((want - tail) * 150 - tailV * 11) * d; tail += tailV * d }
            tail = simd_clamp(tail, V3(repeating: -5), V3(repeating: 5))
        }
    }

    // ------------------------------------------------------------------ drawing
    private enum R { static let skin = 0, hair = 1, top = 2, legs = 3, shoes = 4, inner = 5, extra = 6, card = 7, tape = 8, paper = 9, cover = 10, wood = 11, red = 12, dark = 13, blue = 14, yellow = 15, teal = 16, steel = 17, orange = 18 }
    private static let shared: [Ramp] = [
        Ramp(0xf2be80, 0xe5ac69, 0xc8904f, 0xa8773f, 0x85602f), Ramp(0xffe9b8, 0xffdc96, 0xe8c070, 0xd0a860, 0xa8834a), Ramp(0xfffdf6, 0xf2eada, 0xded7c9, 0xb4afa7, 0x8d8a86)]
    private static let fixed: [Ramp] = [
        Ramp(0xe9b36c, 0xd99a50, 0xb97d3c, 0x96642f, 0x714a22), Ramp(0xe0523f, 0xcf3f33, 0xa8322a, 0x842720, 0x5f1c18), Ramp(0x4b4e55, 0x383a44, 0x25262e, 0x1b1d25, 0x121317),
        Ramp(0x3a86d8, 0x2468b4, 0x1d5290, 0x173f70, 0x102c50), Ramp(0xffd257, 0xeab32f, 0xc99427, 0xa2761f, 0x775616), Ramp(0x2bb5ab, 0x1f9c93, 0x197c75, 0x135e59, 0x0d4340),
        Ramp(0xf4f7f9, 0xcfd6dc, 0xa3adb7, 0x77828e, 0x4c5663), Ramp(0xffb45c, 0xf2933a, 0xcf7226, 0xa2561c, 0x743b13)]
    private static let eye: UInt32 = 0x241a1a

    func draw(into cv: PixelCanvas) {
        var b = Builder(yaw: yaw)
        let k = look.size
        let s = Skeleton(pose), p = pose
        body(&b, s, p)
        if k != 1 {                                                     // children: the same body, smaller, with a bigger head
            for i in b.prims.indices { Self.scale(&b.prims[i], k) }
            for i in b.dots.indices { b.dots[i].p *= k }
        }
        for q in b.prims { cv.draw(q) }
        let l = look
        cv.finish([l.skin, l.hair, l.top, l.legs, l.shoes, l.inner, l.extra] + Self.shared + [Ramp.from(l.cover)] + Self.fixed, dots: b.dots)
    }
    private static func scale(_ p: inout Prim, _ k: Float) {
        p.c *= k; p.lo *= k; p.hi *= k
        p.inv = p.inv * M3(diagonal: V3(repeating: 1 / k))
    }

    private func body(_ b: inout Builder, _ s: Skeleton, _ p: Pose) {
        let l = look, child = l.size < 0.85
        // legs
        func leg(_ hip: V3, _ knee: V3, _ ankle: V3, _ toe: V2, _ part: UInt8, _ side: Float) {
            b.part = part
            b.limb(hip + V3(0, 0, 0.4), knee, 3.25, 2.75, R.legs, wide: 1.0)
            if l.shorts {
                let mid = knee + (ankle - knee) * 0.22
                b.limb(knee, mid, 3.0, 3.1, R.legs)
                b.part = part + 20
                b.limb(knee, ankle, 1.9, 1.5, R.skin)
                b.limb(ankle + V3(0, 0, 0.6), ankle + V3(0, 0, 2.2), 1.7, 1.7, R.inner)
            } else {
                b.limb(knee, ankle + (knee - ankle) * 0.16, 2.7, 2.35, R.legs)
            }
            b.part = part + 1
            let f = rotZ(toe.y) * V3(cos(toe.x), 0, sin(toe.x)), dn = rotZ(toe.y) * V3(sin(toe.x), 0, -cos(toe.x))
            let g = l.gear.shoes, shoe = [R.shoes, R.red, R.blue, R.yellow, R.red, R.teal][min(5, g)]
            b.limb(ankle + dn * 0.2 - f * 0.9, ankle + dn * 0.75 + f * 4.7, 2.35, 1.85, shoe, side: V3(0, 1, 0), wide: 1.05, thin: 0.95, light: 0.1)
            guard g > 0 else { return }
            let across = rotZ(toe.y) * V3(0, 1, 0)
            b.part = part + 14
            if g == 1 {                                              // runners: a thick white sole and a stripe
                b.limb(ankle + dn * 2.0 - f * 1.4, ankle + dn * 2.0 + f * 4.9, 1.0, 0.9, R.paper, side: across, wide: 2.1, thin: 0.8, light: 0.2)
                b.dot(ankle + f * 2.2 + across * (2.3 * side), across * side, 2, 1, 0xfffdf6, slack: 2.4)
            } else {
                b.limb(ankle + V3(0, 0, 0.6) + dn * 0.1, ankle + V3(0, 0, 3.4), 2.5, 2.5, shoe, light: 0.05)                                 // a higher boot
                b.limb(ankle + V3(0, 0, 3.6), ankle + V3(0, 0, 4.0), 2.6, 2.6, g == 2 ? R.yellow : R.paper)
            }
            if g == 2 {                                              // springs
                for (k, w) in [2.6, 3.6, 4.6].enumerated() { b.part = part + 14 + UInt8(k % 2); b.limb(ankle + dn * Float(w) + f * 0.1, ankle + dn * Float(w) + f * 3.2, 0.62, 0.62, R.steel, side: across, wide: 3.0, light: k % 2 == 0 ? 0.3 : -0.2) }
            }
            if g == 5 {                                              // nothing but light under the sole
                b.limb(ankle + dn * 2.4 - f * 1.4, ankle + dn * 2.4 + f * 4.9, 0.9, 0.9, R.steel, side: across, wide: 2.2)
                b.part = part + 15
                for x in [Float(-0.6), 3.8] { b.ball(ankle + dn * (4.2 + 0.4 * sin(life * 9 + x)) + f * x, V3(2.0, 2.0, 0.8), rotZ(toe.y), R.paper, flat: 0.7); b.dot(ankle + dn * 5.2 + f * x, V3(1, 0.3, 0), 2, 1, 0x7ff0e4, slack: 3) }
                return
            }
            if g >= 3 {                                              // skates: a rail and wheels
                b.limb(ankle + dn * 2.7 - f * 1.6, ankle + dn * 2.7 + f * 5.0, 0.8, 0.8, R.steel, side: across, wide: 1.6)
                b.part = part + 15
                for x in [Float(-1.5), 1.7, 4.9] { b.ball(ankle + dn * 4.0 + f * x, V3(1.55, 1.25, 1.55), rotZ(toe.y), g == 4 ? R.teal : R.dark, flat: 0.15); b.dot(ankle + dn * 4.0 + f * x + across * (1.3 * side), across * side, 1, 1, 0xfffdf6, slack: 2.2) }
            }
            if g == 4 {                                              // a jet at the heel
                b.part = part + 16
                b.limb(ankle - f * 1.8 + V3(0, 0, 2.2), ankle - f * 4.4 + V3(0, 0, 1.4), 1.3, 1.9, R.steel)
                b.ball(ankle - f * 5.4 + V3(0, 0, 1.1), V3(1.0 + 0.8 * (0.5 + 0.5 * sin(life * 31)), 1.2, 1.2), rotZ(toe.y), R.orange, flat: 0.6)
            }
        }
        leg(s.hipL, s.kneeL, s.ankleL, p.toeL, 10, 1)
        leg(s.hipR, s.kneeR, s.ankleR, p.toeR, 12, -1)

        // torso
        let up = s.rc * V3(0, 0, 1), side = s.rc * V3(0, 1, 0), fwd = s.rc * V3(1, 0, 0), pside = s.rp * V3(0, 1, 0)
        let low = s.pelvis + s.rp * V3(0, 0, l.topStyle == .hoodie ? -0.4 : 0.4), high = s.pelvis + up * 11.2
        b.part = 1
        let long = l.topStyle == .coat
        b.limb(low, high, l.topStyle == .hoodie ? 5.0 : 4.7, 5.25, R.top, side: simd_normalize(side + pside), wide: 1.32, thin: 0.92)
        b.limb(s.pelvis + up * 12.6 + side * 4.6, s.pelvis + up * 12.6 - side * 4.6, 3.3, 3.3, R.top, side: up, wide: 1, thin: 1.05)
        if !long { b.ball(s.pelvis + V3(0, 0, -0.6), V3(4.6, 6.1, 3.6), s.rp, R.legs) }
        switch l.topStyle {
        case .hoodie:
            b.part = 2
            b.ball(s.pelvis + up * 15.6 - fwd * 3.0, V3(3.6, 5.6, 3.0), s.rc, R.top, flat: 0.08)
            b.limb(s.pelvis + up * 15.4 + side * 3.2 + fwd * 1.4, s.pelvis + up * 15.4 - side * 3.2 + fwd * 1.4, 2.0, 2.0, R.top, side: up)
        case .open:
            b.part = 2
            b.ball(s.pelvis + up * 9.6 + fwd * 3.7, V3(1.7, 1.9, 6.4), s.rc, R.inner, flat: 0.2)
            b.part = 1
            b.limb(s.pelvis + up * 15.6 + side * 2.7 - fwd * 0.4, s.pelvis + up * 15.6 - side * 2.7 - fwd * 0.4, 2.1, 2.1, R.top, side: up)
        case .sweater, .tee:
            b.part = 1
            b.limb(s.pelvis + up * 15.0 + side * 2.4, s.pelvis + up * 15.0 - side * 2.4, 2.0, 2.0, R.top, side: up)
        case .coat:
            b.part = 1
            let hem = (s.kneeL + s.kneeR) * 0.5, drop = V3(hem.x * 0.55 + s.pelvis.x * 0.45, hem.y * 0.5 + s.pelvis.y * 0.5, max(8, s.pelvis.z - 19)) + V3(tail.x, tail.y, 0) * 0.55 - V3(0.8, 0, 0)
            let spread = 6.7 + min(1.8, abs(s.ankleL.x - s.ankleR.x) * 0.07)
            b.limb(low + V3(0, 0, 3), drop, 5.4, spread, R.top, side: pside, wide: 1.36, thin: 1.04, clip: SIMD4<Float>(0, 0, 1, simd_distance(low + V3(0, 0, 3), drop) * 0.99))
            b.part = 2
            b.ball(s.pelvis + up * 10.4 + fwd * 3.6, V3(1.7, 1.8, 5.4), s.rc, R.inner, flat: 0.2)
            b.part = 1
            b.limb(s.pelvis + up * 15.4 + side * 3.0 - fwd * 0.5, s.pelvis + up * 15.4 - side * 3.0 - fwd * 0.5, 2.4, 2.4, R.top, side: up)
        }
        if l.tie { b.dot(s.pelvis + up * 11.4 + fwd * 5.7, fwd, 1, 5, 0xa8322a, slack: 3) }
        if l.strings { for sd in [Float(2.0), -2.0] { b.dot(s.pelvis + up * 12.9 + side * sd + fwd * 5.2, fwd, 1, 3, 0xf2eada, slack: 3) } }
        if l.apron {
            b.part = 2
            b.limb(s.pelvis + up * 9 + fwd * 2.4, s.pelvis + s.rp * V3(2.6, 0, -7) + V3(tail.x * 0.3, 0, 0), 3.4, 4.2, R.extra, side: side, wide: 1.25, thin: 0.9)
        }
        if l.backpack {
            b.part = 3
            let lag = V3(tail.x * 0.12, tail.y * 0.16, tail.z * 0.35)
            b.limb(s.pelvis + up * 3.6 - fwd * 6.4 + lag, s.pelvis + up * 11.2 - fwd * 6.2 + lag, 3.5, 3.4, R.extra, side: side, wide: 1.35, thin: 0.95)
            b.limb(s.pelvis + up * 3.4 - fwd * 8.8 + lag, s.pelvis + up * 6.0 - fwd * 8.9 + lag, 1.9, 1.9, R.extra, side: side, wide: 1.5, thin: 0.9, light: -0.15)
        }
        gear(&b, s, p, up, side, fwd)
        if l.cape || l.gear.suit > 1 {
            let from = s.pelvis + up * 13.4 - fwd * 3.6, to = V3(s.pelvis.x - 6.5 + tail.x * 1.5, s.pelvis.y + tail.y * 1.4, max(4, s.pelvis.z - 15)) , knee = (from + to) / 2 - fwd * 2.4 + V3(tail.x, tail.y, 0) * 0.5
            b.part = 56
            let c = l.gear.suit > 1 ? R.red : R.extra
            b.limb(from, knee, 2.2, 3.2, c, side: side, wide: 2.3, thin: 0.42, light: 0.12); b.limb(knee, to, 3.2, 4.0, c, side: side, wide: 2.1, thin: 0.34)
        }
        if l.gear.suit > 0 { for (x, z) in [(-1, 1), (0, 1), (1, 1), (-1, 0), (0, 0), (1, 0), (0, -1)] as [(Float, Float)] { b.dot(s.pelvis + up * (10.6 + z * 1.25) + side * (x * 1.4) + fwd * 5.4, fwd, 1, 1, x == 0 && z == 0 ? 0xcf3f33 : 0xffdc62, slack: 4) } }
        // neck and head
        b.part = 5
        b.limb(s.neck - up * 1.6, s.head - V3(0, 0, 3), 2.0, 2.0, R.skin, light: -0.35)
        let hr = rotZ(headTurn) * s.rh, hs: Float = child ? 1.24 : 1, hc = s.head + V3(0, 0, child ? 1.4 : 0)
        func H(_ v: V3) -> V3 { hc + hr * (v * hs) }
        let hf = hr * V3(1, 0, 0), hl = hr * V3(0, 1, 0)
        b.part = 6
        b.ball(hc, V3(5.1, 4.8, 6.0) * hs, hr, R.skin, flat: 0.12)
        b.ball(H(V3(1.6, 0, -2.6)), V3(3.4, 3.7, 3.5) * hs, hr, R.skin, flat: 0.12)
        b.ball(H(V3(5.2, 0, -1.2)), V3(1.2, 0.9, 1.1) * hs, hr, R.skin, flat: 0.1)
        if l.hairStyle != .long && l.hairStyle != .bob { for sd in [Float(1), -1] { b.ball(H(V3(-0.4, 4.6 * sd, -0.8)), V3(1.1, 0.7, 1.5) * hs, hr, R.skin) } }
        hair(&b, l, H, hr, hs)
        // face
        let shut = blink > 0
        for sd in [Float(2.15), -2.15] {
            let q = H(V3(4.75, sd, 0.5)), n = simd_normalize(hf + hl * (sd * 0.13))
            b.dot(q, n, 1, shut ? 1 : 2, shut ? 0x7a4c38 : Self.eye, slack: 2.4)
            if p.brow < -0.4 { b.dot(q + V3(0, 0, 1.7), n, 1, 1, Self.eye, slack: 2.4) }
        }
        if l.glasses {
            for sd in [Float(2.9), 1.3, -1.3, -2.9] { b.dot(H(V3(4.9 - abs(sd) * 0.12, sd, 0.6)), simd_normalize(hf + hl * (sd * 0.12)), 1, 2, 0x1b1d25, slack: 2.6) }
            b.dot(H(V3(5.3, 0, 0.9)), hf, 1, 1, 0x1b1d25, slack: 2.6)
        }
        if l.gear.specs > 0 {                                              // round glasses that glow
            for sd in [Float(2.2), -2.2] {
                let q = H(V3(4.9, sd, 0.7)), n = simd_normalize(hf + hl * (sd * 0.13))
                b.dot(q + V3(0, 0, 0.9), n, 3, 4, 0x1b1d25, slack: 2.8); b.dot(q + V3(0, 0, 0.1) + hl * 0.1, n, 2, 2, l.gear.specs > 1 ? 0xff7ab4 : 0x7ff0e4, slack: 2.8)
            }
            b.dot(H(V3(5.4, 0, 0.9)), hf, 1, 1, 0x1b1d25, slack: 2.6)
        }
        if l.mask || l.gear.suit > 0 && l.gear.specs == 0 { b.part = 7; b.ball(H(V3(1.0, 0, 0.7)), V3(4.35, 4.75, 1.7) * hs, hr, l.gear.suit > 0 ? R.blue : R.extra, flat: 0.05); for sd in [Float(2.15), -2.15] { b.dot(H(V3(5.6, sd, 0.7)), simd_normalize(hf + hl * (sd * 0.13)), 1, 1, 0xfffdf6, slack: 3) } }
        if l.shades { for sd in [Float(2.2), -2.2] { b.dot(H(V3(5.0, sd, 0.7)), simd_normalize(hf + hl * (sd * 0.13)), 3, 2, 0x1b1d25, slack: 3) }; b.dot(H(V3(5.4, 0, 1.2)), hf, 2, 1, 0x1b1d25, slack: 3) }
        if let hat = l.hat { wear(hat, &b, H, hr, hs, hl) }
        if l.gear.cap > 0 {                                                // the propeller keeps turning
            b.part = 9
            b.ball(H(V3(-0.6, 0, 2.6)), V3(5.95, 5.85, 5.7), hr, R.yellow, clip: SIMD4<Float>(0.18, 0, -1, 0.02))
            b.limb(H(V3(3.6, 0, 2.9)), H(V3(7.2, 0, 2.3)), 1.0, 0.8, R.red, side: hl, wide: 3.4)
            b.part = 7
            b.limb(H(V3(-0.6, 0, 7.6)), H(V3(-0.6, 0, 11.4)), 0.6, 0.6, R.steel)
            b.part = 6
            for (n, a) in (l.gear.cap > 1 ? [spin, spin + .pi, spin * -1 + 1.2, spin * -1 + 1.2 + .pi] : [spin, spin + .pi]).enumerated() { let z = V3(0, 0, n > 1 ? 2.4 : 0); let d = hr * V3(cos(a), sin(a), 0); b.limb(H(V3(-0.6, 0, 11.6) + z), H(V3(-0.6, 0, 11.6) + z) + d * (7.2 + 2.4 * flying), 0.8, 1.3, n > 1 ? R.blue : R.red, side: hr * V3(-sin(a), cos(a), 0), wide: 1.5, thin: 0.6, light: 0.2) }
            b.ball(H(V3(-0.6, 0, l.gear.cap > 1 ? 14.6 : 12.1)), V3(repeating: 1.2), hr, R.yellow, flat: 0.2)
        }
        if l.moustache { b.part = 7; b.ball(H(V3(4.5, 0, -3.0)), V3(1.5, 2.9, 1.0) * hs, hr, R.hair, flat: 0.1) }
        if p.mouth > 0.35 { b.dot(H(V3(5.0, 0.5, -3.0)), hf, 2, 2, 0xa8322a, slack: 2.6) }

        // arms and hands
        func arm(_ sh: V3, _ el: V3, _ ha: V3, _ part: UInt8, _ sd: Float) {
            b.part = part
            let sleeve = l.topStyle == .hoodie || l.topStyle == .coat ? Float(2.75) : 2.5
            b.limb(sh, l.shortSleeves ? sh + (el - sh) * 0.72 : el, sleeve + 0.25, sleeve - 0.1, R.top)
            let d = simd_normalize(ha - el)
            if l.shortSleeves {
                b.part = part + 1
                b.limb(sh + (el - sh) * 0.6, el, 1.75, 1.65, R.skin)
                b.limb(el, ha, 1.65, 1.3, R.skin)
            } else {
                let cuff = ha - d * (l.topStyle == .hoodie ? 3.8 : 2.2)
                b.limb(el, cuff, sleeve - 0.15, sleeve - 0.5, R.top)
                b.part = part + 1
                b.limb(cuff, ha, 1.45, 1.4, R.skin)
            }
            b.ball(ha + d * 1.0, V3(1.65, 1.65, 1.75), matrix_identity_float3x3, R.skin)
            if l.gear.strength > 0 {                                   // big padded gloves
                b.part = part + 1
                b.ball(ha + d * 0.8, V3(2.5, 2.5, 2.5), matrix_identity_float3x3, R.orange, flat: 0.05)
                b.limb(ha - d * 2.6, ha - d * 1.4, 2.35, 2.35, R.yellow)
            }
            if l.gear.watch > 0, sd > 0 { b.part = part + 2; b.limb(ha - d * 3.4, ha - d * 2.0, 2.3, 2.3, R.dark); let o = V3(0.4, 1, 0.5) * sd; b.ball(ha - d * 2.7 + o * 1.7, V3(1.5, 1.2, 1.5), matrix_identity_float3x3, l.gear.watch > 1 ? R.yellow : R.steel, flat: 0.3); b.dot(ha - d * 2.7 + o * 3.4, V3(0.4, 1, 0.3), 1, 1, sin(life * 4) > 0 ? 0x7ff0e4 : 0xfffdf6, slack: 4) }
            if l.gear.arm > 0, sd < 0 { b.part = part + 2; b.limb(el + d * 2.4, el + d * 6.4, 3.1, 3.1, R.steel); b.limb(el + d * 4.0, el + d * 4.8, 3.4, 3.4, l.gear.arm > 1 ? R.red : R.orange) }
        }
        arm(s.shL, s.elL, s.handL, 30, 1)
        arm(s.shR, s.elR, s.handR, 33, -1)
        hold(&b, s, p, fwd, up)
    }

    /// Belt, mechanical arms, tie and magnet.
    private func gear(_ b: inout Builder, _ s: Skeleton, _ p: Pose, _ up: V3, _ side: V3, _ fwd: V3) {
        let g = look.gear
        if g.tie > 0 {                                                 // a bow tie that turns like a wheel
            let c = s.pelvis + up * 12.6 + fwd * 5.4, a = life * 5, d = side * cos(a) + up * sin(a), m = g.tie > 2 ? [R.teal, R.yellow, R.red, R.blue][Int(life * 5) % 4] : g.tie > 1 ? R.yellow : R.red
            b.part = 4
            for k in [Float(1), -1] { b.limb(c + d * (0.6 * k), c + d * (3.3 * k), 0.7, 1.7, m, light: 0.15) }
            b.ball(c + fwd * 0.6, V3(repeating: 1.1), s.rc, g.tie > 1 ? R.red : R.yellow, flat: 0.2)
        }
        if g.strength > 1 {                                            // the power belt
            b.part = 4
            b.limb(s.pelvis + up * 1.2, s.pelvis + up * 3.0, 5.5, 5.5, R.dark, side: side, wide: 1.34, thin: 0.98, clip: SIMD4<Float>(0, 0, 1, 2.6))
            b.part = 7
            b.box(s.pelvis + up * 2.0 + fwd * 5.6, V3(0.9, 2.1, 1.7), s.rc, R.yellow, flat: 0.1)
            b.dot(s.pelvis + up * 2.3 + fwd * 6.8, fwd, 2, 1, sin(life * 6) > 0 ? 0x7ff0e4 : 0x1f9c93, slack: 3)
        }
        if g.magnet > 0 {                                              // on the hip
            let c = s.pelvis + side * -6.6 - up * 0.6 + V3(tail.x * 0.1, tail.y * 0.1, 0)
            b.part = 7
            b.limb(c + fwd * 1.8 - V3(0, 0, 2.2), c + fwd * 1.8 + V3(0, 0, 0.8), 1.0, 1.1, R.red); b.limb(c - fwd * 1.8 - V3(0, 0, 2.2), c - fwd * 1.8 + V3(0, 0, 0.8), 1.0, 1.1, R.red)
            b.limb(c + fwd * 1.8 + V3(0, 0, 1.4), c - fwd * 1.8 + V3(0, 0, 1.4), 1.2, 1.2, g.magnet > 1 ? R.yellow : R.red)
            b.ball(c + fwd * 1.8 - V3(0, 0, 3.2), V3(1.1, 1.1, 1.0), s.rp, R.paper, flat: 0.2); b.ball(c - fwd * 1.8 - V3(0, 0, 3.2), V3(1.1, 1.1, 1.0), s.rp, R.paper, flat: 0.2)
        }
        if g.tools > 0 {                                               // a wrench and a screwdriver at the belt
            let c = s.pelvis + side * 6.4 - up * 0.4 + V3(tail.x * 0.1, tail.y * 0.1, 0)
            b.part = 8
            b.box(c, V3(2.2, 1.3, 2.2), s.rp, R.wood); b.part = 9; b.limb(c + V3(0.9, 0.3, 1), c + V3(0.9, 0.3, 4.6), 0.6, 0.6, R.steel); b.ball(c + V3(0.9, 0.3, 5), V3(1.2, 0.8, 1.2), s.rp, R.steel); b.limb(c + V3(-1, 0.3, 1), c + V3(-1, 0.3, 4), 0.7, 0.7, g.tools > 1 ? R.yellow : R.red)
        }
        if g.cap > 2 {                                                 // two bottles of comet fuel
            for sd in [Float(1), -1] {
                let c = s.pelvis + up * 6 - fwd * (g.strength > 2 ? 8.6 : 7) + side * (3.3 * sd)
                b.part = sd > 0 ? 57 : 58
                b.limb(c - up * 3, c + up * 4, 2.3, 2.3, R.paper); b.ball(c + up * 5.4, V3(2.3, 2.3, 2.6), s.rc, R.red); b.limb(c - up * 4.6, c - up * 3.4, 2.4, 1.5, R.dark)
                if flying > 0.1 { b.part = 59; b.limb(c - up * 5, c - up * (8 + 3 * flying + 1.6 * sin(life * 37 + sd)), 1.9, 0.5, R.orange, light: 0.6) }
            }
        }
        guard g.strength > 2 else { return }                           // two steel arms on his back
        let back = s.pelvis + up * 9.6 - fwd * 5.4
        b.part = 3
        b.limb(back - up * 3.4, back + up * 2.6, 3.0, 2.9, R.steel, side: side, wide: 1.5, thin: 0.9)
        b.dot(back - fwd * 3.2 + up * 0.8, -fwd, 2, 2, 0xcf3f33, slack: 3)
        let busy: Bool
        switch held { case .box, .stack: busy = true; default: busy = false }
        for sd in [Float(1), -1] {
            let root = back + up * 2.2 + side * (3.4 * sd), hand = sd > 0 ? s.handL : s.handR
            let idle = s.chest + side * ((14.5 + tail.y * 0.3 * sd) * sd) + V3(0, 0, 7 + 0.8 * sin(life * 1.9 + sd)) + V3(-6.5 - tail.x * 0.4, 0, 0)
            let shelf = s.chest + fwd * (17 + 3.5 * sin(life * 13 + sd * 1.6)) + side * ((5.5 + 2 * cos(life * 6)) * sd) + up * (-6 + 13 * sin(life * 6.5 + sd * 1.6))
            let rest = busy ? hand + side * (3.2 * sd) + V3(1.5, 0, 6.5) : idle, goal = rest + (shelf - rest) * work
            let (el, tip) = Skeleton.joint(root, goal, 13, 12.5, side * sd + up * 1.5 - fwd * 0.4), d = simd_normalize(tip - el)
            b.part = sd > 0 ? 50 : 53
            b.limb(root, el, 1.7, 1.4, R.steel)
            b.ball(el, V3(repeating: 2.3), s.rc, g.strength > 3 ? R.yellow : R.orange, flat: 0.1)
            b.part = sd > 0 ? 51 : 54
            b.limb(el, tip - d * 1.5, 1.4, 1.3, R.steel)
            b.part = sd > 0 ? 52 : 55
            b.ball(tip - d * 1.2, V3(repeating: 1.9), s.rc, R.dark)
            for k in [Float(1), -1] { let o = simd_normalize(simd_cross(d, V3(0.2, 0.1, 1))) * k; b.limb(tip - d * 0.6 + o * 1.0, tip + d * 2.2 + o * 2.4, 0.95, 0.8, R.orange); b.limb(tip + d * 2.2 + o * 2.4, tip + d * 4.2 + o * 1.0, 0.8, 0.6, R.orange) }
        }
    }

    private func wear(_ hat: Look.Hat, _ b: inout Builder, _ H: (V3) -> V3, _ hr: M3, _ hs: Float, _ hl: V3) {
        let up = hr * V3(0, 0, 1)
        b.part = 9
        switch hat {
        case .top:
            b.ball(H(V3(-0.6, 0, 4.6)), V3(8, 8, 1.1) * hs, hr, R.dark); b.part = 7; b.box(H(V3(-0.6, 0, 8.8)), V3(4.1, 4.1, 4) * hs, hr, R.dark); b.part = 9; b.box(H(V3(-0.6, 0, 6.2)), V3(4.4, 4.4, 1) * hs, hr, R.extra)
        case .crown:
            b.ball(H(V3(-0.6, 0, 5.4)), V3(5.2, 5.2, 2) * hs, hr, R.yellow); for k in 0..<5 { let a = Float(k) * 1.2566; b.limb(H(V3(-0.6 + cos(a) * 4.6, sin(a) * 4.6, 7)), H(V3(-0.6 + cos(a) * 5, sin(a) * 5, 10)), 1.3 * hs, 0.3, R.yellow) }
            b.dot(H(V3(5.2, 0, 6.2)), hr * V3(1, 0, 0), 1, 1, 0xcf3f33, slack: 4)
        case .witch:
            b.ball(H(V3(-0.6, 0, 4.4)), V3(8.8, 8.8, 1.2) * hs, hr, R.dark); b.part = 7; b.limb(H(V3(-0.6, 0, 6.4)), H(V3(-1.4, 0, 11)), 4 * hs, 2.2 * hs, R.dark); b.limb(H(V3(-1.4, 0, 11)), H(V3(-3.4, 0, 16)), 2.2 * hs, 0.4, R.dark); b.part = 9; b.box(H(V3(-0.6, 0, 6)), V3(4.2, 4.2, 0.8) * hs, hr, R.orange)
        case .antenna:
            for sd in [Float(1), -1] { b.limb(H(V3(-0.6, 2 * sd, 6)), H(V3(0, 4 * sd, 11.4)), 0.5, 0.5, R.dark); b.ball(H(V3(0, 4.1 * sd, 12.2)), V3(repeating: 1.5 * hs), hr, R.extra, flat: 0.3) }
        case .ears:
            for sd in [Float(1), -1] { b.limb(H(V3(-0.6, 3.6 * sd, 5)), H(V3(-0.6, 4.6 * sd, 10.4)), 2.5 * hs, 0.4, R.extra); b.dot(H(V3(1.6, 3.9 * sd, 7)), hr * V3(1, 0, 0), 1, 2, 0xf7c4d2, slack: 4) }
        case .santa:
            b.limb(H(V3(-0.6, 0, 3.6)), H(V3(-0.6, 0, 4.8)), 5.9 * hs, 5.9 * hs, R.paper); b.part = 7; b.limb(H(V3(-0.6, 0, 5)), H(V3(-4, 1.4, 11.4)), 5.4 * hs, 1.4, R.red); b.part = 9; b.ball(H(V3(-5, 2, 11)), V3(repeating: 1.9 * hs), hr, R.paper)
        case .horns:
            for sd in [Float(1), -1] { b.limb(H(V3(0, 3 * sd, 5.4)), H(V3(0.6, 5.4 * sd, 8)), 1.5 * hs, 1, R.red); b.limb(H(V3(0.6, 5.4 * sd, 8)), H(V3(1, 5 * sd, 10.8)), 1, 0.3, R.red) }
        case .helmet:
            b.ball(H(V3(-0.4, 0, 0.6)), V3(6.9, 6.8, 7.6) * hs, hr, R.paper, clip: SIMD4<Float>(0.9, 0, -0.1, 0.42)); b.limb(H(V3(0, 0, -6.4)), H(V3(0, 0, -5)), 6.2 * hs, 6.2 * hs, R.steel); b.ball(H(V3(-0.6, 5.6, 6)), V3(repeating: 1.2), hr, R.red)
        }
        _ = up
    }

    private func hair(_ b: inout Builder, _ l: Look, _ H: (V3) -> V3, _ hr: M3, _ hs: Float) {
        b.part = 8
        let face = SIMD4<Float>(0.86, 0, -0.62, 0.33)              // cuts the face free
        func cap(_ grow: Float, _ z: Float = 1.0, _ clip: SIMD4<Float>) { b.ball(H(V3(-0.6, 0, z)), V3(5.6, 5.5, 6.1) * grow * hs, hr, R.hair, clip: clip) }
        switch l.hairStyle {
        case .short:
            cap(1, 1.1, face)
            b.ball(H(V3(2.6, 0.8, 5.0)), V3(3.0, 4.2, 2.0) * hs, hr, R.hair, flat: 0.1)
        case .swept:
            cap(1.02, 1.2, face)
            b.ball(H(V3(2.4, -0.6, 5.0)), V3(3.4, 4.5, 2.2) * hs, hr, R.hair, flat: 0.12)
            b.ball(H(V3(-3.4, 0, -0.6)), V3(2.8, 4.6, 3.8) * hs, hr, R.hair)
        case .ponytail, .bun:
            cap(1.02, 1.1, face)
            b.ball(H(V3(2.4, 1.0, 4.9)), V3(3.0, 4.1, 1.9) * hs, hr, R.hair, flat: 0.08)
            b.part = 9
            let root = H(V3(-5.6, 0, 3.0))
            if l.hairStyle == .bun { b.ball(root + V3(-0.4, 0, 1.6), V3(3.0, 3.0, 2.8) * hs, hr, R.hair, flat: 0.1); break }
            let t = tail, m = root + hr * V3(-2.6, 0, -2.8) + t * 0.45, e = root + hr * V3(-2.4, 0, -9.6) + t * 1.15
            b.ball(root, V3(1.9, 1.9, 1.9) * hs, hr, R.extra)
            b.limb(root + hr * V3(-0.8, 0, 0), m, 2.0, 2.4, R.hair)
            b.limb(m, e, 2.4, 0.9, R.hair)
        case .bob:
            cap(1.05, 0.9, SIMD4<Float>(0.95, 0, -0.32, 0.45))
            b.limb(H(V3(-1.2, 0, 0)), H(V3(-1.4, 0, -4.4)) + tail * 0.15, 5.4 * hs, 5.0 * hs, R.hair, side: hr * V3(0, 1, 0), wide: 1.08, thin: 0.92, clip: SIMD4<Float>(0.6, 0, 0, 1.6))
            b.ball(H(V3(3.0, 0, 4.4)), V3(2.6, 4.4, 1.9) * hs, hr, R.hair, flat: 0.1)
        case .long:
            cap(1.05, 1.0, SIMD4<Float>(0.95, 0, -0.32, 0.45))
            b.ball(H(V3(2.8, 0.6, 4.6)), V3(2.6, 4.2, 1.8) * hs, hr, R.hair, flat: 0.1)
            b.part = 9
            b.limb(H(V3(-3.0, 0, 1)), H(V3(-4.4, 0, -11)) + tail * 0.7, 4.2 * hs, 3.2 * hs, R.hair, side: hr * V3(0, 1, 0), wide: 1.25, thin: 0.75)
        case .curly:
            for (x, y, z, r) in [(-1, 0, 3.4, 6.0), (-3.4, 3.2, 1.4, 4.2), (-3.4, -3.2, 1.4, 4.2), (1.6, 3.0, 5.4, 3.4), (1.6, -3.0, 5.4, 3.4), (-4.6, 0, -1.0, 4.0), (2.6, 0, 6.4, 3.0)] as [(Float, Float, Float, Float)] {
                b.ball(H(V3(x, y, z)), V3(repeating: r * hs), hr, R.hair, clip: SIMD4<Float>(0, 0, 0, 1))
            }
        case .cap:
            cap(0.98, 0.4, SIMD4<Float>(0.8, 0, 0.4, 0.05))
            b.part = 9
            b.ball(H(V3(-0.4, 0, 1.9)), V3(5.8, 5.6, 5.4) * hs, hr, R.extra, clip: SIMD4<Float>(0, 0, -1, 0.05))
            b.limb(H(V3(-4.4, 1.6, 2.0)), H(V3(-9.0, 0.9, 1.0)), 1.0, 0.8, R.extra, side: hr * V3(0, 1, 0), wide: 3.2, light: -0.1)
            b.limb(H(V3(-4.4, -1.6, 2.0)), H(V3(-9.0, -0.9, 1.0)), 1.0, 0.8, R.extra, side: hr * V3(0, 1, 0), wide: 3.2, light: -0.1)
        case .beanie:
            cap(1.0, 0.4, face)
            b.part = 9
            b.ball(H(V3(-0.5, 0, 2.2)), V3(5.9, 5.8, 6.2) * hs, hr, R.extra, clip: SIMD4<Float>(0.25, 0, -1, 0.0))
            b.ball(H(V3(-1.6, 0, 8.8)), V3(repeating: 1.9 * hs), hr, R.extra, flat: 0.2)
        case .bald:
            b.ball(H(V3(-2.2, 0, -0.6)), V3(4.0, 5.3, 3.4) * hs, hr, R.hair, clip: SIMD4<Float>(0.7, 0, 0.7, 0.3))
        }
    }

    private func hold(_ b: inout Builder, _ s: Skeleton, _ p: Pose, _ fwd: V3, _ up: V3) {
        let mid = (s.handL + s.handR) * 0.5
        b.part = 40
        switch held {
        case .none: break
        case .box(let n):
            let r = rotY(p.spine.x * 0.5), c = mid + r * V3(2.8, 0, 3.4)
            b.box(c, V3(8.2, 9.4, 7.0), r, R.card)
            b.part = 41
            b.box(c + r * V3(0, 0, 0.1), V3(8.3, 1.5, 7.1), r, R.tape)
            b.box(c + r * V3(0.1, 3.4, -4.4), V3(8.3, 3.0, 1.5), r, R.red)
            if n == 0 { b.box(c + r * V3(0, 0, 6.9), V3(7.0, 8.2, 0.4), r, R.dark) }
        case .book:
            let c = mid + V3(0.9, 0, 2.6), r = rotY(rad(-34))
            for sd in [Float(1), -1] {
                let q = r * rotZ(rad(-16 * sd))
                b.part = 40
                b.box(c + r * V3(0, 2.6 * sd, 0), V3(0.5, 2.8, 4.1), q, R.cover)
                b.part = 41
                b.box(c + r * V3(-0.6, 2.5 * sd, 0.1), V3(0.3, 2.4, 3.6), q, R.paper)
                b.box(c + r * V3(0.25, 2.7 * sd, 2.5), V3(0.5, 2.0, 0.9), q, R.yellow)
            }
        case .comic:
            let c = s.handR + V3(1.2, 0.8, 2.0), r = rotZ(0.35) * rotY(rad(-14))
            b.box(c, V3(0.7, 3.0, 4.3), r, R.cover)
            b.part = 41
            b.box(c + r * V3(0.3, 0, 2.4), V3(0.6, 2.4, 1.0), r, R.yellow); b.ball(c + r * V3(0.7, 0, -0.8), V3(0.5, 1.6, 1.8), r, R.paper)
        case .stack:
            let c = mid + V3(1.8, 0, 1.4)
            for (i, m) in [R.red, R.paper, R.blue, R.yellow].enumerated() { b.part = UInt8(40 + i); b.box(c + V3(0, i % 2 == 0 ? 0.3 : -0.2, Float(i) * 1.35), V3(3.6, 5.4, 0.68), rotZ(Float(i % 2) * 0.06), m) }
        case .bag:
            let c = s.handL + V3(tail.x * 0.35, tail.y * 0.35, -6.2)
            b.box(c, V3(1.9, 3.8, 4.8), rotY(-tail.x * 0.05) * rotX(tail.y * 0.05), R.paper)
            b.part = 41
            b.box(c, V3(2.0, 1.6, 1.6), rotY(-tail.x * 0.05), R.red)
            b.part = 42
            b.limb(s.handL, c + V3(0, 2, 4.6), 0.5, 0.5, R.dark); b.limb(s.handL, c + V3(0, -2, 4.6), 0.5, 0.5, R.dark)
        case .broom:
            let d = simd_normalize(s.handL - s.handR + V3(0.001, 0, 0)), low = s.handL + d * max(4, (s.handL.z - 3) / max(0.2, -d.z)), top = s.handR - d * 4
            b.limb(top, low, 0.8, 0.8, R.wood)
            b.part = 41
            b.box(low + V3(0, 0, 0.6), V3(1.4, 4.6, 0.9), matrix_identity_float3x3, R.red)
            b.box(low + V3(0.3, 0, -1.6), V3(1.8, 5.0, 1.8), rotY(-0.25), R.yellow)
        case .toy(let k):                                              // a small hero in the hand
            let c = s.handR + V3(1.4, 0.6, -0.4), suit = [R.red, R.yellow, R.cover][k % 3]
            b.limb(c, c + V3(0, 0, 3.4), 1.3, 1.7, suit); b.limb(c + V3(-1.4, 0, 3.6), c + V3(-2.2, 0, -0.6), 1.1, 1.8, [R.yellow, R.red, R.paper][k % 3], side: V3(0, 1, 0), wide: 1.1, thin: 0.4)
            b.part = 41
            b.ball(c + V3(0.2, 0, 5.6), V3(repeating: 1.7), matrix_identity_float3x3, R.paper)
        case .cup:
            b.limb(s.handR + V3(1.2, 0.6, -0.8), s.handR + V3(1.2, 0.6, 2.8), 1.3, 1.7, R.paper)
        case .scanner:
            let c = s.handR + V3(1.4, 0, 0.6)
            b.limb(c - V3(0.4, 0, 2.2), c + V3(0.2, 0, 1.2), 1.0, 1.1, R.dark)
            b.part = 41
            b.box(c + V3(1.6, 0, 2.4), V3(3.0, 1.5, 1.4), rotY(0.15), R.yellow); b.box(c + V3(4.6, 0, 2.0), V3(0.6, 1.7, 1.5), rotY(0.15), R.red, flat: 0.3)
        case .sign:
            break
        case .wrench:
            let c = s.handR
            b.limb(c - V3(0, 0, 2), c + V3(1.6, 0, 6), 0.8, 0.8, R.steel); b.part = 41; b.ball(c + V3(1.9, 0, 7.4), V3(1.2, 1.9, 1.9), matrix_identity_float3x3, R.steel); b.dot(c + V3(3.2, 0, 8), fwd, 1, 2, 0x25262e, slack: 3)
        case .camera:
            let c = mid + V3(2, 0, 3)
            b.box(c, V3(2, 3.6, 2.6), matrix_identity_float3x3, R.dark); b.part = 41; b.limb(c + V3(2, 0, 0), c + V3(4.4, 0, 0), 1.7, 1.9, R.steel); b.dot(c + V3(2.2, 2.4, 1.8), fwd, 1, 1, sin(life * 8) > 0 ? 0xff4a3a : 0x5f1c18, slack: 3)
        case .page:
            b.box(mid + V3(2, 0, 3), V3(0.3, 3, 4), rotY(rad(-30)), R.paper)
        }
    }
}
