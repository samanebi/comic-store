import simd

/// The furniture of the later chapters. All of it faces the street, so that the player sees the front.
extension Furniture {
    private static let I = matrix_identity_float3x3
    private typealias T = Tint
    private static let glow = Ramp(0xfff3b8, 0xffe07a, 0xf5c04a, 0xd99a30, 0xb0761c), wood = Ramp(0xf0b878, 0xe0a05c, 0xb97d3c, 0x96642f, 0x714a22), pane = Ramp(0xd9f1ff, 0xa9daf5, 0x86bfe0, 0x6aa0c4, 0x4f7fa3)
    /// Number 14, 15 and 16 after the usual colors.
    private static let ramps = Tint.ramps + [glow, wood, pane]
    private static let lamp = 14, oak = 15, sky = 16

    private static func make(_ p: Layout.Piece, _ plan: Layout, half: V2? = nil, at: V2 = .zero, yaw: Float = 90, shadow: Float = 5, _ shape: @escaping (inout Builder) -> Void) -> Furniture {
        let a = plan.area(p), c = a.center + at
        return Furniture(x: c.x, y: c.y, yaw: yaw, half: half ?? (a.hi - a.lo) / 2, shadow: shadow) { b, r in r = ramps; shape(&b) }
    }
    private static func word(_ b: inout Builder, _ s: String, x: Float, z: Float, _ hex: UInt32, y: Float = 0) {
        let g = Bitmap.glyphs(s, big: false)
        b.sign(s, x: x, y: y - Float(g.w) / 2 * View3D.floor, z: z, hex)
    }
    private static func bulbs(_ b: inout Builder, x: Float, z: Float, _ half: Float, _ step: Float = 7) {
        for y in stride(from: -half, through: half, by: step) { b.ball(V3(x, y, z), V3(repeating: 1.5), I, lamp, flat: 0.6) }
    }

