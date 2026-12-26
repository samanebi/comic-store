import simd

/// Everything people can do while they stand somewhere. t is in seconds since the action began.
enum Act: Equatable {
    case idle, carryIdle, comicIdle, browse, take, read, sitRead, pay, shrug, ask, angry, cheer
    case putDown, stockHigh, stockLow, serve, give, wave, levelUp, sweep, talk, point, tinker, lookAround, aim, sort, stash, phone

    /// Length of one pass in seconds. nil means it goes on until something else happens.
    var length: Float? {
        switch self {
        case .take: 0.95
        case .pay: 0.8
        case .shrug: 1.0
        case .ask: 1.5
        case .cheer: 2.0
        case .putDown: 0.62
        case .stockHigh, .stockLow: 1.05
        case .serve: 1.45
        case .give: 0.75
        case .wave: 1.1
        case .levelUp: 1.5
        case .talk: 1.4
        case .point: 1.3
        case .lookAround: 1.9
        case .stash, .phone: 1.5
        default: nil
        }
    }
}

enum Actions {
    static let rest = Pose()
    static func osc(_ t: Float, _ hz: Float, _ ph: Float = 0) -> Float { sin((t * hz + ph) * 2 * .pi) }

    /// Quiet life in a standing body: breathing and a slow change of weight.
    static func alive(_ p: Pose, _ t: Float, _ k: Float = 1) -> Pose {
        var q = p
        let br = osc(t, 0.27), sw = osc(t, 0.085, 0.1)
        q.root.z += (br * 0.28 - 0.25) * k
        q.root.y += sw * 0.8 * k
        q.pelvis.y += sw * rad(1.6) * k; q.spine.y -= sw * rad(2.2) * k
        q.spine.x += br * rad(0.8) * k
        q.handL.z -= br * 0.2 * k; q.handR.z -= br * 0.2 * k
        q.head.z += osc(t, 0.07, 0.3) * rad(7) * k
        return q
    }

    static func carry(_ p: Pose) -> Pose {
        var q = p
        q.spine.x -= rad(5); q.spine.z *= 0.25; q.pelvis.z *= 0.6
        q.reach(left: V3(8.8 + q.root.x, 9.0, 29.5 + q.root.z), right: V3(8.8 + q.root.x, -9.0, 29.5 + q.root.z))
        q.elbow = V2(0.5, 0.5)
        return q
    }
    /// A comic in the right hand, held against the chest.
    static func withComic(_ p: Pose) -> Pose {
        var q = p
        let s = Skeleton.shoulders(q).1
        q.handR = s + V3(7.4, 2.6, -9.5) - s
        q.elbow.y = 0.25
        return q
    }

