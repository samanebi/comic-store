import SwiftUI

/// The people who work here, and the ones who would like to.
struct TeamList: View {
    let game: Game
    var body: some View {
        let next = Staff.allCases.filter { !game.hired($0) && $0.level > game.level }.map(\.level).sorted().prefix(2).last ?? 0
        VStack(spacing: 10) {
            HStack { Text("Wages").font(.body(16, .medium)); Spacer(); Text("$\(Int(game.wages.rounded())) a minute").font(.body(16, .heavy)).monospacedDigit() }.foregroundStyle(Paint.navy).padding(.horizontal, 4)
            ForEach(Staff.allCases.filter { game.hired($0) || ($0.level <= max(game.level, next) && ($0.level > game.level || game.offered(.staff($0)))) }.sorted { (game.hired($0) ? 1 : 0, $0.level) < (game.hired($1) ? 1 : 0, $1.level) }) { w in row(w) }
        }
    }
    @ViewBuilder private func row(_ w: Staff) -> some View {
        let here = game.hired(w), open = game.level >= w.level, off = game.s.resting.contains(w.rawValue)
        HStack(alignment: .top, spacing: 11) {
            Face(key: "staff\(w.rawValue)", look: { Figure(look: Cast.look(w), yaw: 0) }, size: 1.7).opacity(off || !open ? 0.55 : 1)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { Text(w.name).font(.body(18, .heavy)); Text(w.job).font(.body(14, .bold)).foregroundStyle(Paint.navy.opacity(0.8)) }
                Text(w.text).font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
                Text(w.odd).font(.body(14, .medium)).italic().fixedSize(horizontal: false, vertical: true)
                Text(off ? "Has the day off tomorrow" : "$\(Int(w.wage)) a minute").font(.body(13, .bold)).foregroundStyle(off ? Paint.red : Paint.navy.opacity(0.8))
                if here, let n = game.s.team[w.rawValue], n > 0 { Text(n == 1 ? "Here for one day" : "Here for \(n) days").font(.body(13, .bold)).foregroundStyle(Paint.green) }
            }
            Spacer(minLength: 4)
            if here { Button(off ? "Back" : "Day off") { game.dayOff(w) }.buttonStyle(ChunkyButton(fill: off ? Paint.gold : Paint.paper, size: 14, inset: 9)).accessibilityLabel(off ? "\(w.name) works tomorrow" : "Day off for \(w.name)") }
            else if !open { Text("Level \(w.level)").font(.body(15, .heavy)) }
            else if w == .theo, !game.owns(.till2) { Text("Needs the\nsecond checkout").font(.body(13, .bold)).multilineTextAlignment(.trailing) }
            else { Button("$\(w.fee)") { game.hire(w) }.buttonStyle(ChunkyButton(fill: Paint.gold)).disabled(!game.canHire(w)).accessibilityLabel("Hire \(w.name) for \(w.fee) dollars") }
        }
        .foregroundStyle(Paint.navy).padding(11).card(open || here ? Paint.paper : Paint.soft, drop: 2.5).opacity(open || here ? 1 : 0.8)
    }
}

/// Theme days, the clothes of the store, and the torn comic.
struct EventsList: View {
    let game: Game
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if game.s.buzz > 0.04 { Text(game.s.buzz > 0.2 ? "Everybody talks about your store. More people come." : "People talk about your store.").font(.body(15, .heavy)).foregroundStyle(Paint.green).padding(.horizontal, 4) }
            let all = Style.allCases.filter { $0 != .home }.sorted { ($0.offer?.level ?? 0) < ($1.offer?.level ?? 0) }, locked = all.filter { ($0.offer?.level ?? 0) > game.level }.prefix(2)
            ForEach(all.filter { ($0.offer?.level ?? 0) <= game.level } + locked) { x in row(x) }
            Text("You never have to. A normal day is a good day too.").font(.body(14, .medium)).padding(.horizontal, 4)
            if !game.s.looks.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    Text("What the store wears every day").font(.body(17, .heavy))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 66), spacing: 8)], spacing: 8) {
                        ForEach([Style.home] + game.s.looks.compactMap(Style.init)) { x in
                            let on = game.s.look == x.rawValue
                            Button { game.wearLook(x) } label: { PixelImage(key: "banner\(x.rawValue)", size: 1.8) { .banner(x) }.clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Paint.gold : Paint.navy, lineWidth: on ? 5 : 2)) }
                                .buttonStyle(.plain).accessibilityLabel(x.name).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                .padding(13).frame(maxWidth: .infinity, alignment: .leading).card(Paint.wall, drop: 2.5)
            }
            if game.s.pages > 0 {
                VStack(alignment: .leading, spacing: 9) {
                    HStack { Text("The torn comic").font(.body(17, .heavy)); Spacer(); Text("\(game.s.pages) of \(Game.story.count)").font(.body(15, .heavy)).monospacedDigit() }
                    ForEach(0..<min(game.s.pages, Game.story.count), id: \.self) { k in
                        HStack(alignment: .top, spacing: 10) { PixelImage(key: "torn\(k + 1)", size: 1.3) { .tornPage(k + 1) }.accessibilityHidden(true); Text(Game.story[k]).font(.body(15, .medium)).fixedSize(horizontal: false, vertical: true) }
                    }
                }
                .padding(13).frame(maxWidth: .infinity, alignment: .leading).card(Color(hex: 0xfff6da), drop: 2.5)
            }
        }
        .foregroundStyle(Paint.navy)
    }
    @ViewBuilder private func row(_ x: Style) -> some View {
        let q = game.state(of: x), fee = x.offer?.fee ?? 0, open = { if case .level = q { return false }; return true }()
        HStack(spacing: 11) {
            PixelImage(key: "banner\(x.rawValue)", size: 1.7) { .banner(x) }.clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(x.name).font(.body(18, .heavy))
                Text(x.offer?.text ?? "").font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            switch q {
            case .level(let l): Text("Level \(l)").font(.body(15, .heavy))
            case .winter: Text("In winter").font(.body(15, .heavy))
            case .wait(let n): Text(n == 1 ? "In a day" : "In \(n) days").font(.body(15, .heavy))
            case .booked: VStack(spacing: 5) { Text("Tomorrow!").font(.body(15, .heavy)).foregroundStyle(Paint.green); Button("Cancel") { game.unbook() }.buttonStyle(ChunkyButton(size: 13, inset: 8)).accessibilityHint("The money comes back") }
            case .ready: Button("$\(fee)") { game.book(x) }.buttonStyle(ChunkyButton(fill: Paint.gold)).disabled(!game.canBook(x)).accessibilityLabel("Book \(x.name) for \(fee) dollars")
            }
        }
        .foregroundStyle(Paint.navy).padding(11).card(open ? Paint.paper : Paint.soft, drop: 2.5).opacity(open ? 1 : 0.8)
    }
}
