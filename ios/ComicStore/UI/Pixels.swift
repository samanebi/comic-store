import SwiftUI

enum Paint {
    static let navy = Color(hex: 0x23385f), paper = Color(hex: 0xfffdf6), wall = Color(hex: 0xf6e4a4), blue = Color(hex: 0x1f5fae), gold = Color(hex: 0xeab32f), red = Color(hex: 0xc43f33), green = Color(hex: 0x2f8f5b), wood = Color(hex: 0xdab48d), sky = Color(hex: 0xb7c9d3), soft = Color(hex: 0xefe8d6)
}
extension Color { init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) } }
extension Font {
    static func body(_ s: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size: s, weight: w, design: .rounded) }
}

extension Bitmap {
    /// Enlarges the drawing the same way the store is drawn: tiles with slightly round corners.
    func image(_ k: Int, radius: Float = 0.36, seam: Float = 0.10) -> CGImage? {
        var out = [UInt32](repeating: 0, count: w * k * h * k)
        let kk = Float(k)
        func at(_ x: Int, _ y: Int) -> UInt32 { x < 0 || y < 0 || x >= w || y >= h ? 0 : px[y * w + x] }
        // how much of each sub pixel lies outside the round corner
        let cut: [Float] = (0..<k * k).map { i in
            let fx = (Float(i % k) + 0.5) / kk - 0.5, fy = (Float(i / k) + 0.5) / kk - 0.5, qx = abs(fx) - (0.5 - radius), qy = abs(fy) - (0.5 - radius)
            return qx > 0 && qy > 0 ? min(1, max(0, 0.5 + ((qx * qx + qy * qy).squareRoot() - radius) * kk)) : 0
        }
        func blend(_ a: UInt32, _ b: UInt32, _ t: Float) -> UInt32 {
            var r: UInt32 = 0
            for s in stride(from: UInt32(0), to: 32, by: 8) { r |= UInt32(Float(a >> s & 255) + (Float(b >> s & 255) - Float(a >> s & 255)) * t) << s }
            return r
        }
        out.withUnsafeMutableBufferPointer { o in
            for y in 0..<h { for x in 0..<w {
                let c = at(x, y)
                for j in 0..<k { for i in 0..<k {
                    let q = cut[j * k + i]
                    var v = c
                    if q > 0 {
                        let a = at(x + (i * 2 < k ? -1 : 1), y), b = at(x, y + (j * 2 < k ? -1 : 1))
                        if a != c, b != c { v = blend(c, a == b ? a : blend(a, b, 0.5), q) } else if c >> 24 == 255 { v = blend(c, 0xff000000, seam * q) }
                    }
                    o[(y * k + j) * w * k + x * k + i] = v
                } }
            } }
        }
        return out.withUnsafeMutableBytes { p in
            CGContext(data: p.baseAddress, width: w * k, height: h * k, bitsPerComponent: 8, bytesPerRow: w * k * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
    }

    static func cover(_ c: Comic) -> Bitmap {
        var b = Bitmap(30, 42, ax: 0, ay: 0)
        let paper: [Mood: UInt32] = [.sad: 0x5f86b8, .funny: 0xffd257, .scary: 0x2b2440, .exciting: 0xf07a3a, .cozy: 0xe9b98c, .strange: 0x2bb5ab], mark: [Mood: UInt32] = [.sad: 0x7fa3cf, .funny: 0xf7b62c, .scary: 0x43365f, .exciting: 0xffa04a, .cozy: 0xdca074, .strange: 0x1c8f88]
        let p = paper[c.mood]!, m = mark[c.mood]!
        b.fill(0, 0, 30, 42, 0x23262e); b.fill(1, 1, 28, 40, p)
        for y in 1..<41 { for x in 1..<29 {
            let on: Bool
            switch c.mood {
            case .sad: on = (x * 3 + y) % 11 < 3 && x % 3 == 0                      // rain
            case .funny: on = x % 5 < 2 && y % 5 < 2                                // dots
            case .scary: on = (x - 21) * (x - 21) + (y - 14) * (y - 14) < 36        // a moon
            case .exciting: on = Int((atan2(Double(y - 24), Double(x - 15)) + .pi) * 2.6) % 2 == 0    // rays
            case .cozy: on = y % 6 < 2                                              // a knitted pattern
            case .strange: on = Int((Double((x - 15) * (x - 15) + (y - 24) * (y - 24))).squareRoot()) % 6 < 3      // rings
            }
            if on { b.fill(x, y, 1, 1, m) }
        } }
        b.fill(1, 1, 28, 8, c.kind.color)
        var x = 3
        for w in c.title.split(separator: " ").prefix(4) { let n = min(w.count, 7); if x + n > 26 { break }; b.fill(x, 3, n, 2, 0xfffdf6); x += n + 2 }
        b.fill(3, 6, 14, 1, 0xf2eada)
        let ink: [Character: UInt32] = [.robots: ["a": 0xcf3f33, "b": 0x9aa3b2, "w": 0xfffdf6], .ghosts: ["w": 0xfffdf6, "d": 0x23385f], .cats: ["b": 0xf08a3a, "w": 0xfffdf6, "a": 0x23262e], .space: ["w": 0xfffdf6, "b": 0x4fb0e0, "a": 0xcf3f33, "y": 0xffd257],
                                        .pirates: ["w": 0xfffdf6, "d": 0x23262e], .detectives: ["b": 0x714a22, "w": 0xcfe6f2, "a": 0xfffdf6], .dragons: ["b": 0x4c9056, "w": 0xfffdf6, "a": 0xcf3f33, "y": 0xffd257], .love: ["a": 0xe0405a, "w": 0xfffdf6],
                                        .monsters: ["b": 0x8a5fc0, "w": 0xfffdf6, "d": 0x23262e], .sports: ["a": 0xe07a2a, "w": 0xfffdf6]][c.theme]!
        for (j, r) in c.theme.art.enumerated() { for (i, ch) in r.enumerated() { if let q = ink[ch] { b.fill(4 + i * 2 - 1, 14 + j * 2 - 1, 4, 4, 0x23262e) ; _ = q } } }
        for (j, r) in c.theme.art.enumerated() { for (i, ch) in r.enumerated() { if let q = ink[ch] { b.fill(4 + i * 2, 14 + j * 2, 2, 2, q) } } }
        return b
    }
    static func portrait(_ f: Figure, w: Int = 34, h: Int = 34) -> Bitmap {
        let g = Figure(look: f.look, yaw: rad(45)), cv = PixelCanvas(w: 100, h: 112, ax: 50, ay: 88)
        g.update(Actions.rest, dt: 0, velocity: .zero, turnRate: 0)
        g.draw(into: cv)
        var b = Bitmap(w, h, ax: 0, ay: 0)
        let top = ((0..<11200).first(where: { cv.color[$0] != 0 }) ?? 0) / 100
        for y in 0..<h { for x in 0..<w { let sx = 50 - w / 2 + x, sy = top - 3 + y; if sy >= 0, sy < 112 { b.px[y * w + x] = cv.color[sy * 100 + sx] } } }
        return b
    }
    static func icon(_ i: Icon) -> Bitmap { var b = Bitmap(9, 7, ax: 0, ay: 0); b.art(i.rows, 0, 0, Icon.ink); return b }
    static func plain(_ s: String, big: Bool, color: UInt32) -> Bitmap {
        let g = glyphs(s, big: big)
        var b = Bitmap(max(1, g.w), g.h, ax: 0, ay: 0)
        for (j, r) in g.rows.enumerated() { for (i, on) in r.enumerated() where on { b.fill(i, j, 1, 1, color) } }
        return b
    }
}

/// Keeps finished pictures, so nothing is enlarged twice.
@MainActor enum Pictures {
    private static var store: [String: CGImage] = [:]
    static func get(_ key: String, _ k: Int, _ make: () -> Bitmap) -> CGImage? {
        if let i = store["\(key)@\(k)"] { return i }
        if store.count > 400 { store.removeAll() }
        let i = make().image(k)
        store["\(key)@\(k)"] = i
        return i
    }
}

struct PixelImage: View {
    let key: String, size: CGFloat        // points per store pixel
    let make: () -> Bitmap
    @Environment(\.displayScale) private var scale
    var body: some View {
        let k = max(2, Int((size * scale).rounded()))
        if let i = Pictures.get(key, k, make) { Image(decorative: i, scale: CGFloat(k) / size) }
    }
}
/// Words in the pixel letters of the store.
struct PixelText: View {
    let text: String; var size: CGFloat = 2; var big = false; var color: UInt32 = 0x23385f; var edge: UInt32?
    init(_ t: String, size: CGFloat = 2, big: Bool = false, color: UInt32 = 0x23385f, edge: UInt32? = nil) { text = t; self.size = size; self.big = big; self.color = color; self.edge = edge }
    var body: some View {
        PixelImage(key: "t\(text)|\(big)|\(color)|\(edge ?? 0)", size: size) { edge.map { Bitmap.words(text, big: big, color: color, edge: $0) } ?? Bitmap.plain(text, big: big, color: color) }
            .accessibilityElement().accessibilityLabel(text)
    }
}
struct IconView: View { let icon: Icon; var size: CGFloat = 2; var body: some View { PixelImage(key: "i\(icon.rawValue)", size: size) { .icon(icon) }.accessibilityHidden(true) } }

/// A paper card with a dark line and slightly round corners, like one big pixel.
struct Card: ViewModifier {
    var fill = Paint.paper, radius: CGFloat = 9, line: CGFloat = 2.5, drop: CGFloat = 3
    func body(content: Content) -> some View {
        content.background {
            ZStack {
                RoundedRectangle(cornerRadius: radius, style: .circular).fill(Paint.navy).offset(y: drop)
                RoundedRectangle(cornerRadius: radius, style: .circular).fill(fill)
                RoundedRectangle(cornerRadius: radius, style: .circular).strokeBorder(Paint.navy, lineWidth: line)
            }
        }
    }
}
extension View { func card(_ fill: Color = Paint.paper, radius: CGFloat = 9, line: CGFloat = 2.5, drop: CGFloat = 3) -> some View { modifier(Card(fill: fill, radius: radius, line: line, drop: drop)) } }

struct ChunkyButton: ButtonStyle {
    var fill = Paint.paper, text = Paint.navy, wide = false, size: CGFloat = 17, inset: CGFloat = 16
    @Environment(\.isEnabled) private var on
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.body(size, .heavy)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, inset).frame(minHeight: 46).frame(maxWidth: wide ? .infinity : nil)
            .card(fill, drop: c.isPressed ? 0 : 3.5)
            .offset(y: c.isPressed ? 3 : 0)
            .opacity(on ? 1 : 0.45)
            .animation(.spring(duration: 0.18), value: c.isPressed)
    }
}
