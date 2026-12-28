import SwiftUI

extension Bitmap {
    /// A small picture for every theme: the color of its wall, its flags and one thing to remember it by.
    static func banner(_ s: Style) -> Bitmap {
        var b = Bitmap(34, 32, ax: 0, ay: 0)
        let c = s.colors
        b.fill(0, 0, 34, 32, c.wall)
        for y in 24..<32 { for x in 0..<34 { b.fill(x, y, 1, 1, c.rug[((x / 6) + (y / 4)) % c.rug.count]) } }
        b.fill(0, 23, 34, 1, 0x23385f)
        for k in 0..<5 { let f = c.flags[k % c.flags.count]; for j in 0..<5 { b.fill(1 + k * 7 + j / 2, 1 + j + (k % 2), 5 - (j / 2) * 2, 1, f) } }
        let i: Icon = switch s { case .home: .comic; case .manga: .paw; case .hero: .star; case .horror: .eyes; case .space: .spark; case .retro: .plug; case .winter: .cold; case .con: .figure; case .festival: .song }
        b.fill(6, 7, 22, 16, 0x23385f); b.fill(7, 8, 20, 14, 0xfffdf6)
        for (y, r) in i.rows.enumerated() { for (x, ch) in r.enumerated() { if let q = Icon.ink[ch] { b.fill(8 + x * 2, 8 + y * 2, 2, 2, q) } } }
        return b
    }
    /// A page with a torn edge.
    static func tornPage(_ n: Int) -> Bitmap {
        var b = Bitmap(26, 34, ax: 0, ay: 0)
        for y in 0..<34 { let cut = 22 + [0, 1, 2, 1, 3, 2, 0, 1][(y + n) % 8]; b.fill(1, y, cut, 1, 0x23385f); if y > 0, y < 33 { b.fill(2, y, cut - 2, 1, 0xfff6da) } }
        // three panels with a few shapes, different on every page
        let ink: [UInt32] = [0xcf3f33, 0x2468b4, 0xeab32f, 0x1f9c93, 0x754f91, 0xf07a2a]
        for (k, (x, y, w, h)) in [(4, 3, 16, 9), (4, 14, 7, 9), (13, 14, 7, 9), (4, 25, 16, 5)].enumerated() {
            b.fill(x, y, w, h, 0x23385f); b.fill(x + 1, y + 1, w - 2, h - 2, k % 2 == 0 ? 0xcfe6f2 : 0xffffff)
            b.fill(x + 2 + (n * (k + 2)) % max(1, w - 5), y + 2, 2, h - 3, ink[(n + k) % 6])
            b.fill(x + 2 + (n * (k + 3) + 3) % max(1, w - 5), y + h / 2, 2, h - h / 2 - 1, ink[(n * 2 + k + 1) % 6])
        }
        return b
    }
}

/// A frame for somebody's face.
struct Face: View {
    let key: String, look: () -> Figure?; var size: CGFloat = 2
    var body: some View {
        ZStack { Paint.wood; if let f = look() { PixelImage(key: key, size: size) { .portrait(f) } } }
            .frame(width: 34 * size, height: 34 * size).clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2.5)).accessibilityHidden(true)
    }
}

