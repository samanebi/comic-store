import Foundation

enum Icon: String, CaseIterable {
    case wrench, plug, drop, star, cup, cry, page, song, parcel, coin, camera, paw, trash, spark
    case needBox, full, ok, none, no, buy, angry, comic, search, lying, giveBack, ask, happy, soso, dirt, cold, hot, love, rude, sorry, sleep, box, eyes, figure, jam, hush
    var rows: [String] {
        switch self {
        case .wrench: [".ss...ss.", ".ss...ss.", ".sssssss.", "...sss...", "...sss...", "...sss...", "....s...."]
        case .plug: [".....yy..", "....yy...", "...yy....", "..yyyyy..", "....yy...", "...yy....", "..yy....."]
        case .drop: ["....c....", "...ccc...", "...ccc...", "..ccccc..", "..cwccc..", "..cwccc..", "...ccc..."]
        case .star: ["....y....", "...yyy...", "yyyyyyyyy", ".yyyyyyy.", "..yyyyy..", ".yyy.yyy.", ".yy...yy."]
        case .cup: ["...s..s..", "..s..s...", ".kkkkkk..", ".kbbbbkkk", ".kbbbbk.k", ".kbbbbkkk", "..kkkk..."]
        case .cry: [".........", "..k...k..", ".ck...kc.", ".c.....c.", ".c.kkk.c.", "..k...k..", "........."]
        case .page: ["..kkkkk..", "..kwwwkk.", "..kwuwwk.", "..kwuuwk.", "..kwwwwk.", "..k.w.wk.", "...k.k.k."]
        case .song: ["....uuuu.", "....u..u.", "....u..u.", "....u..u.", "..uuu.uu.", ".uuuuuuu.", "..uu..u.."]
        case .parcel: [".........", ".bbbtbbb.", ".bbbtbbb.", ".ttttttt.", ".bbbtbbb.", ".bbbtbbb.", ".bbbtbbb."]
        case .coin: ["...yyy...", "..yyyyy..", ".yywwyyy.", ".yywyyyy.", ".yywyyyy.", "..yyyyy..", "...yyy..."]
        case .camera: [".........", "..kk.....", "kkkkkkk.k", "kkkkkkkkk", "kkkkkkkkk", "kkkkkkk.k", "........."]
        case .paw: ["..b...b..", ".bb.b.bb.", ".b.bbb.b.", "..bbbbb..", ".bbbbbbb.", ".bbbbbbb.", "..bb.bb.."]
        case .trash: ["...kkk...", ".kkkkkkk.", ".........", "..kskks..", "..kskks..", "..kskks..", "..kkkkk.."]
        case .spark: ["....o....", ".o..o..o.", "..o...o..", "oo..y..oo", "..o...o..", ".o..o..o.", "....o...."]
        case .needBox: [".........", ".bbbbbbb.", ".bbtttbb.", ".bbtttbb.", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb."]
        case .box: ["....g....", "...ggg...", "..ggggg..", ".bbbgbbb.", ".bbbgbbb.", ".bbbbbbb.", ".bbbbbbb."]
        case .full: [".bbbbb..r", ".bbtbb.rr", ".bbtbbrr.", ".bbbbrr..", ".bbbrrb..", ".b.rrbb..", "..rr....."]
        case .ok: [".........", ".......gg", "......gg.", "gg...gg..", ".gg.gg...", "..ggg....", "...g....."]
        case .none: ["..kkkkk..", "..k...k..", "......k..", "....kkk..", "....k....", ".........", "....k...."]
        case .ask: ["...uuu...", "..uu.uu..", ".....uu..", "....uu...", "....u....", ".........", "....u...."]
        case .no: [".rr...rr.", "..rr.rr..", "...rrr...", "...rrr...", "..rr.rr..", ".rr...rr.", "........."]
        case .buy: ["..yyyyy..", ".yywwwyy.", ".ywyyyyy.", ".yywwyyy.", ".yyyywyy.", ".ywwwyyy.", "..yyyyy.."]
        case .search: ["..kkk....", ".kccck...", ".kcwck...", ".kccck...", "..kkkk...", ".....kkk.", "......kk."]
        case .lying: [".........", ".rrr.rrr.", "rwwwrwwwr", "rwkwrwkwr", "rwwwrwwwr", "rrrrrrrrr", "........."]
        case .giveBack: ["..g......", ".gggggg..", "..g....g.", ".......g.", ".rrrrr.g.", ".rwkwrgg.", ".rrrrr..."]
        case .angry: [".r.....r.", "..r...r..", ".........", "..r...r..", ".........", "...rrr...", "..r...r.."]
        case .comic: [".kkkkkkk.", ".kyyyyyk.", ".kuuuuuk.", ".kuwwuuk.", ".kuwwwuk.", ".kuuuuuk.", ".kkkkkkk."]
        case .happy: [".........", "..k...k..", "..k...k..", ".........", ".k.....k.", "..kkkkk..", "........."]
        case .soso: [".........", "..k...k..", "..k...k..", ".........", ".........", "..kkkkk..", "........."]
        case .dirt: ["....b....", "..b...b..", ".b..b....", "....b..b.", "..bbbbb..", ".bbtbbtb.", ".bbbbbbb."]
        case .cold: ["....c....", ".c..c..c.", "..c.c.c..", "ccccccccc", "..c.c.c..", ".c..c..c.", "....c...."]
        case .hot: ["....o....", "...oo....", "..ooo.o..", ".ooyooo..", ".oyyyoo..", ".oyyyoo..", "..oooo..."]
        case .love: [".rr...rr.", "rrrr.rrrr", "rrrrrrrrr", ".rrrrrrr.", "..rrrrr..", "...rrr...", "....r...."]
        case .rude: ["r.r...r.r", ".r.....r.", "r.r...r.r", ".........", "..rrrrr..", ".r.r.r.r.", "..rrrrr.."]
        case .sorry: [".........", "..k...k..", "..k...kc.", ".......c.", "..kkkkk..", ".k.....k.", "........."]
        case .eyes: [".........", ".kkk.kkk.", "k..kkk..k", "k.uuk.uuk", "k.uuk.uuk", ".kkk.kkk.", "........."]
        case .figure: ["...ttt...", "r..ttt...", ".r.rrr...", "..rrrrrr.", "...rrr..r", "...u.u...", "..uu.uu.."]
        case .jam: [".........", ".u..r....", "uuu.rr.rr", ".uuurrrrr", "uuu.rr.rr", ".u..r....", "........."]
        case .hush: [".........", ".........", ".........", ".kk.kk.kk", ".kk.kk.kk", ".........", "........."]
        case .sleep: [".uuuuu...", "....u....", "...u.....", ".uuuuu...", "......uuu", ".......u.", "......uuu"]
        }
    }
    static let ink: [Character: UInt32] = ["b": 0xc98f52, "t": 0xf0dcae, "r": 0xcf3f33, "g": 0x2f8f5b, "k": 0x23385f, "y": 0xe8a92a, "w": 0xffffff, "u": 0x2468b4, "c": 0x4fb0e0, "o": 0xf07a2a, "s": 0x7c8a99]
}

/// A small hand-set drawing.
struct Bitmap {
    let w: Int, h: Int
    var ax: Float, ay: Float
    var px: [UInt32]
    init(_ w: Int, _ h: Int, ax: Float, ay: Float) { (self.w, self.h, self.ax, self.ay) = (w, h, ax, ay); px = .init(repeating: 0, count: w * h) }
    mutating func fill(_ x: Int, _ y: Int, _ ww: Int, _ hh: Int, _ hex: UInt32) {
        for b in max(0, y)..<max(0, min(h, y + hh)) { for a in max(0, x)..<max(0, min(w, x + ww)) { px[b * w + a] = Ramp.abgr(hex) } }
    }
    mutating func art(_ rows: [String], _ x: Int, _ y: Int, _ ink: [Character: UInt32]) {
        for (j, r) in rows.enumerated() { for (i, ch) in r.enumerated() { if let c = ink[ch] { fill(x + i, y + j, 1, 1, c) } } }
    }