    static func pose(_ a: Act, _ t: Float, held: Held) -> Pose {
        switch a {
        case .idle: return alive(rest, t)
        case .carryIdle: return carry(alive(rest, t, 0.8))
        case .comicIdle: return withComic(alive(rest, t))
        case .browse:
            // looks along the shelf, hand to the chin, leans in now and then
            var p = alive(rest, t)
            let look = osc(t, 0.19), low = smooth(0.2, 0.8, osc(t, 0.11, 0.6))
            p.head = V3(rad(4 + 16 * low), 0, rad(26) * look)
            p.spine.z = rad(8) * look
            p.lean(5 + 12 * low, bend: 1.5 * low)
            p.reach(right: V3(7.5 + low, -1.2, 44 - 3.5 * low))
            p.reach(left: V3(4.2, 3.0, 32.5 - 2 * low))
            p.elbow = V2(0.6, 0.3)
            return p
        case .take:
            let up = rest.with { $0.lean(9); $0.reach(right: V3(17.5, -2, 43)); $0.head.x = -rad(6) }
            let got = rest.with { $0.lean(2); $0.reach(right: V3(9, -1, 38)); $0.head.x = rad(12) }
            return keys(t, [(0, rest), (0.34, up), (0.46, up), (0.80, got), (0.95, withComic(rest))])
        case .read: return reading(t, sit: false)
        case .sitRead: return reading(t, sit: true)
        case .pay:
            let out = withComic(rest).with { $0.lean(12); $0.reach(right: V3(17, -1, 33)); $0.head.x = rad(12) }
            return keys(t, [(0, withComic(rest)), (0.34, out), (0.5, out), (0.8, rest)])
        case .shrug:
            let up = rest.with { $0.root.z = -0.6; $0.reach(left: V3(7.5, 14, 37), right: V3(7.5, -14, 37)); $0.elbow = V2(0.1, 0.1); $0.head = V3(rad(4), rad(9), 0); $0.handL.z += 2; $0.handR.z += 2 }
            return keys(t, [(0, rest), (0.28, up), (0.62, up), (1.0, rest)])
        case .ask:
            let a = rest.with { $0.reach(right: V3(5, -9.5, 60)); $0.elbow.y = 0.6; $0.head.x = -rad(5); $0.spine.y = rad(3) }
            let m = rest.with { $0.reach(right: V3(12, -12, 42)); $0.elbow.y = 0.5 }
            var p = keys(t, [(0, rest), (0.15, m), (0.34, a), (1.13, a), (1.31, m), (1.5, rest)])
            p.handR.y += osc(t, 2.4) * 1.5 * smooth(0.25, 0.4, t) * (1 - smooth(1.05, 1.25, t))
            return p
        case .angry:
            var p = rest
            p.spine.x = rad(4); p.brow = -1
            p.reach(left: V3(6.4, -3.2, 38.5), right: V3(7.2, 3.4, 36.6))
            p.elbow = V2(1.1, 1.1)
            p.footR = V3(3.2, -4.6, 0); p.toeR = V2(rad(17) * max(0, osc(t, 2.1)), -0.35)
            p.head = V3(rad(3) + rad(2) * osc(t, 2.1), 0, rad(14) * osc(t, 0.23))
            p.root.y = 1.0
            return p
        case .cheer:
            let k = smooth(0, 0.22, t) * (1 - smooth(1.7, 2.0, t)), b = abs(osc(t, 1.25))
            let up = rest.with { $0.reach(left: V3(3, 11, 61), right: V3(3, -11, 61)); $0.elbow = V2(0.9, 0.9); $0.mouth = 1; $0.head.x = -rad(10) }
            var p = Pose.mix(rest, up, k)
            let arc = sin(.pi * k) * 9
            p.handL.x += arc; p.handR.x += arc; p.handL.y += arc * 0.6; p.handR.y -= arc * 0.6
            p.hop = 5.5 * b * k
            p.root.z -= 2.0 * (1 - b) * k
            p.handL.z += osc(t, 2.5) * 1.6 * k; p.handR.z += osc(t, 2.5, 0.25) * 1.6 * k
            return p

        case .putDown:
            return keys(t, [(0, carry(rest)), (0.36, floorReach(8.6, 7)), (0.62, floorReach(8.6, 6.4))])
        case .stockHigh, .stockLow:
            let hi = a == .stockHigh
            let dip = floorReach(5.6, 12).with { $0.head.x = rad(20) }
            let mid = rest.with { $0.lean(6, bend: 1); $0.reach(left: V3(10, 5.0, 35), right: V3(10, -5.0, 35)); $0.head.x = rad(10) }
            let top = hi
                ? rest.with { $0.lean(5); $0.root.z += 1.4; $0.toeL.x = -rad(24); $0.toeR.x = -rad(24); $0.reach(left: V3(15, 4.6, 59), right: V3(15, -4.6, 59)); $0.head.x = -rad(20) }
                : rest.with { $0.lean(20, bend: 6); $0.reach(left: V3(17, 4.6, 27), right: V3(17, -4.6, 27)); $0.head.x = rad(12) }
            let push = top.with { $0.handL.x += 2.6; $0.handR.x += 2.6; $0.spine.x += rad(4) }
            return keys(t, [(0, rest.with { $0.lean(8, bend: 2) }), (0.24, dip), (0.33, dip), (0.56, mid), (0.76, top), (0.88, push), (1.05, rest.with { $0.lean(4, bend: 1) })])
        case .serve:
            let get = rest.with { $0.lean(13); $0.reach(left: V3(11, 5, 33), right: V3(17, -4, 32)); $0.head.x = rad(14) }
            let scan = rest.with { $0.lean(5); $0.reach(left: V3(11, 5.5, 33), right: V3(9.5, 3.5, 35)); $0.head = V3(rad(14), 0, rad(10)) }
            let key = rest.with { $0.lean(6); $0.reach(left: V3(13, 8.5, 35), right: V3(9.5, -5, 32)); $0.head = V3(rad(8), 0, rad(22)) }
            var p = keys(t, [(0, rest), (0.24, get), (0.32, get), (0.56, scan), (0.78, scan), (0.96, key), (1.24, key), (1.45, rest)])
            if t > 0.92, t < 1.26 { p.handL.z += osc(t, 6) * 1.1 }
            return p
        case .give:
            let out = rest.with { $0.lean(12); $0.reach(left: V3(17.5, 4, 36)); $0.head.x = -rad(3); $0.mouth = 0.6 }
            return keys(t, [(0, rest.with { $0.reach(left: V3(8, 5, 33)) }), (0.30, out), (0.46, out), (0.75, rest)])
        case .wave:
            let up = rest.with { $0.reach(right: V3(4.5, -12.5, 58)); $0.elbow.y = 0.8; $0.head = V3(-rad(4), rad(4), 0); $0.mouth = 0.6 }
            let m = rest.with { $0.reach(right: V3(12, -13, 42)); $0.elbow.y = 0.6 }
            var p = keys(t, [(0, rest), (0.12, m), (0.25, up), (0.84, up), (0.97, m), (1.1, rest)])
            p.handR.y += osc(t, 2.7) * 3.4 * smooth(0.16, 0.3, t) * (1 - smooth(0.8, 0.95, t))
            return p
        case .levelUp:
            let crouch = rest.with { $0.lean(24, bend: 11); $0.reach(left: V3(-4, 11, 25), right: V3(-4, -11, 25)); $0.head.x = rad(14) }
            let fly = rest.with { $0.hop = 17; $0.root.z = 0.8; $0.reach(left: V3(2, 11.5, 63), right: V3(2, -11.5, 63)); $0.elbow = V2(0.8, 0.8); $0.footL = V3(-5, 3.6, 2.5); $0.footR = V3(2.5, -3.6, 5); $0.toeL.x = -rad(38); $0.toeR.x = -rad(20); $0.head.x = -rad(14); $0.mouth = 1 }
            let rise = rest.with { $0.hop = 5; $0.root.z = 0.8; $0.reach(left: V3(2, 13, 52), right: V3(2, -13, 52)); $0.elbow = V2(1, 1); $0.toeL.x = -rad(44); $0.toeR.x = -rad(44); $0.mouth = 1 }
            let fall = fly.with { $0.hop = 8; $0.footL = V3(0, 3.8, 0.5); $0.footR = V3(0.5, -3.8, 0.8); $0.toeL.x = -rad(18); $0.toeR.x = -rad(18) }
            let land = rest.with { $0.lean(14, bend: 8.5); $0.reach(left: V3(5, 13, 32), right: V3(5, -13, 32)); $0.mouth = 0.6 }
            let fist = rest.with { $0.lean(-3); $0.reach(left: V3(3, 8, 30), right: V3(7, -7.5, 55)); $0.elbow = V2(0.8, 0.5); $0.mouth = 1; $0.head.x = -rad(6) }
            let pump = fist.with { $0.lean(6, bend: 2); $0.reach(right: V3(8, -6.5, 43)) }
            return keys(t, [(0, rest), (0.2, crouch), (0.28, crouch), (0.38, rise), (0.56, fly), (0.74, fall), (0.86, land), (1.02, fist), (1.12, pump), (1.24, fist), (1.5, rest)])
        case .sweep:
            // broom in both hands, long strokes with the whole body
            let s = osc(t, 1.05), c = osc(t, 1.05, 0.25)
            var p = rest
            p.lean(15 + 4 * s, bend: 2.4 + 0.6 * c)
            p.footL = V3(5.5, 4, 0); p.footR = V3(-4.5, -4, 0); p.toeR = V2(-rad(8) * max(0, s), -0.3)
            p.root.x += 1.4 * s; p.spine.z = rad(10) * s
            p.reach(left: V3(12.5 + 4.6 * s, 0.5, 24 + 1.2 * c), right: V3(6.5 - 0.5 * s, -4.5, 39))
            p.head = V3(rad(18), 0, 0)
            p.elbow = V2(0.5, 0.8)
            return p
        case .talk:
            var p = alive(rest, t)
            let k = smooth(0, 0.2, t) * (1 - smooth(1.15, 1.4, t))
            p = Pose.mix(p, p.with { $0.reach(left: V3(10.5, 7 + 2.5 * osc(t, 1.7), 37 + 2 * osc(t, 2.1)), right: V3(10.5, -7 - 2 * osc(t, 1.5, 0.3), 36 + 2.4 * osc(t, 1.9, 0.4))) }, k)
            p.mouth = osc(t, 3.2) > 0 ? 1 : 0
            p.head.x = rad(4) * osc(t, 1.4)
            return p
        case .point:
            let out = rest.with { $0.lean(5); $0.reach(left: V3(3, 9.5, 30), right: V3(20, -5, 47)); $0.elbow.x = 1.4; $0.brow = -1; $0.mouth = 1; $0.footL = V3(4, 3.6, 0) }
            return keys(t, [(0, rest), (0.24, out), (1.0, out), (1.3, rest)])
        case .tinker:
            var p = rest
            p.lean(8, bend: 1)
            p.reach(left: V3(13, 4 + osc(t, 2.2), 45 + 1.2 * osc(t, 2.9)), right: V3(13.5, -4, 46 + 1.8 * osc(t, 3.4, 0.2)))
            p.head = V3(-rad(4), rad(6) * osc(t, 0.6), 0)
            return p
        case .aim:                                                     // the long arm shoots out of his sleeve
            let k = smooth(0, 0.14, t), out = rest.with { $0.lean(9, bend: 2.5); $0.reach(left: V3(9, 4, 37), right: V3(17, -4, 44)); $0.elbow.x = 0.9; $0.footL = V3(6.5, 4, 0); $0.footR = V3(-5, -4.4, 0); $0.toeR.x = -rad(10); $0.mouth = 0.5 }
            var p = Pose.mix(rest, out, k)
            p.handR.y += osc(t, 9) * 0.5 * k; p.root.x -= 1.4 * k * max(0, 1 - t * 2)
            return p
        case .sort:                                                    // the steel arms work, his own hands show them where
            var p = alive(rest, t, 0.5)
            p.lean(7, bend: 1.5)
            p.reach(left: V3(13 + 2 * osc(t, 1.9), 7, 40 + 7 * osc(t, 1.9)), right: V3(13 - 2 * osc(t, 1.9), -7, 40 - 7 * osc(t, 1.9)))
            p.elbow = V2(0.6, 0.6)
            return p
        case .stash:                                                   // something goes into the bag at his side, fast and close to the body
            let low = rest.with { $0.lean(10, bend: 1.5); $0.reach(left: V3(5, 10, 31), right: V3(6.5, 7, 29)); $0.head = V3(rad(16), 0, rad(22)); $0.elbow = V2(0.7, 0.9) }, over = rest.with { $0.lean(4); $0.reach(left: V3(4, 10, 29), right: V3(5, 5, 29)); $0.head = V3(0, 0, -rad(40)); $0.elbow = V2(0.7, 0.9) }
            return keys(t, [(0, withComic(rest)), (0.32, low), (0.75, low), (1.0, over), (1.2, over), (1.5, rest)])
        case .phone:                                                   // the same hand to the same bag, but the comic stays where everybody can see it
            let has = withComic(rest), low = has.with { $0.lean(9, bend: 1); $0.reach(left: V3(3.5, 11, 27)); $0.head = V3(rad(16), 0, rad(24)); $0.elbow.x = 0.9 }
            return keys(t, [(0, has), (0.32, low), (0.95, low), (1.5, has)])
        case .lookAround:
            var p = alive(held == .comic ? withComic(rest) : rest, t)
            p.head.z = rad(38) * sin(min(1, t / 1.9) * 2 * .pi)
            p.spine.z = p.head.z * 0.25
            return p
        }
    }

