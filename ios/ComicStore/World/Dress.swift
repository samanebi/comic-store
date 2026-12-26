import simd

/// What a theme day hangs up: flags on the walls, big letters on the roof, and a mascot.
extension StoreScene {
    func flags(_ s: Style) {
        let c = s.colors.flags.map(Ramp.abgr), rope = Ramp.abgr(0x3a3f4d)
        for i in 0..<W * H where depth0[i] > 0 {
            let p = world(i, depth0[i])
            let back = abs(p.y) < 1 && p.x > -layout.pull && p.x < layout.edge, side = p.x < 1 - layout.pull && p.x > -1 - layout.pull && p.y > 0 && p.y < 290
            guard back || side, p.z > 74, p.z < 88 else { continue }
            let t = back ? p.x + layout.pull : p.y, u = t.truncatingRemainder(dividingBy: 48) / 48, top = 87 - 14 * u * (1 - u), k = Int(t / 7), v = abs(t - (Float(k) + 0.5) * 7), low = top - p.z
            if low < 0 { continue }
            if low < 1.2 { color0[i] = rope } else if low < 7.6, v < 3.1 * (1 - (low - 1.2) / 6.8) + 0.2 { let q = c[k % c.count]; color0[i] = back ? q : Self.shade(q, 0.92) }
        }
    }
}

extension Furniture {
    private static let I = matrix_identity_float3x3
    private typealias T = Tint
    private static let colors: [Style: (Int, Int, UInt32)] = [.manga: (Tint.pink, Tint.white, 0xfffdf6), .hero: (Tint.blue, Tint.yellow, 0xffdc62), .horror: (Tint.black, Tint.orange, 0xf27e2c), .space: (Tint.black, Tint.teal, 0x8fe9ff), .retro: (Tint.black, Tint.pink, 0xff7ab4), .winter: (Tint.red, Tint.white, 0xfffdf6), .con: (Tint.red, Tint.yellow, 0xffdc62), .festival: (Tint.teal, Tint.yellow, 0xfff3b8)]

