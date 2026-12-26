import Foundation
import simd

/// Small pictures of the gadgets for the shop, drawn with the same shapes as everything else in the store.
extension Bitmap {
    static func gadget(_ g: Gadget, step: Int) -> Bitmap {
        let cv = PixelCanvas(w: 34, h: 32, ax: 17, ay: 26), I = matrix_identity_float3x3
        var out = Bitmap(34, 32, ax: 17, ay: 26)
        if g.isRobot {
            let t = Thing(g == .robot ? .robot(step) : g == .stacker ? .stacker(step, step > 1 ? 9 : 4) : g == .drone ? .drone(step) : .barista(step), .zero, yaw: 45)
            t.spin = 1.2; t.draw(into: cv, lift: g == .drone ? 9 : 0)
        } else {
            var b = Builder(yaw: rad(g == .shoes || g == .scanner ? -32 : g == .cap ? 0 : 45))
            // 0 red, 1 blue, 2 yellow, 3 steel, 4 dark, 5 teal, 6 orange, 7 paper
            let ramps = [Ramp(0xe0523f, 0xcf3f33, 0xa8322a, 0x842720, 0x5f1c18), Ramp(0x3a86d8, 0x2468b4, 0x1d5290, 0x173f70, 0x102c50), Ramp(0xffd257, 0xeab32f, 0xc99427, 0xa2761f, 0x775616), Ramp(0xf4f7f9, 0xcfd6dc, 0xa3adb7, 0x77828e, 0x4c5663),
                         Ramp(0x4b4e55, 0x383a44, 0x25262e, 0x1b1d25, 0x121317), Ramp(0x5ce0d4, 0x2bb5ab, 0x1f9c93, 0x197c75, 0x0d4340), Ramp(0xffb45c, 0xf2933a, 0xcf7226, 0xa2561c, 0x743b13), Ramp(0xfffdf6, 0xf2eada, 0xded7c9, 0xb4afa7, 0x8d8a86)]
            switch g {
            case .shoes:
                let m = [0, 0, 1, 2, 0, 5][step]
                b.origin = V3(-3, 0, step > 1 ? 7 : 3)
                b.part = 1
                b.limb(V3(-3, 0, 2.6), V3(7.4, 0, 1.6), 4.0, 3.0, m, side: V3(0, 1, 0), wide: 1.1)
                b.limb(V3(-3.4, 0, 2), V3(-3.6, 0, step > 1 ? 12 : 7.5), 3.9, 3.7, m)
                b.part = 2; b.limb(V3(-3.6, 0, step > 1 ? 11.6 : 7.6), V3(-3.6, 0, step > 1 ? 12.6 : 8.4), 3.9, 3.9, 7)
                b.limb(V3(-4.2, 0, -1.0), V3(8.4, 0, -1.0), 1.5, 1.4, 7, side: V3(0, 1, 0), wide: 2.4, thin: 0.9)
                b.dot(V3(1, 4, 4), V3(0, 1, 0.3), 2, 1, 0xfffdf6, slack: 5); b.dot(V3(4, 3.6, 3), V3(0, 1, 0.3), 2, 1, 0xfffdf6, slack: 5)
                if step == 2 { for k in 0..<3 { b.part = UInt8(3 + k % 2); for x in [Float(-3), 6] { b.limb(V3(x - 1, 0, -3 - Float(k) * 1.7), V3(x + 1, 0, -3 - Float(k) * 1.7), 0.8, 0.8, 3, side: V3(0, 1, 0), wide: 3, light: k % 2 == 0 ? 0.2 : -0.2) } } }
                if step == 5 { b.part = 3; for x in [Float(-2), 5.4] { b.ball(V3(x, 0, -4.6), V3(3.6, 3, 1.2), I, 7, flat: 0.8); b.dot(V3(x - 1, 2, -6), V3(0, 1, 0), 3, 1, 0x7ff0e4, slack: 6) } }
                if step == 3 || step == 4 { b.part = 3; b.limb(V3(-4, 0, -2.6), V3(8, 0, -2.6), 1, 1, 3, side: V3(0, 1, 0), wide: 1.6); b.part = 4; for x in [Float(-4), 2.2, 8.4] { b.ball(V3(x, 0, -5), V3(2.3, 1.8, 2.3), I, step == 4 ? 5 : 4, flat: 0.15); b.dot(V3(x, 2, -5), V3(0, 1, 0), 1, 1, 0xfffdf6, slack: 3) } }
                if step == 4 { b.part = 5; b.limb(V3(-6, 0, 6), V3(-9.6, 0, 5), 1.8, 2.6, 3); b.ball(V3(-12.0, 0, 4.4), V3(3, 1.9, 1.9), I, 6, flat: 0.5) }
            case .strength:
                if step == 1 {
                    for sd in [Float(1), -1] { b.part = sd > 0 ? 1 : 4; let o = V3(0, 8.0 * sd, 0); b.limb(o + V3(0, 0, 3), o + V3(0, 0, 6), 3.6, 3.6, 2); b.part += 1; b.ball(o + V3(0.5, 0, 11), V3(4.4, 4.6, 5.2), I, 6); b.part += 1; b.limb(o + V3(2, -3.4 * sd, 9), o + V3(3, -6 * sd, 13.5), 1.9, 1.7, 6) }
                } else if step == 2 {
                    b.part = 1; b.ball(V3(0, 0, 9), V3(10.5, 10.5, 9), I, 4, clip: SIMD4(0, 0, 1, 0.28), clip2: SIMD4(0, 0, -1, 0.28))
                    b.part = 2; b.box(V3(10.0, 0, 9), V3(1.2, 4.2, 3.6), I, 2); b.part = 3; b.box(V3(11.4, 0, 9), V3(0.4, 1.8, 1.6), I, 5, flat: 0.3)
                } else {
                    for sd in [Float(1), -1] {
                        let el = V3(-1, 11 * sd, 11), tip = V3(5, 7.5 * sd, 18), d = simd_normalize(tip - el)
                        b.part = sd > 0 ? 2 : 6; b.limb(V3(-2, 3 * sd, 6), el, 1.9, 1.7, 3); b.ball(el, V3(repeating: 2.6), I, step > 3 ? 2 : 6); b.part += 1; b.limb(el, tip, 1.7, 1.5, 3); b.part += 1
                        for k in [Float(1), -1] { let o = V3(0, k, 0); b.limb(tip + o * 1.4, tip + d * 3 + o * 3.2, 1.2, 1, 6); b.limb(tip + d * 3 + o * 3.2, tip + d * 5.6 + o * 1.4, 1, 0.8, 6) }
                    }
                    b.part = 1; b.limb(V3(-2, 0, 2), V3(-2, 0, 9), 4.4, 4, 3, side: V3(0, 1, 0), wide: 1.3); b.dot(V3(2, 0, 7), V3(1, 0, 0), 2, 2, 0xcf3f33, slack: 5)
                }
            case .scanner:
                b.part = 1; b.limb(V3(-3, 0, 2), V3(-1, 0, 9), 2.3, 2.5, 4)
                b.part = 2; b.box(V3(2, 0, 13), V3(7, 3.2, 3), rotY(0.12), 2); b.part = 3; b.box(V3(8.6, 0, 12.2), V3(1, 3.6, 3.2), rotY(0.12), 0, flat: 0.3)
                if step > 1 { b.part = 4; b.box(V3(1, 0, 18.4), V3(5, 2.4, 2), rotY(0.12), step > 2 ? 0 : 5) }
                if step > 2 { for (x, z) in [(0, 2), (-1, 1), (0, 1), (1, 1), (0, 0), (-1, -1), (1, -1)] as [(Float, Float)] { b.dot(V3(1 + x * 1.4, 3.6, 13 + z * 1.2), V3(0, 1, 0), 1, 1, 0xfffdf6, slack: 5) } }
            case .magnet:
                let m = step > 1 ? 2 : 0
                for sd in [Float(1), -1] { b.part = 1; b.limb(V3(0, 6.4 * sd, 13), V3(0, 6.4 * sd, 7), 2.8, 2.8, m); b.part = 2; b.limb(V3(0, 6.4 * sd, 6), V3(0, 6.4 * sd, 3), 2.8, 2.8, step > 2 ? 5 : 7) }
                if step > 2 { for (y, z) in [(-12, 18), (12, 20), (-11, 3), (12, 5)] as [(Float, Float)] { b.dot(V3(2, y, z), V3(1, 0, 0), 1, 1, 0xffffff, slack: 9) } }
                b.part = 1
                for k in 0..<6 { let a = Float(k) * .pi / 6, c = a + .pi / 6; b.limb(V3(0, cos(a) * 6.4, 13 + sin(a) * 6.4), V3(0, cos(c) * 6.4, 13 + sin(c) * 6.4), 2.8, 2.8, m) }
            case .tie:
                let m = step > 2 ? 5 : step > 1 ? 2 : 0
                for sd in [Float(1), -1] { b.part = 1; b.limb(V3(0, 1.6 * sd, 10), V3(0, 9.4 * sd, 10 + 1.6 * sd), 1.8, 5.2, m, side: V3(0, 0, 1), wide: 1, thin: 0.6) }
                b.part = 2; b.ball(V3(1.6, 0, 10), V3(2.4, 2.6, 2.8), I, step > 1 ? 0 : 2)
                if step > 1 { for (y, z) in [(-9, 13), (-7, 7), (7, 13), (9, 9)] as [(Float, Float)] { b.dot(V3(3, y, z), V3(1, 0, 0), 1, 1, 0xfffdf6, slack: 8) } }
            case .arm:
                for i in 0..<5 { b.part = UInt8(2 + i % 2); let y = -10 + Float(i) * 3.4; b.limb(V3(0, y, 4 + (i % 2 == 0 ? 0 : 7)), V3(0, y + 3.4, 4 + (i % 2 == 0 ? 7 : 0)), 1.1, 1.1, 6); b.limb(V3(-1, y, 4 + (i % 2 == 0 ? 7 : 0)), V3(-1, y + 3.4, 4 + (i % 2 == 0 ? 0 : 7)), 1.1, 1.1, 3) }
                b.part = 6; b.limb(V3(0, 7, 7.5), V3(0, 9, 7.5), 2.4, 2.4, 3)
                if step > 1 { b.part = 7; b.limb(V3(2, 12, 18), V3(2, 12, 5), 0.8, 0.8, 6); for k in -2...2 { b.part = UInt8(8 + (k + 2) % 2); b.limb(V3(2, 12 + Float(k) * 1.2, 5), V3(2, 12 + Float(k) * 2, -2), 1.1, 1.3, 2) }; b.part = 10 } else { b.part = 7 }
                b.ball(V3(0, 12.6, 8), V3(4, 4.4, 4.4), I, 0); b.limb(V3(2, 10.6, 11), V3(2, 12.8, 13), 1.6, 1.5, 0)
            case .specs:
                for sd in [Float(1), -1] { b.part = 1; b.ball(V3(0, 5.6 * sd, 10), V3(2.2, 5.0, 5.0), I, 4); b.part = 2; b.ball(V3(1.8, 5.6 * sd, 10), V3(1.6, 3.5, 3.5), I, step > 1 ? 0 : 5, flat: 0.25); b.dot(V3(4, 5.6 * sd + 1, 11.6), V3(1, 0, 0), 1, 2, 0xfffdf6, slack: 5); b.part = 3; b.limb(V3(0, 10 * sd, 11), V3(-8, 10 * sd, 11), 1, 0.9, 4) }
                b.part = 3; b.limb(V3(1, -1.4, 11), V3(1, 1.4, 11), 1.1, 1.1, 4)
            case .cap:
                b.part = 1; b.ball(V3(0, 0, 4), V3(9, 9, 9), I, 2, clip: SIMD4(0, 0, -1, 0)); b.limb(V3(6, 0, 4.4), V3(12, 0, 3.6), 1.3, 1, 0, side: V3(0, 1, 0), wide: 4)
                b.part = 2; b.limb(V3(0, 0, 12), V3(0, 0, 17), 0.9, 0.9, 3)
                b.part = 3; for k in [Float(1), -1] { b.limb(V3(0, 0, 17), V3(-4 * k, 11.5 * k, 17), 1, 1.8, 0, side: V3(1, 0.35, 0), wide: 1.5, thin: 0.6, light: 0.2) }; b.ball(V3(0, 0, 17.6), V3(repeating: 1.7), I, 2)
                if step > 1 { b.part = 5; for k in [Float(1), -1] { b.limb(V3(0, 0, 20.4), V3(10 * k, 6 * k, 20.4), 1, 1.7, 1, side: V3(0.4, 1, 0), wide: 1.5, thin: 0.6, light: 0.2) }; b.ball(V3(0, 0, 21), V3(repeating: 1.6), I, 2) }
                if step > 2 { for k in [Float(1), -1] { b.part = 7; b.limb(V3(-5, 9.6 * k, 1), V3(-5, 9.6 * k, 9), 2.4, 2.4, 7); b.ball(V3(-5, 9.6 * k, 10.4), V3(2.4, 2.4, 2.8), I, 0); b.part = 8; b.limb(V3(-5, 9.6 * k, 0), V3(-5, 9.6 * k, -4), 2, 0.5, 6, light: 0.5) } }
            case .tools:
                b.part = 1; b.limb(V3(0, -11, 7), V3(0, 11, 7), 2.6, 2.6, step > 1 ? 1 : 4, side: V3(0, 0, 1), wide: 1.1, thin: 0.5); b.part = 2; b.box(V3(2, 0, 7), V3(0.8, 3, 2.8), I, 2)
                for (y, c) in [(-7, 0), (7, 5)] as [(Float, Int)] { b.part = 3; b.box(V3(2, y, 4), V3(1.4, 3, 4), I, 6); b.part = c == 0 ? 4 : 5; b.limb(V3(2.4, y, 7), V3(2.4, y, 14), 1, 1, c == 0 ? 3 : c); if c == 0 { b.ball(V3(2.4, y, 15), V3(1, 2.6, 2.4), I, 3); b.dot(V3(4, y, 17), V3(1, 0, 0), 1, 2, 0x25262e, slack: 6) } }
                if step > 1 { b.part = 6; b.limb(V3(5, -3, 11), V3(5, 5, 20), 1.6, 1.6, 2); b.ball(V3(5, 6, 21), V3(1.4, 3.2, 3.2), I, 2); b.dot(V3(7, 7, 23), V3(1, 0, 0), 2, 2, 0x25262e, slack: 6) }
            case .watch:
                b.part = 1; b.limb(V3(0, 0, -1), V3(0, 0, 21), 3.4, 3.4, step > 1 ? 0 : 1, side: V3(0, 1, 0), wide: 1.2, thin: 0.5)
                b.part = 2; b.limb(V3(1, 0, 10), V3(3.4, 0, 10), 7.6, 7.2, step > 1 ? 2 : 3, side: V3(0, 1, 0), wide: 1); b.part = 3; b.limb(V3(3.4, 0, 10), V3(4.4, 0, 10), 5.4, 5.4, 7, side: V3(0, 1, 0), wide: 1)
                for k in 0..<3 { b.dot(V3(5.4, 0, 10 + Float(k) * 1.3), V3(1, 0, 0), 1, 1, 0x25262e, slack: 5); if k < 2 { b.dot(V3(5.4, Float(k) * 1.5, 10), V3(1, 0, 0), 1, 1, 0xcf3f33, slack: 5) } }
                b.part = 4; b.limb(V3(2, 7, 10), V3(2, 9.4, 10), 1.3, 1.3, 2)
            case .suit:
                if step > 1 { b.part = 1; b.limb(V3(-3, 0, 19), V3(-4, 0, 0), 6, 11, 0, side: V3(0, 1, 0), wide: 1.1, thin: 0.3) }
                b.part = 2; b.limb(V3(0, 0, 3), V3(0, 0, 15), 5.4, 7, 1, side: V3(0, 1, 0), wide: 1.25); b.part = 3; for sd in [Float(1), -1] { b.limb(V3(0, 8.4 * sd, 15.4), V3(1, 11.4 * sd, 7), 3, 2.6, 1); b.part += 1 }
                b.part = 6; b.limb(V3(0, 0, 2), V3(0, 0, 3.8), 5.6, 5.6, 2, side: V3(0, 1, 0), wide: 1.2)
                for (y, z) in [(0, 3), (-2, 1.6), (-1, 1.6), (0, 1.6), (1, 1.6), (2, 1.6), (-1, 0.4), (0, 0.4), (1, 0.4), (-1.6, -0.9), (1.6, -0.9)] as [(Float, Float)] { b.dot(V3(7, y * 1.5, 10 + z * 1.2), V3(1, 0, 0), 1, 1, 0xffdc62, slack: 6) }
            default: break
            }
            for p in b.prims { cv.draw(p) }
            cv.finish(ramps, dots: b.dots)
        }
        for i in 0..<cv.w * cv.h { out.px[i] = cv.color[i] }
        return out
    }
}
