import simd

/// The colors of figures and covers. Shapes name them by number.
enum Tint {
    static let ramps: [Ramp] = [
        Ramp(0xfffdf6, 0xf2eada, 0xd2ccc0, 0xaaa59b, 0x86827b), Ramp(0xf0604a, 0xd8432f, 0xaa3022, 0x82231a, 0x5c1812), Ramp(0x4b8fe6, 0x2a6cc0, 0x1f5398, 0x183f74, 0x112d54), Ramp(0xffdc62, 0xf2b92c, 0xcc9620, 0xa1741a, 0x745313),
        Ramp(0x50535c, 0x383b45, 0x272931, 0x1b1d25, 0x121317), Ramp(0xf7c9a0, 0xe8ae80, 0xc98a5c, 0xa56c44, 0x7c4e30), Ramp(0xa4e67e, 0x63b553, 0x488f41, 0x366d33, 0x254b25), Ramp(0xbb92e8, 0x8f64c8, 0x6e4a9e, 0x533778, 0x392554),
        Ramp(0xf9b356, 0xf27e2c, 0xc85e1e, 0x994616, 0x6c310f), Ramp(0xe4ebf2, 0xb8c4d0, 0x8d9aa8, 0x697583, 0x49525d), Ramp(0x5fd8cc, 0x2bafa4, 0x208880, 0x186761, 0x104744), Ramp(0xffa8c4, 0xec6f9a, 0xc04d76, 0x923858, 0x65263c),
        Ramp(0xa8744c, 0x855433, 0x673f26, 0x4c2e1b, 0x342012), Ramp(0xb87a50, 0x94593a, 0x74432b, 0x56311f, 0x3b2115)]
    static let white = 0, red = 1, blue = 2, yellow = 3, black = 4, skin = 5, green = 6, purple = 7, orange = 8, steel = 9, teal = 10, pink = 11, brown = 12, tan = 13
}