/// A few words, and one decision.
struct LetterCard: View {
    let game: Game, letter: Letter
    @Environment(\.verticalSizeClass) private var tall
    @State private var here = false
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 13) {
                picture
                VStack(alignment: .leading, spacing: 5) {
                    Text(letter.title).font(.body(21, .heavy))
                    Text(letter.text).font(.body(16, .medium)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if !letter.clues.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(letter.clues, id: \.self) { c in HStack(alignment: .firstTextBaseline, spacing: 7) { Text("•").font(.body(15, .heavy)); Text(c).font(.body(16, c.hasPrefix("Ines") ? .heavy : .medium)).fixedSize(horizontal: false, vertical: true) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(11).background(.white, in: RoundedRectangle(cornerRadius: 8))
            }
            VStack(spacing: 10) {
                ForEach(Array(letter.options.enumerated()), id: \.offset) { i, o in
                    Button(o) { game.choose(i) }.buttonStyle(ChunkyButton(fill: i == 0 ? Paint.gold : Paint.paper, wide: true))
                }
            }
        }
        .foregroundStyle(Paint.navy).padding(17).card(letter.page != nil ? Color(hex: 0xfff6da) : Paint.paper, radius: 12).frame(maxWidth: tall == .compact ? 560 : 400).padding(.horizontal, 18).padding(.vertical, 12)
        .scaleEffect(here ? 1 : 0.86).rotationEffect(.degrees(here ? 0 : -2.5))
        .onAppear { withAnimation(.spring(duration: 0.42, bounce: 0.36)) { here = true } }
    }
    @ViewBuilder private var picture: some View {
        if let x = letter.comic { PixelImage(key: "cover\(x.id)", size: 2.3) { .cover(x) }.accessibilityHidden(true) }
        else if let s = letter.style { PixelImage(key: "banner\(s.rawValue)", size: 2.4) { .banner(s) }.clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2.5)).accessibilityHidden(true) }
        else if let n = letter.page { PixelImage(key: "torn\(n)", size: 2.7) { .tornPage(n) }.accessibilityHidden(true) }
        else { IconView(icon: letter.id == "cat" ? .paw : letter.id == "noise" ? .song : letter.id == "rival" ? .star : .page, size: 4).padding(9).background(Paint.wall, in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2.5)) }
    }
}

/// A comic comes back. The player turns it over, looks inside and decides.
struct ReturnCard: View {
    let game: Game, r: Return
    @Environment(\.verticalSizeClass) private var tall
    @State private var side = Return.Side.front
    var body: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top, spacing: 14) {
                    PixelImage(key: "back\(r.who)-\(side.rawValue)", size: tall == .compact ? 3.4 : 4.6) { .returned(r, side) }
                        .id(side).transition(.asymmetric(insertion: .scale(scale: 0.2, anchor: .center).combined(with: .opacity), removal: .identity))
                        .accessibilityHidden(false).accessibilityLabel("\(side.name) of \(r.comic.title): \(r.side == side ? r.fault?.words ?? "no damage" : "no damage")")
                    VStack(alignment: .leading, spacing: 9) {
                        Text("\u{201C}I don't want it any more. Can I have my $\(r.price) back?\u{201D}").font(.body(18, .heavy)).fixedSize(horizontal: false, vertical: true)
                        Text(game.has(.specs) > 0 ? "The Spy specs: the \(r.clean.name.lowercased()) is fine." : r.sticker ? "Is it as good as new? A price sticker is no damage." : "Is it as good as new? Look at every side.").font(.body(15, .medium)).fixedSize(horizontal: false, vertical: true)
                        let row = tall == .compact ? AnyLayout(HStackLayout(spacing: 7)) : AnyLayout(VStackLayout(spacing: 7))
                        row { ForEach(Return.Side.allCases, id: \.self) { x in
                            Button(x.name) { game.world.sound(.page); withAnimation(.spring(duration: 0.26, bounce: 0.2)) { side = x } }.buttonStyle(ChunkyButton(fill: side == x ? Paint.gold : Paint.paper, wide: true, size: 15)).accessibilityAddTraits(side == x ? .isSelected : [])
                        } }
                    }
                }
                HStack(spacing: 10) {
                    Button("Give $\(r.price) back") { game.decide(refund: true) }.buttonStyle(ChunkyButton(fill: Paint.green, text: .white, wide: true))
                    Button("It is damaged") { game.decide(refund: false) }.buttonStyle(ChunkyButton(fill: Paint.red, text: .white, wide: true))
                }
            }
            .foregroundStyle(Paint.navy).padding(14).card(Paint.wall, radius: 12).frame(maxWidth: 520).padding(.horizontal, 12).padding(.bottom, 10)
        }
    }
}

