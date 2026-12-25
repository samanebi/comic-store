import Foundation

/// The people. The first five match the original sprites.
enum Cast {
    static let light = Ramp(0xf3b88b, 0xdba47c, 0xc39270, 0xa98366, 0x7e5d47), tan = Ramp(0xe5a072, 0xcc8f66, 0xae7e59, 0x986b4e, 0x634739), brown = Ramp(0xa46a42, 0x8a5535, 0x704428, 0x543324, 0x38241d)
    static let john: Look = {
        var l = Look()
        l.strings = true; l.cycle = 36.7
        return l
    }()
    static let student: Look = {
        var l = Look()
        l.top = Ramp(0x25b6a8, 0x229b91, 0x1c8179, 0x166762, 0x135250); l.legs = Ramp(0x383a44, 0x25262e, 0x1b1d25, 0x15161c, 0x101016)
        l.hair = Ramp(0x543324, 0x33221c, 0x2b1e1b, 0x241a1a, 0x1a1414); l.skin = Ramp(0xffcf9c, 0xf3b88b, 0xd5a680, 0xa98366, 0x857054)
        l.hairStyle = .ponytail; l.topStyle = .open; l.backpack = true; l.cycle = 30; l.cover = 0xe8a92a
        return l
    }()
    static let collector: Look = {
        var l = Look()
        l.top = Ramp(0x40639a, 0x355183, 0x283c62, 0x23334e, 0x1c2a45); l.legs = Ramp(0xe3bf86, 0xccac7a, 0xb5996c, 0x9c805d, 0x73614a)
        l.hair = Ramp(0xc6c9cc, 0xadb1b4, 0x9a9da1, 0x86898e, 0x636468); l.shoes = Ramp(0x8a5535, 0x704428, 0x594b3c, 0x472f23, 0x25262e)
        l.hairStyle = .swept; l.topStyle = .open; l.glasses = true; l.moustache = true; l.tie = true; l.cycle = 32; l.speed = 0.92; l.cover = 0xcf3f33
        return l
    }()
    static let skater: Look = {
        var l = Look()
        l.top = Ramp(0x59a863, 0x4c9056, 0x3e7748, 0x305a3b, 0x24442d); l.legs = Ramp(0x9a9da1, 0x87898e, 0x717479, 0x59595e, 0x404147)
        l.hair = Ramp(0x543324, 0x33221c, 0x2b1e1b, 0x241a1a, 0x1a1414); l.skin = tan; l.extra = Ramp(0xf98132, 0xf48433, 0xdd702b, 0xc15e23, 0x85382a)
        l.shoes = Ramp(0x383a44, 0x25262e, 0x1b1d25, 0x151112, 0x101016)
        l.hairStyle = .cap; l.topStyle = .tee; l.shortSleeves = true; l.shorts = true; l.cycle = 30; l.speed = 1.15; l.bounce = 1.35; l.cover = 0x2468b4
        return l
    }()
    static let office: Look = {
        var l = Look()
        l.top = Ramp(0xffbc42, 0xe8a93c, 0xce9735, 0xb7842b, 0x836126); l.legs = Ramp(0x754f91, 0x5d3f74, 0x432e56, 0x36264a, 0x2f213e)
        l.hair = Ramp(0x3a3436, 0x2b2527, 0x1f1b21, 0x181417, 0x101016); l.skin = brown; l.shoes = Ramp(0x8a5535, 0x704428, 0x543324, 0x472f23, 0x38241d)
        l.hairStyle = .swept; l.topStyle = .coat; l.cycle = 32; l.speed = 1.12; l.cover = 0x5d3f74
        return l
    }()

    static let mia: Look = {
        var l = Look()
        l.top = Ramp(0xffd257, 0xeab32f, 0xc99427, 0xa2761f, 0x775616); l.legs = Ramp(0x4b4e55, 0x383a44, 0x25262e, 0x1b1d25, 0x121317); l.hair = Ramp(0xd9703a, 0xb9552a, 0x96421f, 0x743318, 0x522311)
        l.extra = Ramp(0x2bb5ab, 0x1f9c93, 0x197c75, 0x135e59, 0x0d4340); l.hairStyle = .bun; l.topStyle = .sweater; l.apron = true; l.glasses = true
        return l
    }()

    private static let hairs: [Ramp] = [Ramp(0x7a5036, 0x6c452e, 0x543324, 0x472f23, 0x38241d), Ramp(0x3a3436, 0x2b2527, 0x1f1b21, 0x181417, 0x101016), Ramp(0xf0cf7a, 0xdcb458, 0xb98f40, 0x967233, 0x6e5326), Ramp(0xd9703a, 0xb9552a, 0x96421f, 0x743318, 0x522311), Ramp(0xc6c9cc, 0xadb1b4, 0x9a9da1, 0x86898e, 0x636468), Ramp(0x5f86d6, 0x4568b8, 0x34509a, 0x283f7c, 0x1c2d5a)]
    private static let cloth: [UInt32] = [0xcf3f33, 0x2468b4, 0x1f9c93, 0xeab32f, 0x754f91, 0x4c9056, 0xf07a3a, 0xe58aa0, 0x355183, 0xdcd3c2, 0x8f3f4f, 0x5f9fd0]
    private static let trousers: [UInt32] = [0x456697, 0x25262e, 0xccac7a, 0x59595e, 0x5d3f74, 0x3c5a48, 0x8a5535, 0x2f4467]
    private static let covers: [UInt32] = [0xcf3f33, 0x2468b4, 0xe8a92a, 0x1f9c93, 0x754f91]

    /// Nobody looks exactly the same twice.
    static func random(_ base: Look, wild: Bool = true) -> Look {
        var l = base
        guard wild else { return l }
        l.skin = [light, light, tan, brown, Ramp(0xffd8b4, 0xf5c096, 0xd9a47e, 0xb5876a, 0x8a6650)].randomElement()!
        l.hair = hairs.randomElement()!
        let c = cloth.shuffled()
        l.top = .from(c[0]); l.extra = .from(c[1]); l.legs = .from(trousers.randomElement()!); l.cover = covers.randomElement()!
        l.hairStyle = [.short, .ponytail, .bob, .bun, .long, .curly, .cap, .beanie, .swept].randomElement()!
        l.moustache = false; l.tie = false
        l.size = Float.random(in: 0.94...1.03)
        return l
    }
    static func kid() -> Look {
        var l = random(student)
        l.size = 0.66; l.cycle = 34; l.speed = 1.2; l.bounce = 1.6; l.topStyle = [.tee, .hoodie, .sweater].randomElement()!; l.shortSleeves = l.topStyle == .tee; l.shorts = Bool.random(); l.glasses = Bool.random() && Bool.random()
        return l
    }
}
