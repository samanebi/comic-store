import simd

/// How the store is dressed. Every theme day the player invites leaves its look behind.
enum Style: String, CaseIterable, Codable, Identifiable {
    case home, manga, hero, horror, space, retro, winter, con, festival
    var id: String { rawValue }
    struct Colors { let wall: UInt32, plaster: UInt32, rug: [UInt32], flags: [UInt32], light: V3 }
    var name: String { ["Every day", "Manga day", "Hero day", "Horror night", "Space day", "Arcade day", "Winter market", "Comic con", "Street festival"][Self.allCases.firstIndex(of: self)!] }
    /// The big letters over the back wall.
    var sign: String { ["", "MANGA DAY", "HERO DAY", "BOO!", "SPACE DAY", "INSERT COIN", "HO HO HO", "COMIC CON", "FESTIVAL"][Self.allCases.firstIndex(of: self)!] }
    var colors: Colors {
        switch self {
        case .home: Colors(wall: 0x3a779b, plaster: 0xdad1c0, rug: [0x273e66, 0xf27d2e, 0x209d8f, 0xfdefcf, 0xefb32d, 0x73bad8], flags: [0xcf3f33, 0xeab32f, 0x2468b4], light: V3(1, 1, 1))
        case .manga: Colors(wall: 0xd9788f, plaster: 0xf7dfe0, rug: [0x8f2f52, 0xf2a3b8, 0xfffdf6, 0xfde4e8, 0xe0405a, 0xf7c4d2], flags: [0xe0405a, 0xfffdf6, 0xf2a3b8], light: V3(1.02, 0.98, 0.98))
        case .hero: Colors(wall: 0x2f56b8, plaster: 0xf3e2a6, rug: [0x1f3f9a, 0xcf3f33, 0xffd84a, 0xfffdf6, 0xeab32f, 0x4f86e0], flags: [0xcf3f33, 0xffd84a, 0x2f56b8], light: V3(1, 1, 1))
        case .horror: Colors(wall: 0x4b3a6b, plaster: 0xa79fb4, rug: [0x1f1a2e, 0xf07a2a, 0x57427c, 0xb7a9cc, 0xe8a92a, 0x7a5fa8], flags: [0xf07a2a, 0x2b2440, 0x8a5fc0], light: V3(0.80, 0.74, 0.90))
        case .space: Colors(wall: 0x26305e, plaster: 0xb4bbd6, rug: [0x141b3d, 0x4fb0e0, 0x5d4fb0, 0xdfe6ff, 0x9adcf5, 0x7f8fe0], flags: [0x4fb0e0, 0xdfe6ff, 0x8a5fc0], light: V3(0.88, 0.92, 1.03))
        case .retro: Colors(wall: 0x7a3f8f, plaster: 0xe3cfe8, rug: [0x23262e, 0xff5fa2, 0x2bd4c4, 0xf5e9ff, 0xffe14a, 0x5fd0ff], flags: [0xff5fa2, 0x2bd4c4, 0xffe14a], light: V3(0.98, 0.95, 1.02))
        case .winter: Colors(wall: 0x3c7a66, plaster: 0xeef0ea, rug: [0x24513f, 0xcf3f33, 0x3c8f6e, 0xfffdf6, 0xeab32f, 0xd4e8f0], flags: [0xcf3f33, 0xfffdf6, 0x2f8f5b], light: V3(1.03, 0.98, 0.90))
        case .con: Colors(wall: 0xe0822f, plaster: 0xfdecc0, rug: [0x23385f, 0xcf3f33, 0x2468b4, 0xfffdf6, 0xffd84a, 0x4fb0e0], flags: [0xcf3f33, 0x2468b4, 0xffd84a], light: V3(1.02, 1, 0.98))
        case .festival: Colors(wall: 0x2f9c8c, plaster: 0xf9ecc6, rug: [0x1c5f6a, 0xf27d2e, 0x2f9c8c, 0xfff6da, 0xffd84a, 0xe58aa0], flags: [0xf27d2e, 0xffd84a, 0xe58aa0, 0x2468b4], light: V3(1.03, 1, 0.94))
        }
    }
}
