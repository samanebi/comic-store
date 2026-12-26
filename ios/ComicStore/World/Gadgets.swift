import simd

/// The other robots, the cat, and what lies around when something goes wrong.
extension Thing {
    func gadget(_ b: inout Builder) {
        let I = matrix_identity_float3x3, bob = off ? 0 : sin(spin * 0.7) * 0.35
        typealias T = Tint
        let droop: Float = off ? 0.5 : 0
        switch kind {
        case .stacker(let step, let load):                             // a forklift on rubber wheels
            let c = step > 1 ? T.purple : T.orange
            for (x, y) in [(4.5, 5.8), (4.5, -5.8), (-5, 5.4), (-5, -5.4)] as [(Float, Float)] { b.part = 2; b.ball(V3(x, y, 2.6), V3(2.6, 1.3, 2.6), I, T.black) }
            b.part = 1; b.box(V3(-1.5, 0, 6.6 + bob), V3(6.4, 5, 3), I, c)
            b.part = 3; b.box(V3(-4.4, 0, 13 + bob), V3(3.4, 4.4, 4.6), rotY(-droop * 0.6), T.steel)
            b.part = 4; b.box(V3(-0.8, 0, 13.6 + bob - droop * 2), V3(0.4, 3.6, 2.4), rotY(-droop * 0.6), T.black)
            for sd in [Float(1.5), -1.5] { if off { b.dot(V3(0, sd, 12.6), V3(1, 0, 0), 2, 1, 0xff5a46, slack: 4) } else { b.dot(V3(0, sd, 14.2 + bob), V3(1, 0, 0), 1, 2, 0xffe14a, slack: 4) } }
            b.part = 5; for sd in [Float(1), -1] { b.limb(V3(6, 3 * sd, 1.6), V3(6, 3 * sd, 21), 0.8, 0.8, T.black); b.limb(V3(6, 3 * sd, 4.6), V3(13, 3 * sd, 4.6), 0.7, 0.7, T.steel) }
            b.part = 6; b.limb(V3(-5, 0, 17.6 + bob), V3(-5, 0, 20.4 + bob), 0.5, 0.5, T.black); b.ball(V3(-5, 0, 21.4 + bob), V3(repeating: 1.5), I, off ? T.red : T.yellow, flat: 0.3)
            for k in 0..<(load + 2) / 3 { b.part = UInt8(7 + k % 2); b.box(V3(10, 0, 6.2 + Float(k) * 2.2), V3(3.2, 4.6, 1), rotZ(Float(k % 3) * 0.1 - 0.1), [T.red, T.white, T.blue, T.yellow, T.teal][k % 5]) }
        case .drone(let step):
            let h: Float = off ? 3 : 0
            b.part = 1; b.ball(V3(0, 0, h), V3(6.4, 6.4, 4.4), I, step > 1 ? T.yellow : T.steel)
            b.part = 2; b.ball(V3(5.4, 0, h - 0.4), V3(2.6, 3.2, 2.6), I, T.black); b.dot(V3(8.4, 0, h), V3(1, 0, 0), 2, 2, off ? 0x5f1c18 : 0xff4a3a, slack: 4)
            for (n, q) in [(5.4, 8.0), (5.4, -8), (-5.4, 8), (-5.4, -8)].enumerated() { let x = Float(q.0), y = Float(q.1); b.part = 3; b.limb(V3(x * 0.4, y * 0.4, h + 1), V3(x, y, h + 2.4), 0.6, 0.6, T.black); b.part = UInt8(4 + n); let a = spin * 3 + Float(n), d = V3(cos(a), sin(a), 0) * 4.8; b.limb(V3(x, y, h + 3.2) - d, V3(x, y, h + 3.2) + d, 0.6, 0.6, T.white, light: 0.3) }
            if step > 1 { b.part = 9; b.limb(V3(1, 0, h - 3), V3(1, 0, h - 4.6), 1.2, 2, T.white, light: 0.5) }
        case .barista(let step):                                       // a round waiter with a tray
            for sd in [Float(1), -1] { b.part = 2; b.ball(V3(-1.6, 5.4 * sd, 3), V3(3, 1.2, 3), I, T.black) }
            b.part = 1; b.limb(V3(0, 0, 4 + bob), V3(0, 0, 15 + bob), 6.4, 4.6, step > 1 ? T.pink : T.teal)
            b.part = 3; b.box(V3(4.6, 0, 10.4 + bob), V3(1.2, 2.6, 3.4), I, T.white); b.dot(V3(6.4, 0, 14 + bob), V3(1, 0, 0), 2, 1, 0xcf3f33, slack: 4)
            b.part = 4; b.ball(V3(0.4 + droop * 4, 0, 20 + bob - droop * 4), V3(4.8, 5, 4.4), rotY(droop), T.white)
            for sd in [Float(1.8), -1.8] { if off { b.dot(V3(6.6, sd, 17), V3(1, 0, 0), 2, 1, 0xff5a46, slack: 5) } else { b.dot(V3(5, sd, 20.8 + bob), V3(1, 0, 0), 1, 2, 0x23385f, slack: 4) } }
            b.part = 5; b.limb(V3(0, 4.6, 13 + bob), V3(6.4, 6, 14.6 + bob - droop * 8), 1, 1, T.steel); b.part = 6; b.limb(V3(8, 5, 15.4 + bob - droop * 8), V3(8, 5, 16 + bob - droop * 8), 4.4, 4.6, T.steel)
            if !off { for (n, q) in [(7.0, 6.6), (9.4, 4.2)].enumerated() { let x = Float(q.0), y = Float(q.1); b.part = UInt8(7 + n); b.limb(V3(x, y, 16.4 + bob), V3(x, y, 18.6 + bob), 1.1, 1.4, n == 1 && step > 1 ? T.brown : T.white) } }
        case .cat(let pose):                                           // 0 walks, 1 sits, 2 sleeps
            let c = T.orange, w = sin(spin * 9)
            if pose == 2 {
                b.ball(V3(0, 0, 2.6), V3(5.4, 4.4, 2.8), I, c); b.part = 2; b.ball(V3(3.6, 1.8, 3.4), V3(2.5, 2.6, 2.2), I, c); b.part = 3; for sd in [Float(1), -1] { b.limb(V3(3.6, 1.8 + 1.4 * sd, 5), V3(3.4, 1.8 + 1.8 * sd, 7), 0.9, 0.2, c) }
                b.part = 4; b.limb(V3(-4, -2, 1.6), V3(2, -4.4, 1.4), 1.1, 0.9, T.tan); b.dot(V3(6, 1.2, 3.2), V3(1, 0, 0), 1, 1, 0x3b2115, slack: 3); b.dot(V3(5.6, 2.8, 3.2), V3(1, 0, 0), 1, 1, 0x3b2115, slack: 3)
                break
            }
            let sit = pose == 1, hd = sit ? V3(2.4, 0, 11.4) : V3(5.4, 0, 8.6)
            b.part = 1; if sit { b.ball(V3(-1, 0, 4), V3(3.6, 3.2, 4), I, c); b.limb(V3(0, 0, 4), V3(1.6, 0, 8.6), 2.8, 2.2, c) } else { b.limb(V3(-4, 0, 5.4), V3(3.4, 0, 5.8), 2.6, 2.5, c) }
            b.part = 2; if sit { for sd in [Float(1), -1] { b.limb(V3(2.4, 1.3 * sd, 5), V3(3, 1.3 * sd, 0.8), 0.9, 1, T.white) } } else { for (n, q) in [(3.0, 1.3), (3, -1.3), (-3.6, 1.3), (-3.6, -1.3)].enumerated() { let k = n % 3 == 0 ? w : -w; b.limb(V3(Float(q.0), Float(q.1), 4.4), V3(Float(q.0) + 1.9 * k, Float(q.1), 0.8), 0.9, 0.9, n < 2 ? T.white : c) } }
            b.part = 3; b.ball(hd, V3(2.7, 2.8, 2.4), I, c, flat: 0.1); b.part = 4; for sd in [Float(1), -1] { b.limb(hd + V3(0, 1.5 * sd, 1.6), hd + V3(0, 2.1 * sd, 4.2), 1.1, 0.2, c) }
            for sd in [Float(1.2), -1.2] { b.dot(hd + V3(2.6, sd, 0.6), V3(1, 0, 0), 1, 1, 0x23262e, slack: 3) }; b.dot(hd + V3(3, 0, -0.8), V3(1, 0, 0), 1, 1, 0xe58aa0, slack: 3)
            b.part = 5; let t = V3(-5.4, 0, sit ? 2 : 6.4); b.limb(t, t + V3(-2, 1.6 * sin(spin * 2.2), sit ? 3 : 4), 0.9, 0.8, c); b.limb(t + V3(-2, 1.6 * sin(spin * 2.2), sit ? 3 : 4), t + V3(-1.4, 2.6 * sin(spin * 2.2), sit ? 6 : 8), 0.8, 0.6, T.white)
        case .pile(let n):                                             // what came down with the shelf
            for k in 0..<n { let a = Float(k) * 2.4, r = 3 + Float(k % 5) * 2.6, h = 0.6 + Float(max(0, 9 - k / 2)) * 0.5; b.part = UInt8(1 + k % 9); b.box(V3(cos(a) * r * 0.8, sin(a) * r * 1.3, h), V3(3, 4.3, 0.6), rotZ(a * 1.7) * rotX(Float(k % 3) * 0.3 - 0.3), [T.red, T.white, T.blue, T.yellow, T.teal, T.purple, T.orange][k % 7]) }
            b.part = 12; b.box(V3(-2, 1, 7), V3(1.2, 17, 0.8), rotZ(0.5) * rotX(0.28), T.steel); b.part = 13; b.box(V3(3, -3, 5), V3(1.2, 13, 0.8), rotZ(-0.7) * rotX(-0.2), T.steel)
        case .bucket:
            b.limb(V3(0, 0, 0.8), V3(0, 0, 9), 4.4, 5.8, T.blue); b.part = 2; b.limb(V3(0, 0, 9), V3(0, 0, 9.6), 5.4, 5.4, T.white, light: 0.2); b.part = 3; b.limb(V3(0, 5.8, 9), V3(2.4, 0, 13.6), 0.4, 0.4, T.steel); b.limb(V3(2.4, 0, 13.6), V3(0, -5.8, 9), 0.4, 0.4, T.steel)
        case .page:                                                    // it glows, so nobody steps on it
            let h = 3 + 1.4 * sin(spin * 1.6), r = rotZ(spin * 0.5) * rotY(0.5)
            b.box(V3(0, 0, h + 3), V3(3.4, 4.6, 0.4), r, T.white); for k in -1...1 { b.dot(V3(0, 0, h + 3.6) + r * V3(Float(k) * 1.8, 0.4, 0.4), V3(0, 0, 1), 4, 1, k == 0 ? 0x2468b4 : 0x86827b, slack: 5) }
        case .parcel:
            b.box(V3(0, 0, 5), V3(6, 7, 5), I, T.tan); b.part = 2; b.box(V3(0, 0, 5), V3(6.2, 1.2, 5.2), I, T.yellow); b.box(V3(0, 0, 5), V3(1.2, 7.2, 5.2), I, T.yellow)
        default: break
        }
    }
}
