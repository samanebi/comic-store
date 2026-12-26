import Foundation

/// The people John hires, and everybody who comes for a special reason.
extension Cast {
    private static let coal = Ramp(0x4b4e55, 0x383a44, 0x25262e, 0x1b1d25, 0x121317), grey = Ramp(0xc6c9cc, 0xadb1b4, 0x9a9da1, 0x86898e, 0x636468), cream = Ramp(0xfffff0, 0xf2eada, 0xded7c9, 0xb4afa7, 0x8d8a86)
    private static let hairDark = Ramp(0x3a3436, 0x2b2527, 0x1f1b21, 0x181417, 0x101016), hairBrown = Ramp(0x7a5036, 0x6c452e, 0x543324, 0x472f23, 0x38241d), pale = Ramp(0xffd8b4, 0xf5c096, 0xd9a47e, 0xb5876a, 0x8a6650)

    static func bruno() -> Look {
        var l = Look()
        l.top = coal; l.legs = Ramp(0x2f3a55, 0x232c42, 0x1b2233, 0x141a27, 0x0e121b); l.skin = brown; l.hair = hairDark; l.hairStyle = .bald; l.topStyle = .sweater; l.moustache = true; l.tie = true; l.shades = true; l.size = 1.12; l.cycle = 38; l.speed = 1.05
        l.shoes = coal
        return l
    }
    static func ines() -> Look {
        var l = Look()
        l.top = Ramp(0x5fae7a, 0x3f8f5e, 0x31754b, 0x265c3b, 0x1b432b); l.legs = Ramp(0x8a5a86, 0x6e456b, 0x573655, 0x432941, 0x301d2f); l.skin = tan; l.hair = hairDark; l.hairStyle = .long; l.topStyle = .open; l.glasses = true; l.cycle = 32
        return l
    }
    static func pip() -> Look {
        var l = Look()
        l.top = Ramp(0xffb45c, 0xf2933a, 0xcf7226, 0xa2561c, 0x743b13); l.legs = Ramp(0x5b7fc0, 0x46669f, 0x37507d, 0x2b3f62, 0x1f2d47); l.skin = pale; l.hair = Ramp(0xd9703a, 0xb9552a, 0x96421f, 0x743318, 0x522311); l.hairStyle = .beanie; l.extra = Ramp(0x2bb5ab, 0x1f9c93, 0x197c75, 0x135e59, 0x0d4340); l.topStyle = .tee; l.shortSleeves = true; l.size = 0.92; l.bounce = 1.3; l.gear.tools = 1
        return l
    }
    static func theo() -> Look {
        var l = Look()
        l.top = Ramp(0x4b8fe6, 0x2a6cc0, 0x1f5398, 0x183f74, 0x112d54); l.legs = Ramp(0xe3bf86, 0xccac7a, 0xb5996c, 0x9c805d, 0x73614a); l.skin = brown; l.hair = hairDark; l.hairStyle = .curly; l.topStyle = .sweater; l.apron = true; l.extra = Ramp(0xe0523f, 0xcf3f33, 0xa8322a, 0x842720, 0x5f1c18)
        return l
    }
    static func nora() -> Look {
        var l = Look()
        l.top = Ramp(0xf2707c, 0xd9505f, 0xb33c4a, 0x8c2e3a, 0x64202a); l.legs = coal; l.skin = light; l.hair = Ramp(0xf0cf7a, 0xdcb458, 0xb98f40, 0x967233, 0x6e5326); l.hairStyle = .ponytail; l.extra = Ramp(0xffd257, 0xeab32f, 0xc99427, 0xa2761f, 0x775616); l.topStyle = .tee; l.shortSleeves = true; l.shorts = true; l.speed = 1.2; l.bounce = 1.3
        return l
    }
    static func gus() -> Look {
        var l = Look()
        l.top = Ramp(0x7fa3b8, 0x62879d, 0x4e6d80, 0x3d5665, 0x2b3d49); l.legs = Ramp(0x5b7a8c, 0x486372, 0x394f5c, 0x2c3e48, 0x1f2c33); l.skin = pale; l.hair = grey; l.hairStyle = .cap; l.extra = Ramp(0x4b8fe6, 0x2a6cc0, 0x1f5398, 0x183f74, 0x112d54); l.moustache = true; l.topStyle = .sweater; l.speed = 0.95; l.cycle = 31
        return l
    }
    static func vera() -> Look {
        var l = Look()
        l.top = Ramp(0x8f64c8, 0x754f91, 0x5d3f74, 0x432e56, 0x2f213e); l.legs = coal; l.skin = light; l.hair = grey; l.hairStyle = .bob; l.topStyle = .coat; l.glasses = true; l.speed = 1.15; l.shoes = Ramp(0xe0523f, 0xcf3f33, 0xa8322a, 0x842720, 0x5f1c18)
        return l
    }
    static func look(_ s: Staff) -> Look { switch s { case .mia: mia; case .bruno: bruno(); case .ines: ines(); case .pip: pip(); case .theo: theo(); case .nora: nora(); case .gus: gus(); case .vera: vera() } }