/// The small goal of the day.
struct AimChip: View {
    let aim: Aim
    var body: some View {
        HStack(spacing: 7) {
            IconView(icon: aim.done ? .ok : aim.big ? .song : .star, size: 1.7)
            VStack(alignment: .leading, spacing: 3) {
                Text(aim.done ? "Goal done!" : aim.text).font(.body(14, .heavy)).lineLimit(1)
                if !aim.done { HStack(spacing: 6) { Meter(value: Double(aim.have) / Double(aim.need), fill: Paint.green, line: 1.5).frame(width: 58, height: 8); Text("$\(aim.prize)").font(.body(13, .heavy)) } }
            }
        }
        .fixedSize().foregroundStyle(Paint.navy).padding(.horizontal, 9).padding(.vertical, 5)
        .background(aim.done ? Color(hex: 0xcfeed2) : Paint.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .ignore).accessibilityLabel(aim.done ? "Goal of the day done" : "Goal of the day: \(aim.text). \(aim.have) of \(aim.need). Prize: \(aim.prize) dollars")
    }
}

/// Everybody slows down but John.
struct SlowButton: View {
    let game: Game
    var body: some View {
        let on = game.slowLeft > 0, wait = game.slowWait > 0
        Button { game.slowDown() } label: { HStack(spacing: 6) { Image(systemName: "tortoise.fill"); if on || wait { Text("\(on ? game.slowLeft : game.slowWait)").monospacedDigit() } else { Text("Slow") } } }
            .buttonStyle(ChunkyButton(fill: on ? Color(hex: 0x7ff0e4) : wait ? Paint.soft : Paint.gold, size: 15)).disabled(on || wait)
            .accessibilityLabel(on ? "Slow for \(game.slowLeft) more seconds" : wait ? "Slow watch, ready in \(game.slowWait) seconds" : "Slow everybody down")
    }
}

struct ChapterCard: View {
    let game: Game, n: Int
    private static let notes = ["", "Summer begins tomorrow. It gets hot.", "And some customers forget their manners.", "And some put a comic in their bag. Look at what they do first.", "Fuses blow, and people clean out their attics. Fakes included.", "Somebody opens a store across the street.", "One of your customers is a critic. Nobody knows which one.", "Not every costume is a costume.", "John has an idea for a story of his own.", "One page is still missing."]
    var body: some View {
        let new = Feature.allCases.filter { Plan.chapter($0.level) == n && n > 1 }.sorted { $0.level < $1.level }, people = Staff.allCases.filter { Plan.chapter($0.level) == n }.sorted { $0.level < $1.level }
        let gear = Gadget.allCases.flatMap { g in g.steps.enumerated().filter { Plan.chapter($0.element.level) == n }.map { (g, $0.offset + 1, $0.element) } }.sorted { $0.2.level < $1.2.level }
        VStack(spacing: 14) {
            Text("Chapter \(n)").font(.body(17, .heavy)).foregroundStyle(Paint.red)
            PixelText(Plan.chapters[n - 1], size: min(2, 284 / CGFloat(11 * Plan.chapters[n - 1].count)), big: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    if !new.isEmpty { VStack(alignment: .leading, spacing: 8) { ForEach(new) { f in VStack(alignment: .leading, spacing: 1) { Text(f.name).font(.body(17, .heavy)); Text(f.text).font(.body(15, .medium)).fixedSize(horizontal: false, vertical: true) } } } }
                    if !people.isEmpty {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("People you can hire").font(.body(15, .heavy)).foregroundStyle(Paint.red)
                            ForEach(people) { w in HStack(spacing: 9) { Face(key: "staff\(w.rawValue)", look: { Figure(look: Cast.look(w), yaw: 0) }, size: 1.15); Text("\(w.name), \(w.job.lowercased())").font(.body(16, .heavy)) } }
                        }
                    }
                    if !gear.isEmpty {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("New gadgets").font(.body(15, .heavy)).foregroundStyle(Paint.red)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 7)], alignment: .leading, spacing: 7) { ForEach(gear, id: \.2.name) { q in GadgetPicture(gadget: q.0, step: q.1, size: 1.4).accessibilityHidden(false).accessibilityLabel(q.2.name) } }
                        }
                    }
                    Text(Self.notes[n - 1]).fixedSize(horizontal: false, vertical: true).font(.body(15, .heavy)).foregroundStyle(Paint.red)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize).frame(maxHeight: 430).fixedSize(horizontal: false, vertical: true)
            Button("Back to work") { game.sheet = nil }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
        }
        .foregroundStyle(Paint.navy).padding(20).card().frame(maxWidth: 360).padding(.horizontal, 24).padding(.vertical, 12)
    }
}