/// Twelve action figures. No two have the same size, shape or color.
enum Toy {
    static let count = 12
    static func draw(_ b: inout Builder, _ kind: Int, _ p: V3) {
        typealias T = Tint
        let k = ((kind % count) + count) % count, I = matrix_identity_float3x3
        let z: Float = [1.40, 1.55, 1.50, 0.95, 1.30, 1.42, 1.18, 1.05, 1.62, 1.15, 1.32, 1.00][k]
        func at(_ x: Float, _ y: Float, _ h: Float) -> V3 { p + V3(x, y, h) * z }
        func r(_ x: Float, _ y: Float, _ h: Float) -> V3 { V3(x, y, h) * z }
        func eyes(_ x: Float, _ y: Float, _ h: Float, _ c: UInt32 = 0x23262e) { for sd in [y, -y] { b.dot(at(x, sd, h), V3(1, 0, 0), 1, 1, c, slack: 3) } }
        func part(_ n: UInt8) { b.part = 20 + n }
        /// Two legs, a body, two arms and a head.
        func person(_ suit: Int, legs: Int, boots: Int, gloves: Int, face: Int = T.skin, left: V3, right: V3, wide: Float = 1) {
            part(2)
            for sd in [Float(1), -1] { b.limb(at(0, 1.6 * sd, 1), at(0, 1.5 * sd, 3.2), 1.25 * z, 1.15 * z, boots); b.limb(at(0, 1.5 * sd, 3), at(0, 1.1 * sd, 6), 1.1 * z, 1.35 * z, legs) }
            part(3)
            b.limb(at(0, 0, 5.8), at(0, 0, 9.4), 1.8 * z, 2.7 * z * wide, suit, light: 0.15)
            part(4)
            for (sd, h) in [(Float(1), left), (-1, right)] {
                let s = at(0, 2.7 * sd * wide, 9.3), e = p + h * z, m = (s + e) / 2 + r(-0.5, 0.7 * sd, -0.4)
                b.limb(s, m, 1.05 * z, 0.95 * z, suit, light: 0.1); b.limb(m, e, 0.95 * z, 0.85 * z, suit); b.ball(e, V3(repeating: 1.1 * z), I, gloves)
            }
            part(5)
            b.ball(at(0.2, 0, 12.7), V3(2.0, 2.1, 2.2) * z, I, face, flat: 0.25)
        }
        func cape(_ c: Int, _ low: Float = 2) { part(1); b.limb(at(-1.6, 0, 9.8), at(-3.2, 0, low), 1.9 * z, 3.4 * z, c, side: V3(0, 1, 0), wide: 1.15, thin: 0.3) }

        // the round stand
        b.part = 18
        b.ball(p + V3(0, 0, 0.5), V3(3.7, 3.7, 0.9) * max(1, z * 0.86), I, [T.yellow, T.black, T.black, T.blue, T.yellow, T.red, T.blue, T.purple, T.black, T.red, T.yellow, T.teal][k])
        switch k {
        case 0:                                                        // the classic one: a red suit, a blue cape, one fist up
            cape(T.blue)
            person(T.red, legs: T.blue, boots: T.yellow, gloves: T.yellow, left: V3(1.4, 4.2, 14.6), right: V3(1.6, -3.4, 6.6), wide: 1.1)
            part(6); b.ball(at(-0.5, 0, 13.8), V3(2.1, 2.2, 1.5) * z, I, T.black)
            b.dot(at(3, 0, 8.6), V3(1, 0, 0), 2, 2, 0xffdc62, slack: 4); eyes(2.2, 0.8, 12.8)
        case 1:                                                        // a big robot
            part(2); for sd in [Float(1), -1] { b.box(at(0.3, 2.1 * sd, 1.5), r(1.9, 1.4, 1.2), I, T.black); b.limb(at(0, 2 * sd, 2), at(0, 1.8 * sd, 5.4), 1.0 * z, 1.1 * z, T.steel) }
            part(3); b.box(at(0, 0, 8.2), r(2.5, 3.5, 3.0), I, T.steel)
            part(4); b.box(at(2.6, 0, 8.4), r(0.2, 1.8, 1.5), I, T.black)
            part(5); for sd in [Float(1), -1] { b.ball(at(0, 4.4 * sd, 10), r(1.6, 1.5, 1.6), I, T.orange); b.limb(at(0, 4.7 * sd, 9.4), at(1.2, 5 * sd, 5.6), 1.0 * z, 1.3 * z, T.steel); b.ball(at(1.4, 5 * sd, 4.9), V3(repeating: 1.5 * z), I, T.orange) }
            part(6); b.box(at(0.2, 0, 13.2), r(1.9, 2.3, 1.7), I, T.steel); part(7); b.box(at(2.1, 0, 13.4), r(0.25, 1.8, 0.7), I, T.teal, flat: 0.4)
            part(8); b.limb(at(0, 0, 14.8), at(0, 0, 17), 0.35 * z, 0.35 * z, T.black); b.ball(at(0, 0, 17.3), V3(repeating: 0.9 * z), I, T.red)
            b.dot(at(2.9, 0.6, 8.8), V3(1, 0, 0), 1, 1, 0xff5a46, slack: 4); b.dot(at(2.9, -0.8, 8.8), V3(1, 0, 0), 1, 1, 0x9ce07a, slack: 4)
        case 2:                                                        // a green monster with a long tail
            part(1); b.limb(at(-2, 0, 3.6), at(-3.4, 4.6, 1.4), 1.7 * z, 0.5 * z, T.green)
            part(2); for sd in [Float(1), -1] { b.ball(at(0.6, 2 * sd, 1.6), r(2.2, 1.4, 1.5), I, T.green) }
            part(3); b.ball(at(0, 0, 5.4), r(2.9, 3.1, 4.2), I, T.green)
            part(4); b.ball(at(1.3, 0, 5), r(2.0, 2.1, 3.2), I, T.yellow, flat: 0.2)
            part(5); for sd in [Float(1), -1] { b.limb(at(1, 2.6 * sd, 7), at(3.4, 2.6 * sd, 7.8), 0.8 * z, 0.7 * z, T.green) }
            part(6); b.ball(at(0.8, 0, 11.6), r(2.6, 2.5, 2.3), I, T.green); b.ball(at(3, 0, 10.8), r(1.7, 1.9, 1.3), I, T.green)
            part(7); for (h, x) in [(14.4, -0.4), (11.8, -2.3), (8.6, -3.0)] as [(Float, Float)] { b.limb(at(x, 0, h - 1.4), at(x - 1.2, 0, h + 0.8), 1.3 * z, 0.3 * z, T.orange) }
            eyes(2.9, 1.3, 13, 0xfffdf6); b.dot(at(4.7, 0, 10.4), V3(1, 0, 0), 3, 1, 0x254b25, slack: 4)
        case 3:                                                        // a small cat with a mask
            part(1); b.limb(at(-1.6, 0, 3), at(-3, -2.8, 7.4), 0.7 * z, 0.6 * z, T.orange)
            person(T.orange, legs: T.orange, boots: T.white, gloves: T.white, face: T.orange, left: V3(1.8, 3.8, 7), right: V3(2, -3.8, 11.6))
            part(6); for sd in [Float(1), -1] { b.limb(at(0, 1.5 * sd, 14), at(0, 1.9 * sd, 16.4), 1.1 * z, 0.25 * z, T.orange) }
            part(7); b.ball(at(0.7, 0, 13), r(1.75, 2.25, 0.8), I, T.purple); eyes(2.6, 0.8, 13.1, 0xfffdf6)
        case 4:                                                        // a wizard with a tall hat and a staff
            part(1); b.limb(at(1.6, 5, 0.8), at(1.6, 5, 15), 0.45 * z, 0.45 * z, T.brown); part(7); b.ball(at(1.6, 5, 15.8), V3(repeating: 1.4 * z), I, T.teal, flat: 0.4)
            part(2); b.limb(at(0, 0, 0.9), at(0, 0, 8.8), 3.4 * z, 2.0 * z, T.purple)
            part(3); b.limb(at(0, 2.3, 8.8), at(1.6, 4.6, 8.6), 1.2 * z, 1.2 * z, T.purple); b.limb(at(0, -2.3, 8.8), at(2, -3.2, 6), 1.2 * z, 1.2 * z, T.purple)
            part(4); b.ball(at(0.2, 0, 11.4), V3(repeating: 2 * z), I, T.skin, flat: 0.2)
            part(5); b.limb(at(1.5, 0, 10.6), at(2, 0, 6.2), 1.7 * z, 0.4 * z, T.white)
            part(6); b.limb(at(0, 0, 12.6), at(0, 0, 13), 3.2 * z, 3.0 * z, T.purple); b.limb(at(0, 0, 13), at(-1, 0, 18.8), 2.0 * z, 0.3 * z, T.purple)
            b.dot(at(1.6, 0.4, 15), V3(1, 0, 0), 1, 1, 0xffdc62, slack: 4); eyes(2.2, 0.8, 11.9)
        case 5:                                                        // a knight
            person(T.steel, legs: T.steel, boots: T.black, gloves: T.black, face: T.steel, left: V3(2.4, 3.6, 7.6), right: V3(1.6, -4.2, 9.4), wide: 1.05)
            part(6); b.ball(at(0.6, 0, 12.6), r(1.95, 1.9, 0.6), I, T.black)
            part(7); b.limb(at(-0.2, 0, 14.6), at(-2.6, 0, 15.6), 1.1 * z, 0.7 * z, T.red)
            part(8); b.box(at(3.6, 3.8, 7), r(0.35, 2.1, 2.7), I, T.blue); b.dot(at(4.1, 3.8, 7.4), V3(1, 0, 0), 2, 2, 0xffdc62, slack: 4)
            part(9); b.limb(at(1.7, -4.3, 9), at(1.7, -4.7, 17.4), 0.6 * z, 0.35 * z, T.white); b.limb(at(1.7, -3.2, 10.2), at(1.7, -5.6, 10.2), 0.45 * z, 0.45 * z, T.yellow)
        case 6:                                                        // an astronaut
            part(1); b.box(at(-2.3, 0, 8), r(1.2, 2.2, 2.7), I, T.steel)
            person(T.white, legs: T.white, boots: T.blue, gloves: T.blue, left: V3(1.2, 4.6, 12.8), right: V3(1.4, -4, 5.8), wide: 1.15)
            part(6); b.ball(at(0, 0, 13), V3(repeating: 2.9 * z), I, T.white); part(7); b.ball(at(1.4, 0, 13), r(1.8, 2.1, 1.7), I, T.orange, flat: 0.3)
            b.dot(at(3.2, 0.9, 13.8), V3(1, 0, 0), 1, 1, 0xfffdf6, slack: 5); b.dot(at(3, 0, 8.6), V3(1, 0, 0), 2, 1, 0xd8432f, slack: 4)
        case 7:                                                        // a visitor from space, mostly head
            part(2); for sd in [Float(1), -1] { b.limb(at(0, 1 * sd, 0.9), at(0, 0.8 * sd, 4), 0.8 * z, 0.8 * z, T.teal) }
            part(3); b.limb(at(0, 0, 3.6), at(0, 0, 7), 1.6 * z, 1.4 * z, T.purple); b.limb(at(0, 1.4, 6.8), at(1, 4, 9), 0.6 * z, 0.6 * z, T.teal); b.limb(at(0, -1.4, 6.8), at(1, -3.6, 4.6), 0.6 * z, 0.6 * z, T.teal)
            part(5); b.ball(at(0, 0, 11.6), r(3.3, 3.8, 3.6), I, T.teal)
            part(6); for sd in [Float(1), -1] { b.ball(at(2.4, 1.6 * sd, 11.4), r(1.1, 1.1, 1.5), I, T.black); b.limb(at(0, 1.4 * sd, 14.6), at(0, 2.6 * sd, 17.4), 0.35 * z, 0.3 * z, T.teal); b.ball(at(0, 2.7 * sd, 17.8), V3(repeating: 0.8 * z), I, T.yellow) }
        case 8:                                                        // a giant made of stone
            part(2); for sd in [Float(1), -1] { b.limb(at(0, 2 * sd, 1), at(0, 1.7 * sd, 4.4), 1.9 * z, 1.7 * z, T.tan) }
            part(3); b.ball(at(0, 0, 8.4), r(3.4, 4.2, 3.9), I, T.tan)
            part(4); for sd in [Float(1), -1] { b.ball(at(0, 4.4 * sd, 10.4), V3(repeating: 2.2 * z), I, T.tan); b.limb(at(0.4, 4.9 * sd, 9.4), at(1.8, 5.2 * sd, 5), 1.4 * z, 1.8 * z, T.tan); b.ball(at(2, 5.2 * sd, 4.2), V3(repeating: 2.1 * z), I, T.brown) }
            part(5); b.ball(at(1, 0, 12.6), r(2.0, 2.1, 1.8), I, T.tan)
            part(6); b.box(at(2.3, 0, 13.6), r(0.9, 2.0, 0.5), I, T.brown); eyes(3.1, 0.9, 12.7, 0xffdc62)
            part(7); b.ball(at(2.6, 0, 8.8), r(0.9, 1.3, 1.3), I, T.orange, flat: 0.4)
        case 9:                                                        // a ninja, always ready
            part(1); b.limb(at(-1.6, 2.6, 6), at(-2, -2.8, 15), 0.5 * z, 0.45 * z, T.steel)
            person(T.black, legs: T.black, boots: T.black, gloves: T.red, face: T.black, left: V3(3.4, 2.2, 9), right: V3(3.6, -2, 7.4))
            part(6); b.ball(at(0.8, 0, 12.8), r(1.7, 1.8, 0.7), I, T.skin, flat: 0.3); eyes(2.6, 0.8, 12.9)
            part(7); b.ball(at(0, 0, 14), r(2.15, 2.25, 0.6), I, T.red); b.limb(at(-1.8, 0, 14), at(-4.4, 1.6, 12.4), 0.7 * z, 0.5 * z, T.red); b.limb(at(0, 0, 6), at(0, 0, 6.6), 2.1 * z, 2.1 * z, T.red)
        case 10:                                                       // the queen of the comets
            cape(T.purple, 1.4)
            person(T.pink, legs: T.white, boots: T.yellow, gloves: T.yellow, left: V3(0.8, 3.9, 6.8), right: V3(1.6, -4.4, 13.6), wide: 0.95)
            part(6); b.limb(at(-0.6, 0, 13.6), at(-2, 0, 8.6), 2.3 * z, 1.7 * z, T.brown); b.ball(at(-0.4, 0, 14), r(2.0, 2.2, 1.4), I, T.brown)
            part(7); b.limb(at(0.6, 0, 14.6), at(0.8, 0, 16), 1.5 * z, 0.5 * z, T.yellow); eyes(2.2, 0.8, 12.8)
            part(8); b.ball(at(1.8, -4.6, 15.2), V3(repeating: 1.2 * z), I, T.yellow, flat: 0.4)
        default:                                                       // a very small robot on wheels
            part(2); for sd in [Float(1), -1] { b.ball(at(0, 2.4 * sd, 2), r(2.1, 0.8, 2.1), I, T.black) }
            part(3); b.limb(at(0, 0, 2.6), at(0, 0, 6.4), 2.5 * z, 2.7 * z, T.yellow)
            part(4); b.ball(at(0, 0, 8.6), r(2.9, 3.0, 2.6), I, T.yellow)
            part(5); b.ball(at(2.1, 0, 8.8), r(1.2, 1.7, 1.5), I, T.black); b.dot(at(3.3, 0, 9.2), V3(1, 0, 0), 2, 2, 0x5fd8cc, slack: 4)
            part(6); b.limb(at(0, 0, 11), at(-0.6, 0, 13.4), 0.35 * z, 0.35 * z, T.black); b.ball(at(-0.6, 0, 13.8), V3(repeating: 0.8 * z), I, T.red); for sd in [Float(1), -1] { b.limb(at(0, 2.6 * sd, 5.6), at(2, 3.6 * sd, 4.4), 0.6 * z, 0.8 * z, T.steel) }
        }
    }
}

