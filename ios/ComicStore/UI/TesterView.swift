#if DEBUG
import SwiftUI

/// A small tab at the edge of the screen. It is only there in test builds.
struct TesterTab: View {
    let game: Game
    @Environment(\.verticalSizeClass) private var tall
    var body: some View {
        HStack {
            Button { game.tester = true } label: {
                Text("TEST").font(.body(11, .black)).foregroundStyle(.white).fixedSize().rotationEffect(.degrees(-90)).frame(width: 20, height: 52)
                    .background(game.s.testing ? Paint.red : Paint.navy.opacity(0.75), in: UnevenRoundedRectangle(bottomTrailingRadius: 7, topTrailingRadius: 7))
                    .padding(.vertical, 6).padding(.trailing, 6).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Tester menu")
            Spacer()
        }
        .frame(maxHeight: .infinity, alignment: tall == .compact ? .bottom : .center).padding(.bottom, tall == .compact ? 8 : 0)          // beside the camera, not under it
        .ignoresSafeArea(edges: .leading)
    }
}

/// Jump to any level or day, and get everything at once.
struct TesterView: View {
    @Bindable var game: Game
    @State private var level = 1
    @State private var day = 1
    @State private var shopping = Game.Shopping.all

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                PixelText("TESTER", size: 2, big: true)
                Spacer()
                Button { game.tester = false } label: { Image(systemName: "xmark") }.buttonStyle(ChunkyButton()).accessibilityLabel("Close")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if game.s.testing || game.parked {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("This is a test game. Your own game is kept.").font(.body(15, .medium)).fixedSize(horizontal: false, vertical: true)
                            Button("Back to my own game") { game.backToOwnGame() }.buttonStyle(ChunkyButton(wide: true))
                        }
                    }
                    group("Jump") {
                        number("Level", $level, 1...100, 10)
                        ForEach([[1, 11, 21, 31, 41], [51, 61, 71, 81, 100]], id: \.self) { r in HStack(spacing: 6) { ForEach(r, id: \.self) { n in small("\(n)", on: level == n) { level = n } } } }
                        number("Day", $day, 1...400, 7)
                        let q = Game.season(level: level, day: day)
                        Text("This will be \((Season(rawValue: q.index % 4) ?? .spring).name.lowercased()), day \(q.day) of 7").font(.body(14, .medium))
                        HStack(spacing: 6) { ForEach(Game.Shopping.allCases, id: \.self) { k in small(k.rawValue, on: shopping == k) { shopping = k } } }
                        Button("Go to level \(level), day \(day)") { game.jump(level: level, day: day, shopping: shopping) }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
                    }
                    if game.phase != .title {
                        group("Money and goods") {
                            HStack(spacing: 6) { ForEach([100, 1000, 10000], id: \.self) { n in small("+$\(n)") { game.money(n) } } }
                            small("Fill all shelves and the back room") { game.fillEverything() }
                        }
                        group("Right now") {
                            HStack(spacing: 6) { small("Level up") { game.nextLevel(); game.tester = false }; small("Rush hour") { game.rushNow(); game.tester = false }.disabled(game.phase != .open && game.phase != .morning) }
                            HStack(spacing: 6) { small("Evening") { game.eveningNow(); game.tester = false }.disabled(game.phase == .evening || game.phase == .night); small("Next day") { game.jump(level: game.level, day: game.s.day + 1, shopping: .keep) } }
                            Text("Somebody comes in").font(.body(14, .medium)).padding(.top, 2)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6)], spacing: 6) { ForEach(Game.Role.allCases, id: \.self) { r in small(r.rawValue) { game.invite(r); game.tester = false } } }.disabled(game.phase != .open && game.phase != .morning)
                        }
                        group("The director says") { Text(!Brain.shared.ready ? "No model. The game runs with its old rules." : game.directorSays.isEmpty ? "Nothing yet. It speaks every five seconds while the store is open, from level 2." : game.directorSays).font(.body(13, .medium)).fixedSize(horizontal: false, vertical: true) }
                        group("Something happens") {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) { ForEach(Special.allCases, id: \.self) { x in small(x.name) { game.tester = false; game.happenNow(x) } } }.disabled(game.phase != .open && game.phase != .morning)
                            let robots = Gadget.allCases.filter { $0.isRobot && game.has($0) > 0 }
                            if !robots.isEmpty {
                                Text("A robot goes crazy").font(.body(14, .medium)).padding(.top, 2)
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) { ForEach(robots) { g in small(g.steps[0].name) { game.tester = false; game.breakNow(g) } } }.disabled(game.phase != .open && game.phase != .morning)
                            }
                            Text("Small jobs").font(.body(14, .medium)).padding(.top, 2)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) { ForEach(Chore.allCases, id: \.self) { c in small(c.name) { game.tester = false; game.choreNow(c) } } }.disabled(game.phase != .open && game.phase != .morning)
                            small("A torn page on the floor") { game.pageNow(); game.tester = false }.disabled(game.phase == .evening || game.phase == .night)
                        }
                        group("Theme of today") { LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) { ForEach(Style.allCases) { x in small(x.name, on: (game.showToday ?? .home) == x) { game.dress(x) } } } }
                        group("People who work here, for free") { ForEach(Staff.allCases) { w in steps("\(w.name), \(w.job.lowercased())", game.hired(w) ? 1 : 0, 1) { game.have(w, $0 > 0) } } }
                        group("Store, for free") { ForEach(Feature.allCases) { f in steps(f.name, game.stars(f), f.most) { game.have(f, $0) } } }
                        group("Gadgets, for free") { ForEach(Gadget.allCases) { g in steps(g.steps[max(0, game.has(g) - 1)].name, game.has(g), g.steps.count) { game.have(g, $0) } } }
                    }
                }
                .padding(.bottom, 8).padding(.horizontal, 2)
            }
        }
        .foregroundStyle(Paint.navy).padding(16).card().frame(maxWidth: 440).padding(.horizontal, 16).padding(.vertical, 10)
        .onAppear { if game.phase == .title { level = 31; day = 90 } else { level = game.level; day = game.s.day } }
    }

    private func group<C: View>(_ name: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(name).font(.body(17, .heavy)); c() }
    }
    private func small(_ t: String, on: Bool = false, _ act: @escaping () -> Void) -> some View {
        Button(t, action: act).buttonStyle(ChunkyButton(fill: on ? Paint.navy : Paint.paper, text: on ? Paint.paper : Paint.navy, wide: true, size: 14, inset: 6)).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func number(_ name: String, _ v: Binding<Int>, _ range: ClosedRange<Int>, _ big: Int) -> some View {
        func move(_ by: Int) { v.wrappedValue = min(range.upperBound, max(range.lowerBound, v.wrappedValue + by)) }
        return HStack(spacing: 5) {
            Text(name).font(.body(15)).frame(width: 46, alignment: .leading)
            ForEach([-big, -1], id: \.self) { n in small("\(n)") { move(n) }.accessibilityLabel("\(name) \(n)") }
            Text("\(v.wrappedValue)").font(.body(20, .heavy)).monospacedDigit().frame(minWidth: 40)
            ForEach([1, big], id: \.self) { n in small("+\(n)") { move(n) }.accessibilityLabel("\(name) +\(n)") }
        }
    }
    /// 0 means John does not have it.
    private func steps(_ name: String, _ now: Int, _ most: Int, _ set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 4) {
            Text(name).font(.body(15)).lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
            ForEach(0...most, id: \.self) { n in
                Button { set(n) } label: { Text("\(n)").font(.body(15, .heavy)).frame(width: 34, height: 40).foregroundStyle(now == n ? Paint.paper : Paint.navy).background(now == n ? Paint.navy : Paint.soft, in: RoundedRectangle(cornerRadius: 7)).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("\(name) \(n)").accessibilityAddTraits(now == n ? .isSelected : [])
            }
        }
    }
}
#endif
