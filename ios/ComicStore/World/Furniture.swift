import simd

/// Things that get built into the store. Shapes are in model units: forward, left, up.
struct Furniture {
    var x: Float, y: Float, z: Float = 0, yaw: Float
    var half: V2                       // footprint on the floor, along x and y
    var shadow: Float = 5
    var solid = true
    var shape: (inout Builder, inout [Ramp]) -> Void
    func moved(_ d: V2) -> Furniture { var f = self; f.x += d.x; f.y += d.y; return f }

    private static let I = matrix_identity_float3x3
    private static let white = Ramp(0xfffdf6, 0xf2eada, 0xc9c4ba, 0xa39e95, 0x827e78), wood = Ramp(0xf0b878, 0xe0a05c, 0xb97d3c, 0x96642f, 0x714a22), dark = Ramp(0x5a5d66, 0x464953, 0x33353e, 0x25262e, 0x1b1d25)
    private static let blue = Ramp(0x3a86d8, 0x2468b4, 0x1d5290, 0x173f70, 0x102c50), red = Ramp(0xe0523f, 0xcf3f33, 0xa8322a, 0x842720, 0x5f1c18), teal = Ramp(0x2bb5ab, 0x1f9c93, 0x197c75, 0x135e59, 0x0d4340), yellow = Ramp(0xffd257, 0xeab32f, 0xc99427, 0xa2761f, 0x775616)
    private static let glow = Ramp(0xfff3b8, 0xffe07a, 0xf5c04a, 0xd99a30, 0xb0761c), purple = Ramp(0x9a74b8, 0x754f91, 0x5d3f74, 0x432e56, 0x2f213e)