extension Builder {
    /// Pixel letters on a wall that looks forward. y is where it starts, z the upper edge.
    mutating func sign(_ text: String, x: Float, y: Float, z: Float, _ hex: UInt32) {
        let g = Bitmap.glyphs(text, big: false)
        for (j, row) in g.rows.enumerated() { for (i, on) in row.enumerated() where on { dot(V3(x, y + (Float(i) + 0.5) * View3D.floor, z - Float(j) * View3D.up), V3(1, 0, 0), 1, 1, hex, slack: 5) } }
    }
}

extension Furniture {
    private static let I = matrix_identity_float3x3
    private static let leaf = Ramp(0x4fbf8a, 0x2f9f70, 0x237d58, 0x1a5f43, 0x124530)
    private static let gold = Ramp(0xffe07a, 0xf2b92c, 0xc99427, 0xa2761f, 0x775616), night = Ramp(0x2f5fa8, 0x23488a, 0x1b3868, 0x142a50, 0x0d1c38), ray = Ramp(0x4b86d0, 0x3a6fb8, 0x2b5590, 0x1f3f6c, 0x152b4c), snow = Ramp(0xffffff, 0xf4f1ea, 0xd8d6d4, 0xb0b0b4, 0x86878e), rose = Ramp(0xf0604a, 0xd8432f, 0xaa3022, 0x82231a, 0x5c1812), lamp = Ramp(0xfffbe0, 0xfff0b0, 0xffdf80, 0xf0c050, 0xc89a38), ebony = Ramp(0x50535c, 0x383b45, 0x272931, 0x1b1d25, 0x121317)