    static func balloon(_ i: Icon, alert: Bool) -> Bitmap {
        var b = Bitmap(19, 19, ax: 9.5, ay: 18)
        let e: UInt32 = alert ? 0xcf3f33 : 0x23385f, p: UInt32 = 0xfffdf6
        if alert { for (x, y) in [(1, 1), (17, 1), (0, 7), (18, 7), (1, 14), (17, 14)] { b.fill(x, y, 1, 1, e) } }      // spiky is angry
        b.fill(3, 1, 13, 14, e); b.fill(2, 2, 15, 12, e); b.fill(1, 3, 17, 10, e)
        b.fill(8, 15, 3, 1, e); b.fill(9, 16, 1, 1, e)
        b.fill(3, 2, 13, 12, p); b.fill(2, 3, 15, 10, p); b.fill(9, 14, 1, 1, p)
        b.art(i.rows, 5, 4, Icon.ink)
        return b
    }
    static func coin(_ turn: Int, big: Bool) -> Bitmap {
        let rows = [["..kkkkk..", ".kwyyyok.", "kwyyyyyok", "kyyyddyok", "kyydyyyok", "kyyyddyok", "kyyyyydok", ".kyyyook.", "..kkkkk.."],
                    ["...kkk...", "..kwyok..", ".kwyyyok.", ".kyyyyok.", ".kyydyok.", ".kyyyyok.", ".kyyyyok.", "..kyook..", "...kkk..."],
                    ["....k....", "...kwk...", "...kyk...", "...kyk...", "...kyk...", "...kyk...", "...kyk...", "...kok...", "....k...."],
                    ["...kkk...", "..kwyok..", ".kwyyyok.", ".kyyyyok.", ".kydyyok.", ".kyyyyok.", ".kyyyyok.", "..kyook..", "...kkk..."]][turn]
        var b = Bitmap(9, 9, ax: 4.5, ay: 8)
        b.art(rows, 0, 0, big ? ["k": 0x23385f, "w": 0xffffff, "y": 0xe4e9ee, "o": 0xaab4c0, "d": 0x7f8b9a] : ["k": 0x6e4312, "w": 0xfff6c8, "y": 0xffd84a, "o": 0xe39a25, "d": 0xb97818])
        return b
    }
    /// A hand that points up at something.
    static func hand() -> Bitmap {
        var b = Bitmap(15, 17, ax: 5.5, ay: 0)
        b.art(["....kkk........", "...kwwwk.......", "...kwwwk.......", "...kwwwk.......", "...kwwwk.......", "...kwwwkkk.....", "...kwwwkwwkkk..", "...kwwwkwwkwwk.", ".kkkwwwkwwkwwkk", "kwwkwwwwwwwwwkk", "kwwwwwwwwwwwwwk", "kwwwwwwwwwwwwwk", ".kwwwwwwwwwwwsk", ".kswwwwwwwwwwsk", "..kswwwwwwwwsk.", "...krrrrrrrrk..", "...kkkkkkkkkk.."], 0, 0, ["k": 0x23385f, "w": 0xfffdf6, "s": 0xd6cfbf, "r": 0xcf3f33])
        return b
    }
    static func bar(_ n: Int) -> Bitmap {
        var b = Bitmap(23, 5, ax: 11.5, ay: 5)
        b.fill(0, 0, 23, 5, 0x23385f); b.fill(1, 1, 21, 3, 0xfffdf6); b.fill(1, 1, n, 3, 0x2f8f5b)
        return b
    }
    static func patience(_ n: Int) -> Bitmap {
        var b = Bitmap(17, 4, ax: 8.5, ay: 4)
        b.fill(0, 0, 17, 4, 0x23385f); b.fill(1, 1, 15, 2, 0xfffdf6); b.fill(1, 1, n, 2, n < 5 ? 0xcf3f33 : 0xe8a92a)
        return b
    }
    static func dirt(_ k: Int) -> Bitmap {
        var b = Bitmap(22, 12, ax: 11, ay: 6)
        let sets: [[(Int, Int, Int, UInt32)]] = [
            [(4, 3, 3, 0xf2eada), (5, 4, 2, 0xded7c9), (12, 6, 4, 0xfffdf6), (13, 7, 2, 0xc6c3bc), (8, 9, 2, 0xf2eada), (16, 3, 1, 0x9c6b41), (2, 7, 1, 0x9c6b41)],
            [(5, 4, 3, 0x8a5a34), (4, 5, 2, 0x8a5a34), (12, 3, 3, 0x8a5a34), (13, 4, 2, 0x8a5a34), (9, 8, 3, 0x8a5a34), (8, 9, 2, 0x8a5a34), (16, 7, 3, 0x8a5a34), (17, 8, 2, 0x8a5a34)],
            [(6, 5, 4, 0xcf3f33), (7, 6, 3, 0xa8322a), (13, 4, 2, 0xf2eada), (11, 8, 3, 0xe8a92a), (4, 8, 1, 0x9c6b41), (16, 8, 1, 0x9c6b41), (18, 5, 1, 0x9c6b41)],
            [(5, 4, 5, 0xe58aa0), (4, 5, 2, 0xe58aa0), (6, 5, 3, 0xfffdf6), (9, 5, 2, 0xe58aa0), (5, 6, 5, 0xc04d76), (14, 7, 4, 0xffdc62), (13, 8, 3, 0xf2b92c), (16, 3, 1, 0x5fd8cc)],
            [(4, 6, 7, 0x4fb0e0), (4, 7, 7, 0x2468b4), (11, 6, 2, 0xfffdf6), (12, 5, 3, 0xcf3f33), (15, 4, 1, 0xcf3f33), (7, 3, 2, 0xe8a92a)],
            [(6, 4, 4, 0xf2b92c), (5, 5, 6, 0xf2b92c), (6, 6, 4, 0xa56c44), (13, 6, 4, 0x63b553), (12, 7, 3, 0x488f41), (15, 3, 2, 0xfffdf6), (3, 8, 2, 0xcf3f33)],
            [(6, 2, 9, 0x9ccfe8), (4, 3, 14, 0x8cc4e2), (3, 4, 16, 0x8cc4e2), (2, 5, 18, 0x7fb9da), (3, 6, 16, 0x7fb9da), (5, 7, 13, 0x73add0), (8, 8, 8, 0x73add0), (7, 3, 4, 0xe6f6ff), (6, 4, 2, 0xe6f6ff), (13, 6, 2, 0xc4e6f6)]]
        for (x, y, w, c) in sets[k % sets.count] { b.fill(x, y, w, 1, c) }
        return b
    }