    private static func floorReach(_ side: Float, _ z: Float) -> Pose {
        rest.with { $0.lean(52, bend: 12.5); $0.root.x -= 1.5; $0.reach(left: V3(15.5, side, z), right: V3(15.5, -side, z)); $0.head.x = rad(16); $0.elbow = V2(0.5, 0.5); $0.footL = V3(1.5, 4.4, 0); $0.footR = V3(-2, -4.4, 0); $0.toeR.x = -rad(12) }
    }

    private static func reading(_ t: Float, sit: Bool) -> Pose {
        var p = alive(rest, t, sit ? 0.5 : 1)
        // a page turn every few seconds
        let cyc = t.truncatingRemainder(dividingBy: 3.4), k = smooth(2.3, 2.6, cyc) * (1 - smooth(2.95, 3.25, cyc)), sweepX = smooth(2.55, 2.95, cyc)
        var z: Float = 37
        if sit {
            z = 31
            p.root = V3(-3.5, 0, -14.5 + osc(t, 0.27) * 0.2)
            p.pelvis.x = -rad(6)
            p.footL = V3(12.5, 3.8, 0); p.footR = V3(11, -3.8, 0)
            p.spine.x = rad(4)
        }
        let fx: Float = sit ? 7.6 : 9.6
        p.head = V3(rad(24) + rad(2) * osc(t, 0.4), 0, rad(9) * osc(t, 0.29))
        p.reach(left: V3(fx, 4.6, z), right: V3(fx + 1.4 * k, -4.6 + 8 * k * sweepX, z + 2.6 * k))
        p.elbow = V2(0.3, 0.3)
        return p
    }
}