    /// A small stage for the action figures: white steps, a comic sky with sun rays behind them, and a sign on top.
    /// The second star adds a third step, the third one lamps all around.
    static func showcase(_ stars: Int, at p: V2) -> Furniture {
        Furniture(x: p.x, y: p.y, yaw: 90, half: V2(23, 13), shadow: 6) { b, r in
            r = [night, snow, gold, rose, ray, lamp, ebony]
            let W: Float = 32, top: Float = stars > 1 ? 63 : 51
            b.part = 1; b.box(V3(0, 0, 1.2), V3(18, W, 1.2), I, 6)
            b.part = 2; b.box(V3(-0.4, 0, 4.4), V3(17.6, W - 0.6, 2), I, 0)
            for (k, q) in steps(stars).enumerated() {
                b.part = UInt8(3 + k * 3); b.box(V3(q.x, 0, 2.4 + (q.top - 2.4) / 2), V3(q.deep, W - 1.4, (q.top - 2.4) / 2), I, 0)
                b.part += 1; b.box(V3(q.x, 0, q.top - 0.7), V3(q.deep + 0.5, W - 0.8, 0.7), I, 1)
                b.part += 1; b.box(V3(q.x + q.deep + 0.3, 0, q.top - 2.0), V3(0.5, W - 0.8, 0.55), I, 2)
                for y in stride(from: Float(-24), through: 24, by: 12) { b.box(V3(q.x + q.deep + 0.7, y, q.top - 4.2), V3(0.2, 2.1, 1.1), I, 1, flat: 0.2); b.dot(V3(q.x + q.deep + 1.2, y, q.top - 4.2), V3(1, 0, 0), 2, 1, 0xd8432f, slack: 3) }          // price tags
            }
            // the sky
            b.part = 14; b.box(V3(-17, 0, top / 2 + 3), V3(0.9, W, top / 2 - 3), I, 0)
            let sun = V2(0, 20)
            for i in 0..<64 { for j in 0..<Int((top - 8) / View3D.up) {
                let y = W - 1.6 - Float(i) * View3D.floor, z = top - 2.4 - Float(j) * View3D.up
                if y < -W + 1.6 { continue }
                let d = V2(y, z) - sun, l = simd_length(d), a = atan2(d.y, d.x) / (2 * .pi) * 18
                let on = l < 9 || Int(floor(a)) % 2 == 0, spot = l > 34 && (i + j) % 4 == 0 && j % 2 == 0
                if l < 9 { b.dot(V3(-16, y, z), V3(1, 0, 0), 1, 1, 0xffdc62, slack: 2) } else if spot { b.dot(V3(-16, y, z), V3(1, 0, 0), 1, 1, 0x7fb2ec, slack: 2) } else if on { b.dot(V3(-16, y, z), V3(1, 0, 0), 1, 1, l < 24 ? 0x4b86d0 : 0x3a6fb8, slack: 2) }
            } }
            // frame and sign
            b.part = 15; for y in [W + 0.3, -W - 0.3] { b.box(V3(-16.6, y, top / 2 + 1), V3(1.5, 0.9, top / 2), I, 2) }
            b.part = 16; b.box(V3(-16.4, 0, top + 6), V3(1.8, W + 1.2, 6.4), I, 3)
            b.part = 17; b.box(V3(-14.4, 0, top + 0.1), V3(0.4, W + 1.2, 0.8), I, 2); b.box(V3(-14.4, 0, top + 11.9), V3(0.4, W + 1.2, 0.8), I, 2)
            let g = Bitmap.glyphs("HEROES", big: false)
            b.sign("HEROES", x: -14.3, y: -Float(g.w) / 2 * View3D.floor, z: top + 11.4, 0xffe9a0)
            if stars > 2 {
                b.part = 18
                for y in stride(from: Float(-30), through: 30, by: 7.5) { b.ball(V3(-14.6, y, top + 13.6), V3(repeating: 1.7), I, 5, flat: 0.6) }
                for h in stride(from: Float(8), through: top - 4, by: 7.4) { for y in [W + 0.6, -W - 0.6] { b.ball(V3(-14.8, y, h), V3(repeating: 1.5), I, 5, flat: 0.6) } }
            }
        }
    }
    private static func steps(_ stars: Int) -> [(x: Float, deep: Float, top: Float)] { stars > 1 ? [(11.6, 5.6, 8), (0.6, 5.6, 19), (-10.6, 5.6, 31)] : [(9, 8, 8), (-8, 8, 20)] }
    /// Where the figures stand, and which one: small ones in front, big ones at the back. In this order they come and go.
    static func places(_ stars: Int) -> [(p: V3, kind: Int)] {
        let q = steps(stars), rows: [[Int]] = stars > 1 ? [stars > 2 ? [3, 7, 11, 9, 6] : [3, 7, 11, 9], stars > 2 ? [5, 0, 4, 10] : [6, 0, 4, 5], [1, 8, 2]] : [[3, 10, 11, 7], [1, 0, 2]]
        var out: [(p: V3, kind: Int)] = []
        for (k, row) in rows.enumerated() { for (i, t) in row.enumerated() { out.append((V3(q[k].x + (k == 0 ? 0.6 : 0), 24.5 - 49 * Float(i) / Float(row.count - 1), q[k].top + 0.1), t)) } }
        let n = out.count
        return (0..<n).map { out[($0 * 5 + 1) % n] }                     // no gaps at one end only (5 never divides 7, 11 or 12)
    }