    /// A dust sheet over the part of the shelf John cannot afford yet.
    static func sheet() -> Furniture {
        Furniture(x: 9, y: 83, yaw: 0, half: V2(10, 41), shadow: 3, solid: false) { b, r in
            r = [Ramp(0xe9e4d8, 0xcfc9bc, 0xaaa498, 0x8e887d, 0x716c63), Ramp(0xd8d2c5, 0xb9b3a6, 0x98928a, 0x7f7a70, 0x67625a)]
            let H: Float = 89 * View3D.up / 2
            b.box(V3(0, 0, H), V3(15.5, 57.5, H), I, 0)
            b.part = 2
            for k in 0..<9 { let y = -52 + Float(k) * 13; b.limb(V3(15.6, y, 1), V3(15.0, y + 2.4, H * 2 - 3), 1.5, 0.4, k % 2 == 0 ? 1 : 0, light: k % 2 == 0 ? -0.1 : 0.25) }
        }
    }
    static func bin(_ stars: Int) -> Furniture {
        Furniture(x: 168, y: 284, yaw: 270, half: V2(15, 8), shadow: 4) { b, r in
            r = [stars > 1 ? red : wood, white, blue, yellow, teal, red, dark]
            b.box(V3(0, 0, 9), V3(10, 20, 9), I, 0)
            b.part = 2
            b.box(V3(0, 0, 18.2), V3(8.6, 18.4, 0.3), I, 6)
            for k in 0..<11 { b.part = UInt8(3 + k % 2); b.box(V3(Float(k % 3) - 1, -16 + Float(k) * 3.2, 19.4), V3(6.4, 0.9, 3 + Float(k * 7 % 4) * 0.5), rotX(0.14), [2, 1, 3, 4, 5][k % 5]) }
            b.part = 8
            b.limb(V3(-9, 19, 14), V3(-9, 19, 38), 0.8, 0.8, 6)
            b.box(V3(-9, 14, 34), V3(0.8, 7, 5), I, 3)
            for (y, z) in [(15.5, 37), (14.5, 37.4), (13.0, 36.8), (14.3, 35.2), (13.2, 33.4), (14.4, 32), (15.6, 32.4)] as [(Float, Float)] { b.dot(V3(-9.9, y, z), V3(-1, 0, 0.2), 1, 1, 0xa8322a, slack: 5) }
        }
    }
    static func chair(_ i: Int, _ stars: Int) -> Furniture {
        let c = [teal, stars > 1 ? purple : yellow][i % 2]
        return Furniture(x: 76 + Float(i) * 27, y: 13, yaw: 90, half: V2(10, 9), shadow: 5) { b, r in
            r = [c, wood, white]
            for (x, y) in [(9, 9), (9, -9), (-9, 9), (-9, -9)] as [(Float, Float)] { b.limb(V3(x, y, 0), V3(x * 0.9, y * 0.9, 5), 0.8, 1.1, 1) }
            b.part = 2
            b.box(V3(0, 0, 8), V3(11, 11.5, 4), I, 0)
            b.part = 3
            b.box(V3(1.5, 0, 13), V3(9, 8.4, 1.8), I, 0, flat: 0.1)
            b.part = 4
            b.limb(V3(-10, -8, 24), V3(-10, 8, 24), 4.5, 4.5, 0, side: V3(0, 0, 1), wide: 2.4, thin: 0.8)
            b.part = 5
            for y in [Float(11), -11] { b.limb(V3(-8, y, 16.5), V3(8.5, y, 16.5), 2.9, 2.9, 0) }
        }
    }
    static func lamp(on: Bool) -> Furniture {
        Furniture(x: 116, y: 9, yaw: 90, half: V2(4, 4), shadow: 3) { b, r in
            r = [dark, on ? glow : white]
            b.limb(V3(0, 0, 0.5), V3(0, 0, 1.4), 5, 4.6, 0, thin: 1)
            b.limb(V3(0, 0, 1), V3(0, 0, 46), 0.7, 0.7, 0)
            b.part = 2
            b.limb(V3(0, 0, 44), V3(0, 0, 54), 7, 4.2, 1, clip: SIMD4<Float>(0, 0, -1, 1.5), light: on ? 0.6 : 0)
        }
    }
    static func ac(on: Bool, _ stars: Int) -> Furniture {
        Furniture(x: 4, y: 226, z: 88, yaw: 0, half: V2(5, 14), shadow: 0, solid: false) { b, r in
            r = [white, dark, on ? teal : red, blue]
            b.box(V3(0, 0, 7), V3(6, 17, 6.2), I, 0)
            b.part = 2
            b.box(V3(4.6, 0, 2.6), V3(1.8, 15, 1.2), rotY(on ? -0.6 : 0), 1)
            b.part = 3
            b.box(V3(6.1, 12.5, 9.4), V3(0.3, 1.2, 1.0), I, 2)
            if stars > 1 { b.box(V3(6.1, -8, 9.4), V3(0.3, 4, 0.9), I, 3) }
        }
    }
    static func heater(on: Bool, _ stars: Int) -> Furniture {
        Furniture(x: 167, y: 6, yaw: 90, half: V2(13, 5), shadow: 4) { b, r in
            r = [on ? Ramp(0xffc27a, 0xf59a52, 0xe07a3a, 0xb85a28, 0x8a3f1c) : white, dark]
            for k in 0..<6 { b.part = UInt8(1 + k % 2); b.limb(V3(0, -15 + Float(k) * 6, 5), V3(0, -15 + Float(k) * 6, 24), 2.7, 2.7, 0, side: V3(0, 1, 0), wide: 1.0, thin: 1.1) }
            b.part = 4
            b.box(V3(0, 0, 2.4), V3(2, 17, 0.9), I, 1)
        }
    }
    static func jukebox(on: Bool, _ stars: Int) -> Furniture {
        Furniture(x: 13, y: 18, yaw: 45, half: V2(10, 10), shadow: 5) { b, r in
            r = [red, on ? glow : dark, on ? teal : dark, wood, on ? purple : dark, white]
            b.box(V3(0, 0, 15), V3(8.5, 11, 15), I, 0)
            b.part = 2
            let up = SIMD4<Float>(0, 0, -1, 0)
            b.ball(V3(0, 0, 29.5), V3(8.6, 11, 12), I, 0, clip: up)
            b.part = 3
            b.ball(V3(7.4, 0, 29.5), V3(2.4, 9.6, 10.4), I, 1, clip: up)
            b.part = 4
            b.ball(V3(8.6, 0, 29.5), V3(2.2, 6.4, 7), I, 2, clip: up)
            b.part = 7
            b.box(V3(8.6, 0, 24.5), V3(0.9, 8.6, 3), I, 5)
            b.part = 5
            b.box(V3(8.6, 0, 11), V3(0.6, 8, 7), I, 3)
            b.part = 6
            for sd in [Float(1), -1] { b.limb(V3(8.6, 10 * sd, 2), V3(8.6, 10 * sd, 28), 1.2, 1.2, 4, light: 0.3) }
        }
    }
}