    /// Letters that stand on the wall with the doors.
    static func roofSign(_ s: Style) -> Furniture {
        let (board, frame, hex) = colors[s] ?? (T.red, T.yellow, 0xffffff)
        return Furniture(x: 84, y: -3, z: 88, yaw: 90, half: V2(40, 2), shadow: 0, solid: false) { b, r in
            r = Tint.ramps
            let g = Bitmap.glyphs(s.sign, big: true), W = Float(g.w) / 2 * View3D.floor + 6, H = Float(g.rows.count) / 2 * View3D.up + 4
            for y in [W - 8, -W + 8] { b.limb(V3(-0.6, y, 0), V3(-0.6, y, 5), 1, 1, T.black) }
            b.part = 2; b.box(V3(-0.4, 0, 4 + H), V3(0.8, W, H), I, board)
            b.part = 3; for z in [Float(4), 4 + H * 2] { b.box(V3(0, 0, z), V3(1.3, W + 1, 0.9), I, frame) }
            b.part = 4; for y in [W, -W] { b.box(V3(0, y, 4 + H), V3(1.3, 0.9, H), I, frame) }
            for (j, row) in g.rows.enumerated() { for (i, on) in row.enumerated() where on { b.dot(V3(0.8, -Float(g.w) / 2 * View3D.floor + (Float(i) + 0.5) * View3D.floor, H * 2 - 0.4 - Float(j) * View3D.up), V3(1, 0, 0), 1, 1, hex, slack: 5) } }
        }
    }
    /// Somebody big who came for the day.
    static func mascot(_ s: Style, at p: V2) -> Furniture {
        Furniture(x: p.x, y: p.y, yaw: 45, half: V2(7, 7), shadow: 5) { b, r in
            r = Tint.ramps
            func eyes(_ x: Float, _ y: Float, _ z: Float, _ hex: UInt32 = 0x23262e, _ n: Int = 1) { for sd in [Float(1), -1] { b.dot(V3(x, y * sd, z), V3(1, 0, 0), n, n + 1, hex, slack: 5) } }
            switch s {
            case .manga:                                               // a cat that brings luck
                b.ball(V3(0, 0, 9), V3(7.6, 8.6, 9), I, T.white); b.part = 2; b.ball(V3(1, 0, 22), V3(7.4, 8.6, 7), I, T.white)
                b.part = 3; for sd in [Float(1), -1] { b.limb(V3(0, 5.4 * sd, 26), V3(0, 6.6 * sd, 31), 2.4, 0.5, T.white) }
                b.part = 4; b.limb(V3(3, -7, 12), V3(4.6, -10, 26), 2.3, 2.6, T.white); b.part = 5; b.limb(V3(1, 0, 15.6), V3(1, 0, 16.8), 7.6, 7.6, T.red); b.part = 6; b.ball(V3(8, 0, 14.6), V3(1.8, 1.8, 1.8), I, T.yellow); b.ball(V3(7, 2, 7), V3(2, 3, 4), I, T.yellow)
                eyes(8.4, 3, 23); b.dot(V3(8.8, 0, 20.6), V3(1, 0, 0), 2, 1, 0xe0405a, slack: 5)
            case .hero:                                                // a hero made of cardboard, three heads tall
                b.limb(V3(-2, 0, 30), V3(-6, 0, 4), 4, 9, T.red, side: V3(0, 1, 0), wide: 1.2, thin: 0.3)
                b.part = 2; for sd in [Float(1), -1] { b.limb(V3(0, 3.6 * sd, 1), V3(0, 3 * sd, 15), 2.6, 3, T.blue); b.part = 3; b.limb(V3(0.6, 3.8 * sd, 0.8), V3(0.4, 3.6 * sd, 7), 3, 3, T.red) }
                b.part = 4; b.limb(V3(0, 0, 15), V3(0, 0, 28), 4, 6.4, T.blue); b.part = 5; for sd in [Float(1), -1] { b.limb(V3(0, 7.6 * sd, 28), V3(1, 11 * sd, 21), 2.6, 2.2, T.blue); b.limb(V3(1, 11 * sd, 21), V3(4, 6.4 * sd, 17), 2.2, 2.4, T.yellow) }
                b.part = 6; b.ball(V3(0.6, 0, 36.6), V3(4.6, 4.6, 5.2), I, T.skin); b.part = 7; b.ball(V3(-0.4, 0, 39.4), V3(4.8, 4.9, 3.2), I, T.black); b.part = 8; b.ball(V3(1.2, 0, 37), V3(4.4, 4.7, 1.4), I, T.blue); eyes(5.8, 1.8, 37, 0xfffdf6); b.dot(V3(6, 0, 25), V3(1, 0, 0), 4, 3, 0xffdc62, slack: 6)
            case .horror:                                              // three pumpkins with a light in them
                for (k, q) in [(V3(1, 4, 6.4), Float(8)), (V3(-1, -8, 4.6), 5.6), (V3(1, 3, 17), 5.4)].enumerated() {
                    b.part = UInt8(1 + k * 3); b.ball(q.0, V3(q.1, q.1 * 1.1, q.1 * 0.82), I, T.orange); b.part += 1; b.limb(q.0 + V3(0, 0, q.1 * 0.7), q.0 + V3(-1, 1, q.1 * 1.15), 1.1, 0.7, T.green)
                    for sd in [Float(1), -1] { b.dot(q.0 + V3(q.1, q.1 * 0.4 * sd, q.1 * 0.25), V3(1, 0, 0), 2, 2, 0xffe14a, slack: 6) }; for y in -2...2 { b.dot(q.0 + V3(q.1, Float(y) * 1.5, -q.1 * 0.25 - Float(2 - abs(y)) * 0.5), V3(1, 0, 0), 1, 1, 0xffe14a, slack: 6) }
                }
            case .space:                                               // a rocket
                for a in 0..<3 { let q = Float(a) * 2.094; b.part = 1; b.limb(V3(cos(q) * 4, sin(q) * 4, 10), V3(cos(q) * 9, sin(q) * 9, 0.6), 2.2, 1.4, T.red) }
                b.part = 2; b.limb(V3(0, 0, 5), V3(0, 0, 30), 5.4, 6.2, T.white); b.part = 3; b.limb(V3(0, 0, 31), V3(0, 0, 44), 6, 0.6, T.red); b.part = 4; b.limb(V3(0, 0, 2.4), V3(0, 0, 5), 3, 4.4, T.black)
                b.part = 5; b.ball(V3(5.4, 0, 24), V3(1.6, 3.2, 3.2), I, T.yellow); b.part = 6; b.ball(V3(6.4, 0, 24), V3(1.2, 2.2, 2.2), I, T.teal); for y in [Float(2), -2, 0] { b.dot(V3(6, y, 13), V3(1, 0, 0), 1, 3, 0x2a6cc0, slack: 6) }
            case .retro:                                               // a ghost out of a game
                b.ball(V3(0, 0, 18), V3(8.4, 9, 9), I, T.pink); b.limb(V3(0, 0, 6), V3(0, 0, 18), 8.8, 8.7, T.pink); for a in 0..<6 { let q = Float(a) * 1.047; b.ball(V3(cos(q) * 6, sin(q) * 6, 4), V3(3, 3, 3.4), I, T.pink) }
                b.part = 2; for sd in [Float(1), -1] { b.ball(V3(7.2, 3.6 * sd, 19.6), V3(1.8, 2.7, 3.5), I, T.white) }; eyes(9.2, 3, 19, 0x2a6cc0, 2)
            case .winter:                                              // a snowman, and a tree would be bigger than the shop
                b.ball(V3(0, 0, 8), V3(9, 9, 8.4), I, T.white); b.part = 2; b.ball(V3(0, 0, 21), V3(6.8, 6.8, 6.6), I, T.white); b.part = 3; b.ball(V3(0.4, 0, 31.6), V3(5, 5, 4.9), I, T.white)
                b.part = 4; b.limb(V3(5, 0, 31.4), V3(10, 0, 30.8), 1, 0.4, T.orange); b.part = 5; b.limb(V3(0, 0, 26.6), V3(0, 0, 27.8), 5.4, 5.4, T.red); b.limb(V3(5, 3, 27), V3(6.6, 3.6, 20), 1.4, 1.4, T.red); b.part = 6; b.limb(V3(-0.4, 0, 35.4), V3(-0.4, 0, 36.2), 6.2, 6.2, T.black); b.limb(V3(-0.4, 0, 36), V3(-0.4, 0, 42), 4, 4, T.black)
                b.part = 7; for sd in [Float(1), -1] { b.limb(V3(0, 6 * sd, 22), V3(2, 13 * sd, 28), 0.7, 0.5, T.brown) }; eyes(5.2, 1.8, 32.8); for z in [Float(18), 21.6] { b.dot(V3(6.8, 0, z), V3(1, 0, 0), 1, 1, 0x23262e, slack: 5) }
            case .festival:                                            // popcorn
                b.box(V3(0, 0, 14), V3(6, 7.6, 7), I, T.red); b.part = 2; for sd in [Float(1), -1] { b.ball(V3(0, 8.6 * sd, 5), V3(5, 1, 5), I, T.black); b.ball(V3(0, 9 * sd, 5), V3(2, 1, 2), I, T.yellow) }
                b.part = 3; for (x, y) in [(5.4, 7), (5.4, -7), (-5.4, 7), (-5.4, -7)] as [(Float, Float)] { b.limb(V3(x, y, 21), V3(x, y, 33), 0.6, 0.6, T.yellow) }
                b.part = 4; for k in 0..<14 { b.ball(V3(Float(k * 5 % 9) - 4, Float(k * 7 % 13) - 6, 22.6 + Float(k * 3 % 5)), V3(repeating: 1.9), I, k % 3 == 0 ? T.yellow : T.white) }
                b.part = 5; b.limb(V3(0, 0, 33), V3(0, 0, 38.6), 9.4, 2, T.white); b.part = 6; for a in 0..<4 { let q = Float(a) * 1.5708 + 0.785; b.limb(V3(cos(q) * 1.6, sin(q) * 1.6, 38.6), V3(cos(q) * 8.6, sin(q) * 8.6, 34), 0.8, 2, T.red) }
            default:                                                   // comic con: a robot made of boxes
                b.box(V3(0, 0, 14), V3(6, 8, 8), I, T.steel); b.part = 2; for sd in [Float(1), -1] { b.limb(V3(0, 4 * sd, 0.8), V3(0, 4 * sd, 7), 2.6, 2.4, T.black) }
                b.part = 3; b.box(V3(0.4, 0, 28.6), V3(5.4, 6.6, 5.6), I, T.steel); b.part = 4; b.box(V3(6, 0, 29.4), V3(0.4, 5, 2.4), I, T.black); eyes(6.8, 2.6, 30, 0x5fd8cc, 2)
                b.part = 5; for sd in [Float(1), -1] { b.limb(V3(0, 9.4 * sd, 19.6), V3(sd > 0 ? 2 : 1, 13 * sd, sd > 0 ? 31 : 10), 2, 2.2, T.steel); b.ball(V3(sd > 0 ? 2 : 1, 13 * sd, sd > 0 ? 32 : 9), V3(repeating: 2.6), I, T.red) }
                b.part = 6; b.limb(V3(0, 0, 34), V3(0, 0, 39), 0.6, 0.6, T.black); b.ball(V3(0, 0, 40), V3(repeating: 1.7), I, T.red); b.part = 7; b.box(V3(6.2, 0, 14), V3(0.4, 5, 4), I, T.yellow); for y in -1...1 { b.dot(V3(6.8, Float(y) * 3, 14.6), V3(1, 0, 0), 1, 2, 0xcf3f33, slack: 6) }
            }
        }
    }
}