    /// The low shelf in the middle of the store. People can walk around it and look over it.
    static func island(_ stars: Int, _ which: Layout.Piece, at p: V2) -> Furniture {
        let title = which == .island ? "TOP 10" : which == .island2 ? "NEW" : "CLASSIC", board = which == .island ? (stars > 2 ? 0 : 5) : which == .island2 ? 6 : 7
        return Furniture(x: p.x, y: p.y, yaw: 0, half: V2(10, 28), shadow: 5) { b, r in
            r = [stars > 2 ? rose : stars > 1 ? night : Ramp(0xf0b878, 0xe0a05c, 0xb97d3c, 0x96642f, 0x714a22), snow, gold, ebony, lamp, rose, ray, leaf]
            let W: Float = 39, n = rows(stars)
            b.part = 1; b.box(V3(0, 0, 1.4), V3(13.4, W - 1, 1.4), I, 3)
            for k in 0..<n {
                let x = 14 - Float(k) * 2.6, z = 2.8 + Float(k) * tall
                b.part = UInt8(2 + k * 3); b.box(V3(0, 0, z + tall / 2), V3(x - 1.2, W - 0.6, tall / 2), I, 1)
                b.part += 1; b.box(V3(x - 0.4, 0, z + 0.9), V3(0.9, W - 0.4, 0.9), I, 0)          // the ledge the comics stand on
                b.part += 1; b.box(V3(0, 0, z + tall - 0.3), V3(x - 0.9, W - 0.4, 0.5), I, 0)
            }
            let h = 2.8 + Float(n) * tall
            b.part = 13; for y in [W, -W] { b.box(V3(0, y, h / 2), V3(12.4 - Float(n) * 0.8, 0.9, h / 2), I, 0) }
            for (i, j) in [(0, 3), (1, 2), (0, 2), (-1, 2), (3, 1), (2, 1), (1, 1), (0, 1), (-1, 1), (-2, 1), (-3, 1), (2, 0), (1, 0), (0, 0), (-1, 0), (-2, 0), (2, -1), (1, -1), (-1, -1), (-2, -1), (2, -2), (-2, -2)] { b.dot(V3(Float(i) * View3D.floor, -W - 1, h / 2 + 2 + Float(j) * View3D.up), V3(0, -1, 0), 1, 1, 0xffe9a0, slack: 5) }          // a star at the end
            // the sign on top
            b.part = 14; for y in [Float(18), -18] { b.limb(V3(0, y, h), V3(0, y, h + 5), 0.8, 0.8, 3) }
            let g = Bitmap.glyphs(title, big: false), wide = max(24, Float(g.w) / 2 * View3D.floor + 4)
            b.part = 15; b.box(V3(0, 0, h + 9.6), V3(1.1, wide, 6), I, board)
            b.part = 16; b.box(V3(1, 0, h + 4), V3(0.4, wide, 0.6), I, 2); b.box(V3(1, 0, h + 15.2), V3(0.4, wide, 0.6), I, 2)
            b.sign(title, x: 1.6, y: -Float(g.w) / 2 * View3D.floor, z: h + 14.6, 0xffffff)
            if stars > 2 { b.part = 17; for y in stride(from: Float(-23), through: 23, by: 7.6) { b.ball(V3(0.6, y, h + 17), V3(repeating: 1.5), I, 4, flat: 0.6) } }
        }
    }
    private static let tall: Float = 13
    private static func rows(_ stars: Int) -> Int { stars > 1 ? 3 : 2 }
    /// Where the comics stand on it, seen from the front.
    static func covers(_ stars: Int) -> [V3] {
        let across = stars > 2 ? 8 : 6, n = rows(stars)
        let all = (0..<n).flatMap { k in (0..<across).map { i in V3(14.4 - Float(k) * 2.6, 32.4 - 64.8 * Float(i) / Float(across - 1), 4.6 + Float(k) * tall) } }
        return (0..<all.count).map { all[($0 * 7 + 3) % all.count] }     // 7 never divides 12, 18 or 24
    }
    /// One comic with its cover to the front.
    static func cover(_ b: inout Builder, _ kind: Int, _ i: Int, _ p: V3) {
        let c = [Tint.red, Tint.blue, Tint.teal, Tint.purple][kind % 4], light: UInt32 = [0xffdc62, 0xfffdf6, 0xffdc62, 0xa4e67e][kind % 4], deep: UInt32 = [0x82231a, 0x112d54, 0x104744, 0x392554][kind % 4]
        b.part = UInt8(1 + i % 5)
        b.box(p + V3(0, 0, 5), V3(0.45, 3.9, 4.9), I, c)
        let s = View3D.floor, u = View3D.up
        func px(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ hex: UInt32) { for a in 0..<w { for d in 0..<h { b.dot(p + V3(0.9, (Float(x + a) - 2) * s, 9 - Float(y + d) * u), V3(1, 0, 0), 1, 1, hex, slack: 3) } } }
        px(0, 0, 5, 1, 0xfffdf6)
        switch i % 4 { case 0: px(1, 3, 3, 3, light); px(2, 2, 1, 1, light); case 1: px(2, 2, 2, 2, light); px(1, 4, 4, 2, deep); case 2: px(0, 3, 5, 1, deep); px(1, 4, 3, 2, light); default: px(1, 2, 1, 4, light); px(3, 3, 1, 3, light) }
    }
}