    static func station(_ p: Layout.Piece, _ stars: Int, _ plan: Layout, on: Bool = true, extra: Int = 0) -> Furniture? {
        switch p {
        case .can:                                                     // it eats what children drop
            return make(p, plan, half: V2(6, 6), yaw: 45, shadow: 4) { b in
                let c = [T.green, T.purple, T.orange][min(2, stars - 1)]
                b.limb(V3(0, 0, 2), V3(0, 0, 19), 7.6, 8.8, c)
                b.part = 2; b.limb(V3(0, 0, 1), V3(0, 0, 2.4), 8.2, 8.2, T.black)
                b.part = 3; b.ball(V3(7.4, 0, 12.4), V3(2.2, 5.6, 3.0), I, T.black)
                b.part = 4; b.box(V3(9.2, 0, 10), V3(0.5, 2.4, 0.8), I, T.red)
                for y in [Float(-3.6), -1.2, 1.2, 3.6] { b.dot(V3(9.8, y, 14.4), V3(1, 0, 0), 1, 1, 0xfffdf6, slack: 5) }
                b.part = 5; for sd in [Float(1), -1] { b.ball(V3(5.8, 3.3 * sd, 21.6), V3(2.2, 2.7, 3.1), I, T.white) }
                for sd in [Float(1), -1] { b.dot(V3(8.4, 3.0 * sd, 21.6), V3(1, 0, 0), 2, 2, 0x23262e, slack: 5) }
                b.part = 6; b.ball(V3(-1.6, 0, 22.4), V3(8.4, 9.2, 2.4), rotY(-0.32), c, flat: 0.1)
                if stars > 1 { b.part = 7; b.ball(V3(-2, 0, 25.6), V3(2, 2, 1.8), I, T.yellow) }
            }
        case .coffee:
            return make(p, plan) { b in
                let W: Float = 30
                b.box(V3(-2, 0, 9.5), V3(9, W, 9.5), I, stars > 2 ? T.red : T.brown)
                b.part = 2; b.box(V3(-1.4, 0, 19.7), V3(10.4, W + 0.8, 1), I, oak)
                b.part = 3; for y in stride(from: Float(-24), through: 24, by: 12) { b.box(V3(7.2, y, 9.5), V3(0.4, 4.6, 6.6), I, stars > 2 ? T.white : oak) }
                // the machine
                b.part = 4; b.box(V3(-4, 12, 27.5), V3(5.2, 10, 6.8), I, stars > 1 ? T.red : T.steel)
                b.part = 5; b.box(V3(1.6, 12, 29.6), V3(0.6, 8.6, 2.4), I, T.black)
                for y in [Float(17), 7] { b.part = 6; b.limb(V3(2, y, 26.4), V3(2, y, 24), 1.2, 0.8, T.black); b.part = 7; b.limb(V3(2.2, y, 20.8), V3(2.2, y, 23), 1.4, 1.8, T.white) }
                b.dot(V3(2.4, 18, 30.4), V3(1, 0, 0), 1, 1, 0x9ce07a, slack: 4); b.dot(V3(2.4, 15, 30.4), V3(1, 0, 0), 1, 1, 0xff5a46, slack: 4)
                b.part = 8; for (y, h) in [(17, 3), (13, 2), (9, 3)] as [(Float, Int)] { for k in 0..<h { b.limb(V3(-4, y, 34.8 + Float(k) * 2.1), V3(-4, y, 36.4 + Float(k) * 2.1), 1.5, 1.9, T.white) } }
                // cakes under glass
                b.part = 9; b.limb(V3(0, -8, 20.6), V3(0, -8, 21.4), 5, 5, T.white)
                b.part = 10; b.ball(V3(0, -8, 23.2), V3(3.6, 3.6, 2.4), I, T.pink); b.ball(V3(0, -8, 25.8), V3(1.1, 1.1, 1.1), I, T.red)
                b.part = 11; b.limb(V3(0, -21, 20.6), V3(0, -21, 27), 3, 3.6, sky); b.part = 12; b.ball(V3(0, -21, 27.6), V3(3.8, 3.8, 1.2), I, T.brown)
                // the sign
                b.part = 13; for y in [Float(24), -24] { b.limb(V3(-9, y, 20), V3(-9, y, 44), 0.8, 0.8, T.black) }
                b.part = 14; b.box(V3(-9, 0, 47), V3(1, W - 1, 6), I, T.black)
                word(&b, "COFFEE", x: -7.8, z: 51, 0xffe9a0)
                if stars > 2 { b.part = 15; bulbs(&b, x: -8.6, z: 54.4, W - 3) }
            }
        case .mirror:                                                  // everybody looks like a hero in it
            return make(p, plan, shadow: 3) { b in
                let frame = stars > 2 ? T.yellow : stars > 1 ? T.purple : T.red
                b.box(V3(-2, 0, 2), V3(5, 12, 2), I, frame)
                b.part = 2; b.box(V3(-2.4, 0, 34), V3(1.2, 13, 31), I, frame)
                b.part = 3; b.box(V3(-0.9, 0, 34), V3(0.4, 10.6, 28), I, sky, flat: 0.25)
                for k in 0..<18 { let z = 12 + Float(k) * 2.4, y = 8 - Float(k) * 0.82; b.dot(V3(-0.3, y, z), V3(1, 0, 0), 2, 1, 0xf4fbff, slack: 4); if k > 5 { b.dot(V3(-0.3, y + 5.4, z - 5), V3(1, 0, 0), 1, 1, 0xf4fbff, slack: 4) } }
                b.part = 4; b.ball(V3(-1.4, 0, 65), V3(2, 5, 4), I, T.yellow); b.dot(V3(1, 0, 65.4), V3(1, 0, 0), 2, 3, 0xcf3f33, slack: 5)
                b.part = 5; b.limb(V3(2, 10, 5), V3(2, 13, 24), 1.6, 0.6, T.blue, side: V3(0, 1, 0), wide: 2, thin: 0.5)          // a cape to try on
                if stars > 2 { b.part = 6; for z in stride(from: Float(8), through: 60, by: 8) { for y in [Float(12.4), -12.4] { b.ball(V3(-0.6, y, z), V3(repeating: 1.4), I, lamp, flat: 0.6) } } }
            }
        case .desk:                                                    // people bring what they found under the roof
            return make(p, plan) { b in
                b.part = 1; for (x, y) in [(9, 25), (9, -25), (-9, 25), (-9, -25)] as [(Float, Float)] { b.limb(V3(x, y, 0), V3(x, y, 17), 1.2, 1.4, T.brown) }
                b.part = 2; b.box(V3(0, 0, 18.4), V3(12, 28, 1.4), I, stars > 2 ? T.green : oak)
                b.part = 3; b.box(V3(9.8, 0, 14), V3(0.8, 24, 3), I, T.brown)
                b.part = 4; for (k, c) in [T.red, T.teal, T.yellow, T.blue].enumerated() { b.box(V3(-2 + Float(k % 2), 17 + Float(k % 3) * 0.6, 20.6 + Float(k) * 1.6), V3(4.6, 6.6, 0.7), rotZ(0.12 * Float(k % 3) - 0.1), c) }
                b.part = 6; b.box(V3(3, 1, 20.2), V3(5.6, 4.6, 0.4), rotZ(0.1), T.white); b.dot(V3(3, 1, 20.8), V3(0, 0, 1), 4, 2, 0x4b8fe6, slack: 4)
                b.part = 7; b.limb(V3(7, -8, 20.6), V3(3.4, -12, 20.6), 0.7, 0.7, T.black); b.limb(V3(3, -12.6, 20.4), V3(3, -12.6, 21.2), 2.7, 2.7, T.steel); b.part = 8; b.limb(V3(3, -12.6, 21.2), V3(3, -12.6, 21.5), 1.9, 1.9, sky)
                b.part = 9; b.limb(V3(-6, -21, 20), V3(-6, -21, 21), 3, 2.6, T.black); b.limb(V3(-6, -21, 21), V3(-8, -21, 31), 0.6, 0.6, T.black); b.limb(V3(-8, -21, 31), V3(-1, -18, 34), 0.6, 0.6, T.black)
                b.part = 10; b.limb(V3(-0.6, -17.6, 35), V3(1.2, -16.8, 31), 1.4, 3.8, T.green)
                if stars > 1 { b.part = 11; for y in [Float(8), -2] { b.box(V3(-8, y, 24), V3(3.4, 4.2, 4.4), I, y > 0 ? T.brown : T.tan); b.dot(V3(-4.2, y, 25), V3(1, 0, 0), 4, 1, 0xfffdf6, slack: 4) } }
            }
        case .till2:
            return make(p, plan, half: V2(20, 7), at: V2(0, 10)) { b in
                let W: Float = 28
                b.box(V3(0, 0, 12), V3(8.6, W, 12), I, T.blue)
                b.part = 2; b.box(V3(0, 0, 24.8), V3(9.8, W + 0.8, 1), I, oak)
                for i in 0..<18 { for j in 0..<7 where (i + j) % 3 == 0 { b.dot(V3(8.9, -24 + Float(i) * 2.8, 5 + Float(j) * 2.4), V3(1, 0, 0), 2, 1, 0x4b8fe6, slack: 3) } }
                b.part = 3; b.limb(V3(-2, 6, 26), V3(-2, 6, 30), 1, 1, T.black); b.part = 4; b.box(V3(-1.6, 6, 33.4), V3(1.1, 6.4, 4.4), rotY(-0.2), T.black); b.part = 5; b.box(V3(-3, 6, 33.6), V3(0.4, 5.2, 3.4), rotY(-0.2), sky)
                b.part = 6; b.box(V3(1, -9, 27.2), V3(3.6, 3.4, 1.5), I, T.steel); b.dot(V3(4.8, -9, 27.4), V3(1, 0, 0), 2, 1, 0x9ce07a, slack: 4)
                b.part = 7; for (k, c) in [T.purple, T.yellow].enumerated() { b.box(V3(0, -20, 26.6 + Float(k) * 1.6), V3(4.4, 4.4, 0.7), rotZ(0.2 * Float(k)), c) }
                b.part = 8; b.limb(V3(0, 20, 25.8), V3(0, 20, 29), 2.2, 2.6, T.white); b.part = 9; b.ball(V3(0, 20, 32), V3(3.4, 3.4, 3.2), I, T.green)
                if stars > 1 { b.part = 10; b.limb(V3(-7, -26, 25), V3(-7, -26, 46), 0.7, 0.7, T.black); b.part = 11; b.box(V3(-6.4, -22, 46), V3(1, 6, 5), I, T.red); word(&b, "2", x: -5.2, z: 50, 0xfffdf6, y: -22) }
            }
        case .glass:                                                   // the first book of everything
            return make(p, plan) { b in
                let W: Float = 28
                b.box(V3(0, 0, 6), V3(11.4, W, 6), I, stars > 2 ? T.purple : T.brown)
                b.part = 2; b.box(V3(0, 0, 12.6), V3(11, W - 0.4, 0.6), I, T.red)
                for y in [Float(-19), -6.4, 6.4, 19] {
                    b.part = UInt8(3 + Int(y + 20) / 12)
                    b.box(V3(1.4, y, 19.4), V3(0.6, 4.4, 5.6), rotY(-0.28), [T.blue, T.red, T.yellow, T.teal][Int(y + 20) / 12])
                    b.dot(V3(2.6, y, 20), V3(1, 0, 0), 3, 3, 0xfffdf6, slack: 4); b.dot(V3(3.2, y, 24), V3(1, 0, 0), 5, 1, 0xffdc62, slack: 4)
                }
                b.part = 9; for (x, y) in [(10.6, W - 0.6), (10.6, -W + 0.6), (-10.6, W - 0.6), (-10.6, -W + 0.6)] as [(Float, Float)] { b.limb(V3(x, y, 12), V3(x, y, 30), 0.7, 0.7, T.yellow) }
                b.part = 10; b.box(V3(0, 0, 30.6), V3(11.6, W + 0.2, 0.8), I, T.yellow)
                b.part = 11; b.box(V3(0, 0, 31.6), V3(10.2, W - 1.4, 0.4), I, sky)
                // light on the glass
                for k in 0..<7 { for (y, n) in [(-14, 2), (12, 2), (17, 1)] as [(Float, Int)] { b.dot(V3(11.4, y - Float(k) * 1.4, 15 + Float(k) * 2.1), V3(1, 0, 0), n, 1, 0xe8f7ff, slack: 6) } }
                b.part = 12; b.box(V3(12, 0, 6), V3(0.3, 8, 3.4), I, T.yellow); word(&b, "RARE", x: 12.6, z: 9.4, 0x5c1812)
                if stars > 1 { b.part = 13; bulbs(&b, x: 10.6, z: 32.4, W - 2) }
            }
        case .stage:
            return make(p, plan, shadow: 6) { b in
                let W: Float = 59.4
                b.box(V3(0, 0, 3), V3(25.6, W, 3), I, T.black)
                b.part = 2; b.box(V3(0, 0, 6.6), V3(25, W - 0.6, 0.7), I, oak)
                b.part = 3; bulbs(&b, x: 25.4, z: 4, W - 3, 7.6)
                // the curtain
                b.part = 4; b.box(V3(-22.4, 0, 33), V3(0.8, W - 2, 27), I, stars > 1 ? T.purple : T.red)
                for k in 0..<18 where !(5...12).contains(k) { b.part = UInt8(5 + k % 2); let y = -W + 4 + Float(k) * 6.55; b.limb(V3(-21.4, y, 7), V3(-21.4, y, 58), 2.6, 2.1, stars > 1 ? T.purple : T.red, light: k % 2 == 0 ? 0.15 : -0.1) }
                // a big screen in the middle: tonight's hero
                b.part = 14; b.box(V3(-21, 0, 35), V3(0.8, 25, 20), I, T.black); b.part = 15; b.box(V3(-20, 0, 35), V3(0.4, 23, 18), I, on ? sky : T.black)
                if on { word(&b, "LIVE!", x: -19.2, z: 40.6, 0xd8432f); for (y, h) in [(-19, 5), (-15, 9), (-11, 6), (-7, 11), (-3, 7), (1, 12), (5, 8), (9, 10), (13, 5), (17, 7)] as [(Int, Int)] { b.dot(V3(-19.4, Float(y) + 1, 18.6 + Float(h) / 2 * View3D.up), V3(1, 0, 0), 2, h, y % 4 == 1 ? 0x2468b4 : 0x1f5398, slack: 5) } }
                b.part = 7; b.box(V3(-20.4, 0, 61.5), V3(1.6, W, 5.5), I, stars > 1 ? T.black : T.blue)
                word(&b, "ON STAGE", x: -18.5, z: 65.2, 0xffe9a0)
                b.part = 8; for y in [W, -W] { b.limb(V3(-20.4, y, 0), V3(-20.4, y, 67), 1.2, 1.2, T.steel) }
                b.part = 9; b.limb(V3(10, 0, 7), V3(10, 0, 8), 3, 2.8, T.black); b.limb(V3(10, 0, 8), V3(10, 0, 27), 0.6, 0.6, T.steel); b.ball(V3(10.8, 0, 28.4), V3(1.7, 1.7, 1.9), I, T.black)
                b.part = 10; for y in [Float(50), -50] { b.box(V3(4, y, 14), V3(4.4, 5, 7), I, T.black); b.part = 11; b.ball(V3(8.4, y, 11.6), V3(0.6, 3, 3), I, T.steel); b.ball(V3(8.4, y, 17.6), V3(0.6, 1.7, 1.7), I, T.steel); b.part = 12 }
                if stars > 2 { b.part = 13; bulbs(&b, x: -18.8, z: 68.6, W - 2, 6.8) }
            }
        case .arcade:                                                  // the second star brings the second machine, the third one a golden one
            return make(p, plan) { b in
                let places: [Float] = stars > 1 ? [21, 0, -21] : [11, -11], paint: [Int] = [T.blue, T.pink, stars > 2 ? T.yellow : T.teal]
                for (k, y) in places.enumerated() {
                    let q = UInt8(k * 8), W: Float = 8.4
                    b.part = q + 1; b.box(V3(-2, y, 12), V3(10, W, 12), I, paint[k])
                    b.part = q + 2; b.box(V3(-6, y, 36), V3(6, W, 13), I, paint[k])
                    b.part = q + 3; b.box(V3(5.6, y, 24.6), V3(4.6, W, 1.2), rotY(0.2), T.black)
                    b.limb(V3(6, y + 3.6, 25.6), V3(6, y + 3.6, 29), 0.5, 0.5, T.steel); b.ball(V3(6, y + 3.6, 30), V3(repeating: 1.4), I, T.red)
                    for d in [Float(-1.4), -4.4] { b.dot(V3(8, y + d, 26.4), V3(0, 0, 1), 1, 1, d < -2 ? 0xffdc62 : 0x5fd8cc, slack: 5) }
                    b.part = q + 4; b.box(V3(0.2, y, 34.4), V3(0.5, W - 1.6, 6.6), I, T.black)
                    let dots: [(Int, Int)] = k == 0 ? [(0, 0), (1, 1), (-1, 1), (2, 2), (-2, 2), (0, 3), (1, -3), (-2, -3)] : k == 1 ? [(-1, 1), (0, 1), (-1, 0), (0, 0), (1, 1), (0, -1), (-1, -1), (3, 0), (-3, 0)] : [(0, 2), (0, 1), (-1, 0), (0, 0), (1, 0), (2, -1), (-2, -1), (3, 3), (-3, 2)]
                    for d in dots { b.dot(V3(1, y + Float(d.0) * View3D.floor, 34.4 + Float(d.1) * View3D.up), V3(1, 0, 0), 1, 1, on ? [0x9ce07a, 0xffe14a, 0x5fd8cc][k] : 0x4a4d57, slack: 4) }
                    b.part = q + 5; b.box(V3(0.8, y, 45.4), V3(1.2, W, 3.4), I, on ? lamp : T.black)
                    for d in -2...2 { b.dot(V3(2.4, y + Float(d) * 2.6, 45.4 + (d % 2 == 0 ? 1 : -1)), V3(1, 0, 0), 1, 2, 0xcf3f33, slack: 5) }
                    b.part = q + 6; b.box(V3(8.2, y, 12), V3(0.3, 4.4, 5), I, T.black); b.dot(V3(8.8, y, 13), V3(1, 0, 0), 1, 2, 0xff5a46, slack: 4)
                }
            }
        case .print:                                                   // here John prints his own comic
            return make(p, plan) { b in
                let W: Float = 29
                b.box(V3(0, 0, 8), V3(11, W, 8), I, T.steel)
                b.part = 2; b.box(V3(0, 0, 16.8), V3(12, W + 0.6, 0.9), I, T.black)
                b.part = 3; b.box(V3(-1, 10, 26), V3(9, 15, 8.4), I, stars > 1 ? T.teal : T.white)
                b.part = 4; b.limb(V3(2, -3, 26), V3(2, 23, 26), 0, 0, T.black)
                b.part = 5; for z in [Float(23), 29] { b.limb(V3(8.4, -3.6, z), V3(8.4, 23.6, z), 2.7, 2.7, z < 25 ? T.black : T.steel) }
                b.part = 6; b.box(V3(9.6, 10, 26), V3(0.3, 10, 1.4), I, T.white)
                b.part = 7; b.box(V3(-1, 20, 35.4), V3(2.4, 2.4, 1.2), I, T.red); b.dot(V3(1.8, 14, 35), V3(0, 0, 1), 1, 1, on ? 0x9ce07a : 0xff5a46, slack: 6)
                for k in 0..<4 { b.part = UInt8(8 + k % 2); b.box(V3(2, -17, 18.4 + Float(k) * 1.6), V3(6, 5, 0.75), rotZ(Float(k % 3) * 0.1 - 0.1), [T.blue, T.yellow, T.red, T.white][k]) }
                b.part = 10; for (k, c) in [T.teal, T.pink, T.yellow, T.black].enumerated() { b.limb(V3(-7, -10 - Float(k) * 5, 18), V3(-7, -10 - Float(k) * 5, 24), 1.9, 1.9, c) }
                if stars > 2 { b.part = 11; b.box(V3(-8, 10, 41), V3(1, 21, 5), I, T.black); word(&b, "PRINT", x: -6.6, z: 45, 0xffe9a0, y: 10) }
            }
        case .parcels:
            return make(p, plan) { b in
                b.part = 1; for (x, y) in [(9, 26), (9, -26), (-9, 26), (-9, -26)] as [(Float, Float)] { b.limb(V3(x, y, 0), V3(x, y, 16), 1.3, 1.3, T.steel) }
                b.part = 2; b.box(V3(0, 0, 17), V3(12, 29, 1.2), I, oak)
                b.part = 3; b.box(V3(0, 0, 6), V3(10, 27, 0.8), I, T.steel)
                let boxes: [(Float, Float, Float, Float)] = [(0, 20, 18.2, 5.4), (0, 8, 18.2, 4.4), (-1, 19, 29, 4.2), (0, -20, 6.8, 5), (0, -7, 6.8, 4.2), (1, 6, 6.8, 5), (0, 19, 6.8, 4.4)]
                for (k, q) in boxes.enumerated() where k < 3 + extra || k >= 3 { b.part = UInt8(4 + k); b.box(V3(q.0, q.1, q.2 + q.3), V3(q.3 + 1, q.3 + 0.8, q.3), I, k % 3 == 2 ? T.tan : oak); b.part = UInt8(12 + k); b.box(V3(q.0, q.1, q.2 + q.3), V3(q.3 + 1.2, 1, q.3 + 0.2), I, T.yellow) }
                b.part = 20; b.box(V3(-4, -14, 24), V3(1, 7.4, 5), rotY(-0.15), T.black); b.part = 21; b.box(V3(-2.8, -14, 24.2), V3(0.3, 6.2, 4), rotY(-0.15), on ? sky : T.black)
                b.part = 22; b.limb(V3(5, -24, 18.8), V3(5, -24, 20.4), 2.4, 2.4, T.yellow)
                if stars > 1 { b.part = 23; b.limb(V3(-10, 0, 17), V3(-10, 0, 40), 0.8, 0.8, T.black); b.part = 24; b.box(V3(-9, 0, 42), V3(1, 29.4, 5), I, T.blue); word(&b, "ORDERS", x: -7.6, z: 45.8, 0xfffdf6) }
            }
        default: return nil
        }
    }
}