    /// Money is no question.
    static func rich() -> Look {
        var l = Look()
        l.top = Ramp(0xffe07a, 0xf2b92c, 0xc99427, 0xa2761f, 0x775616); l.legs = Ramp(0xfffdf6, 0xf2eada, 0xd8cfbd, 0xb4afa7, 0x8d8a86); l.skin = [light, tan, brown].randomElement()!; l.hair = grey; l.hairStyle = .swept; l.moustache = Bool.random(); l.topStyle = .coat; l.hat = .top; l.shades = true; l.extra = Ramp(0xbb92e8, 0x8f64c8, 0x6e4a9e, 0x533778, 0x392554); l.shoes = coal; l.cover = 0xeab32f; l.speed = 0.95
        return l
    }
    static func teacher() -> Look {
        var l = Look()
        l.top = Ramp(0xa8744c, 0x855433, 0x673f26, 0x4c2e1b, 0x342012); l.legs = Ramp(0x4c7a5e, 0x3c624b, 0x2f4e3b, 0x243c2e, 0x192a20); l.skin = tan; l.hair = hairBrown; l.hairStyle = .bun; l.topStyle = .open; l.glasses = true; l.tie = true
        return l
    }
    static func critic() -> Look {
        var l = random(office)
        l.top = Ramp(0x8d8f98, 0x6e707a, 0x565862, 0x43454d, 0x2f3137); l.topStyle = .coat; l.hairStyle = .beanie; l.extra = coal; l.glasses = true
        return l
    }
    static func star() -> Look {
        var l = random(student)
        l.top = Ramp(0x5fd8cc, 0x2bafa4, 0x208880, 0x186761, 0x104744); l.hair = Ramp(0xffa8c4, 0xec6f9a, 0xc04d76, 0x923858, 0x65263c); l.hairStyle = .curly; l.shades = true; l.topStyle = .open; l.backpack = false
        return l
    }
    /// Came a long way for a comic.
    static func alien() -> Look {
        var l = Look()
        l.skin = Ramp(0xa4e67e, 0x7bcf63, 0x57a84a, 0x40803a, 0x2b572a); l.hair = Ramp(0x7bcf63, 0x57a84a, 0x40803a, 0x33662f, 0x254b25); l.hairStyle = .bald; l.top = Ramp(0xe4ebf2, 0xb8c4d0, 0x8d9aa8, 0x697583, 0x49525d); l.legs = l.top; l.shoes = Ramp(0x5fd8cc, 0x2bafa4, 0x208880, 0x186761, 0x104744); l.hat = .antenna; l.extra = Ramp(0xffdc62, 0xf2b92c, 0xcc9620, 0xa1741a, 0x745313); l.topStyle = .sweater; l.size = 0.86; l.cover = 0x5fd8cc
        return l
    }
    /// What people wear on a theme day.
    static func costume(_ l0: Look, _ s: Style) -> Look {
        var l = l0
        let c = s.colors
        func paint(_ h: UInt32) -> Ramp { .from(h) }
        switch s {
        case .home: return l
        case .manga: l.hat = Bool.random() ? .ears : nil; l.hair = [Ramp(0xffa8c4, 0xec6f9a, 0xc04d76, 0x923858, 0x65263c), Ramp(0x5f86d6, 0x4568b8, 0x34509a, 0x283f7c, 0x1c2d5a), Ramp(0xbb92e8, 0x8f64c8, 0x6e4a9e, 0x533778, 0x392554)].randomElement()!; l.extra = l.hat == nil ? l.extra : l.hair; if [.cap, .beanie].contains(l.hairStyle) { l.hairStyle = .ponytail }
        case .hero: l.cape = true; l.mask = Bool.random(); l.top = paint([0x2f56b8, 0xcf3f33, 0x2f8f5b, 0x754f91].randomElement()!); l.extra = paint([0xcf3f33, 0xeab32f, 0x2468b4].randomElement()!)
        case .horror: l.hat = [.witch, .horns, nil].randomElement()!; l.cape = l.hat == nil; l.extra = paint(0x57427c); if l.hat == nil { l.skin = Ramp(0xdfe8d4, 0xc2d1b4, 0x9db08e, 0x7a8c6d, 0x55634c) }
        case .space: l.hat = Bool.random() ? .helmet : .antenna; l.top = paint([0xdfe6f0, 0x8d9aa8, 0x4fb0e0].randomElement()!); l.extra = paint(0x5fd8cc)
        case .retro: l.shades = Bool.random(); l.top = paint(c.rug[Int.random(in: 1...5)]); l.legs = paint([0x5d3f74, 0x2468b4, 0xe0405a].randomElement()!); l.hairStyle = Bool.random() ? .curly : l.hairStyle
        case .winter: l.hat = .santa; l.top = paint([0xcf3f33, 0x2f8f5b, 0xf2eada].randomElement()!); l.shorts = false; l.shortSleeves = false; if l.topStyle == .tee { l.topStyle = .sweater }
        case .con:
            switch Int.random(in: 0..<5) { case 0: l = costume(l0, .hero); case 1: l = costume(l0, .manga); case 2: l = costume(l0, .space); case 3: l.hat = .crown; l.cape = true; l.extra = paint(0xcf3f33); default: l = costume(l0, .horror) }
        case .festival: l.top = paint([0xf27d2e, 0xffd84a, 0xe58aa0, 0x2f9c8c].randomElement()!); l.hat = Int.random(in: 0..<4) == 0 ? .crown : nil
        }
        if l.hat != nil, [.cap, .beanie, .bun].contains(l.hairStyle) { l.hairStyle = .short }
        return l
    }
}