    private static let font: [String: [String: [String]]] = {
        let u = Bundle.main.url(forResource: "font", withExtension: "json") ?? URL(fileURLWithPath: "Resources/font.json")
        return (try? JSONDecoder().decode([String: [String: [String]]].self, from: Data(contentsOf: u))) ?? [:]
    }()
    static func glyphs(_ s: String, big: Bool) -> (rows: [[Bool]], w: Int, h: Int) {
        let size = big ? 16 : 9, f = font["\(size)"] ?? [:], gap = big ? 2 : 1, h = f["0"]?.count ?? size
        var out = [[Bool]](repeating: [], count: h)
        for (k, ch) in s.uppercased().enumerated() {
            if k > 0 { for j in 0..<h { out[j] += .init(repeating: false, count: gap) } }
            let g = f[String(ch)], w = g?.first?.count ?? Int(Float(size) * 0.3)
            for j in 0..<h { let r = g.map { j < $0.count ? Array($0[j]) : [] } ?? []; out[j] += (0..<w).map { $0 < r.count && r[$0] == "1" } }
        }
        return (out, out.first?.count ?? 0, h)
    }
    static func words(_ s: String, big: Bool, color: UInt32, edge: UInt32 = 0x23385f) -> Bitmap {
        let g = glyphs(s, big: big)
        var b = Bitmap(g.w + 4, g.h + 4, ax: Float(g.w) / 2 + 2, ay: Float(g.h))
        for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (1, 1), (-1, 1), (0, 2)] { for (j, r) in g.rows.enumerated() { for (i, on) in r.enumerated() where on { b.fill(i + 2 + dx, j + 1 + dy, 1, 1, edge) } } }
        for (j, r) in g.rows.enumerated() { for (i, on) in r.enumerated() where on { b.fill(i + 2, j + 1, 1, 1, color) } }
        return b
    }
}
