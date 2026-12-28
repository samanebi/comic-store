import SwiftUI

struct RootView: View {
    @Bindable var game: Game
    @State private var camera = Camera()
    @State private var wide = false
    @State private var tab = EveningView.Tab.page

    var body: some View {
        ZStack {
            Stage(game: game, camera: camera).ignoresSafeArea()
            if game.phase == .title { TitleView(game: game).transition(.opacity) }
            else {
                if game.phase != .night, game.phase != .evening { HUD(game: game, camera: camera, wide: $wide) }
                if game.phase == .evening {
                    if game.planning { PlanView(game: game, camera: camera).transition(.move(edge: .bottom).combined(with: .opacity)) }
                    else { EveningView(game: game, tab: $tab).transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
                overlay
            }
            Curtain(game: game)
            #if DEBUG
            TesterTab(game: game)
            if game.tester { Dim { TesterView(game: game) }.transition(.opacity) }
            #endif
        }
        .animation(.spring(duration: 0.3), value: game.tester)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: game.phase)
        .animation(.spring(duration: 0.34, bounce: 0.22), value: game.sheet)
        .animation(.spring(duration: 0.3), value: game.paused)
        .animation(.spring(duration: 0.42, bounce: 0.12), value: game.planning)
        .onChange(of: game.phase) { tab = .page }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.light)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder private var overlay: some View {
        switch game.sheet {
        case .question(let q)?: QuestionCard(game: game, q: q).transition(.move(edge: .bottom).combined(with: .opacity))
        case .rude(let id)?: RudeCard(game: game, id: id).transition(.move(edge: .bottom).combined(with: .opacity))
        case .check(let r)?: ReturnCard(game: game, r: r).transition(.move(edge: .bottom).combined(with: .opacity))
        case .watch(let id)?: WatchCard(game: game, id: id).transition(.move(edge: .bottom).combined(with: .opacity))
        case .chapter(let n)?: Dim { ChapterCard(game: game, n: n) }.transition(.opacity)
        case .shop?: Dim { ShopCard(game: game) }.transition(.opacity)
        case .gift(let g)?: Dim { GiftCard(game: game, gadget: g) }.transition(.opacity)
        case .card(let l)?: Dim { LetterCard(game: game, letter: l).id(l.id + l.title) }.transition(.opacity)
        case nil: if game.paused { Dim { PauseCard(game: game) }.transition(.opacity) }
        }
    }
}

struct Dim<C: View>: View {
    @ViewBuilder let content: C
    var body: some View { ZStack { Paint.navy.opacity(0.45).ignoresSafeArea(); content }.accessibilityElement(children: .contain).accessibilityAddTraits(.isModal) }
}

/// The lights go out between two days.
struct Curtain: View {
    let game: Game
    var body: some View {
        if game.curtain > 0.002 {
            ZStack {
                Color(hex: 0x141c33).ignoresSafeArea()
                VStack(spacing: 14) {
                    PixelText("DAY \(game.s.day)", size: 4, big: true, color: 0xfffdf6)
                    Text("\(game.season.name), day \(game.s.seasonDay) of 7").font(.body(17)).foregroundStyle(Paint.wall)
                }
                .opacity(game.phase == .night || game.phase == .morning ? Double(min(1, max(0, game.curtain * 3 - 2))) : 0)
            }
            .opacity(Double(game.curtain))
            .allowsHitTesting(false)
        }
    }
}

struct TitleView: View {
    @Bindable var game: Game
    @State private var asking = false
    @State private var played = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                PixelText("JOHN'S", size: 2.6, big: true, color: 0xffd84a, edge: 0x23385f)
                PixelText("COMIC STORE", size: 2.6, big: true, color: 0xfffdf6, edge: 0x23385f)
            }
            .padding(.top, 34)
            Spacer()
            VStack(spacing: 12) {
                Button(played ? "Open the store" : "Start") { game.begin() }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true, size: 20))
                if played { Button("New game") { asking = true }.buttonStyle(ChunkyButton(wide: true)) }
            }
            .frame(maxWidth: 320).padding(.horizontal, 28).padding(.bottom, 26)
        }
        .frame(maxWidth: .infinity)
        .onAppear { played = game.hasSave }
        .confirmationDialog("Start again from day 1?", isPresented: $asking, titleVisibility: .visible) {
            Button("Delete the old store and start again", role: .destructive) { game.startOver(); game.begin() }
            Button("Keep my store", role: .cancel) {}
        }
    }
}

// ---------------------------------------------------------------------- while the store is open
struct HUD: View {
    @Bindable var game: Game
    let camera: Camera
    @Binding var wide: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                level
                Spacer(minLength: 4)
                cash
            }
            if game.s.lesson >= .shop {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) { clock; if game.level >= 11 { thermometer }; if let a = game.s.aim { AimChip(aim: a) }; if game.streak >= 3 { happy }; if game.rush > 0 { rush } }
                    Spacer(minLength: 4)
                    GoalChip(game: game)
                }
            }
            Spacer()
            if let t = game.toast { Text(t).font(.body(16)).foregroundStyle(Paint.paper).multilineTextAlignment(.center).padding(.horizontal, 14).padding(.vertical, 9).background(Paint.navy, in: RoundedRectangle(cornerRadius: 9)).transition(.scale(scale: 0.8).combined(with: .opacity)) }
            else if !game.hint.isEmpty, game.sheet == nil {
                Button { game.followHint() } label: {
                    Text(game.hint).font(.body(16)).foregroundStyle(Paint.navy).multilineTextAlignment(.center).padding(.horizontal, 14).padding(.vertical, 8).background(Paint.paper.opacity(0.94), in: RoundedRectangle(cornerRadius: 9)).contentShape(Rectangle())
                }
                .buttonStyle(.plain).transition(.opacity).accessibilityHint("Sends John there")
            }
            if game.s.lesson < .level, game.sheet == nil { Button("Skip the lesson") { game.skipLesson() }.font(.body(14)).foregroundStyle(Paint.navy).padding(.horizontal, 12).padding(.vertical, 5).background(Paint.paper.opacity(0.7), in: RoundedRectangle(cornerRadius: 7)).frame(minHeight: 44).contentShape(Rectangle()).buttonStyle(.plain) }
            switch game.sheet { case .question?, .rude?, .watch?, .check?, .card?: EmptyView(); default: bottom }
        }
        .padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 8)
        .animation(.spring(duration: 0.3), value: game.hint)
        .animation(.spring(duration: 0.3), value: game.toast)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: game.rush > 0)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: game.streak)
        .animation(.spring(duration: 0.4, bounce: 0.3), value: game.s.lesson)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: game.s.aim)
    }
    /// Happy customers one after the other: from the fifth on everybody leaves more.
    private var happy: some View {
        HStack(spacing: 6) { IconView(icon: .love, size: 1.8); Text("\(game.streak) in a row").font(.body(14, .heavy)).monospacedDigit().contentTransition(.numericText()) }
            .foregroundStyle(Paint.navy).padding(.horizontal, 10).padding(.vertical, 5).background(game.streak >= 5 ? Paint.wall : Paint.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 7))
            .transition(.scale(scale: 0.6, anchor: .leading).combined(with: .opacity)).accessibilityElement(children: .combine)
    }
    private var rush: some View {
        Text("Rush hour \(game.rush)").font(.body(14, .heavy)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 5).background(Paint.red, in: RoundedRectangle(cornerRadius: 7))
            .transition(.scale(scale: 0.6, anchor: .leading).combined(with: .opacity))
    }

    private var level: some View {
        Button { game.openShop() } label: {
            HStack(spacing: 8) {
                PixelText("LV \(game.level)", size: 2)
                Meter(value: Double(game.s.xp) / Double(Plan.need(game.level))).frame(width: 84, height: 13)
            }
            .padding(.horizontal, 11).frame(minHeight: 44).card()
        }
        .buttonStyle(.plain).allowsHitTesting(game.s.lesson >= .shop)
        .accessibilityLabel("Level \(game.level), \(game.s.xp) of \(Plan.need(game.level)) experience")
    }
    private var cash: some View {
        PixelText("$\(game.s.cash)", size: 2).padding(.horizontal, 12).frame(minHeight: 44).card(Paint.wall)
            .phaseAnimator([1, 1.14, 1], trigger: game.report.sales + game.report.tips) { v, k in v.scaleEffect(k, anchor: .trailing) } animation: { _ in .spring(duration: 0.16) }
            .accessibilityLabel("\(game.s.cash) dollars")
    }
    private var clock: some View {
        HStack(spacing: 8) {
            Text("Day \(game.s.day)").font(.body(14, .heavy))
            Text(String(format: "%d:%02d", game.minutes / 60, game.minutes % 60)).font(.body(14, .heavy)).monospacedDigit()
            Meter(value: Double(game.dayPart), fill: Paint.blue, line: 1.5).frame(width: 46, height: 8)
        }
        .lineLimit(1).fixedSize()
        .foregroundStyle(Paint.navy).padding(.horizontal, 10).padding(.vertical, 5)
        .background(Paint.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .combine)
    }
    private var thermometer: some View {
        HStack(spacing: 5) {
            Text("\(game.season.name)").font(.body(14, .heavy))
            Text("\(game.degrees)°").font(.body(14, .heavy)).foregroundStyle(game.degrees > 27 || game.degrees < 16 ? Paint.red : Paint.navy)
            if game.degrees > 27 { IconView(icon: .hot, size: 1.5) } else if game.degrees < 16 { IconView(icon: .cold, size: 1.5) }
        }
        .foregroundStyle(Paint.navy).padding(.horizontal, 10).padding(.vertical, 5)
        .background(Paint.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 7))
    }
    @Environment(\.verticalSizeClass) private var tall
    private var bottom: some View {
        (tall == .compact ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 10)) : AnyLayout(VStackLayout(spacing: 10))) {
            let switches = Feature.allCases.filter { $0.hasSwitch && game.owns($0) && ($0 == .music || !game.owns(.thermo)) }, odd = game.degrees > 27 || game.degrees < 16 ? game.silly : nil
            if !switches.isEmpty {
                HStack(spacing: 8) {
                    ForEach(switches) { f in
                        let on = game.isOn(f)
                        Button { game.toggle(f) } label: { HStack(spacing: 6) { RoundedRectangle(cornerRadius: 3).fill(on ? Paint.gold : Color(hex: 0xb4afa7)).frame(width: 11, height: 11).overlay(RoundedRectangle(cornerRadius: 3).stroke(Paint.navy, lineWidth: 1.5)); Text(f.name) } }
                            .buttonStyle(ChunkyButton(fill: f == odd ? Paint.red : on ? Paint.paper : Paint.soft, text: f == odd ? .white : Paint.navy, size: 14)).accessibilityValue(on ? "on" : "off")
                    }
                }
            }
            HStack(spacing: 10) {
                Button { game.paused = true } label: { Image(systemName: "pause.fill") }.buttonStyle(ChunkyButton()).accessibilityLabel("Pause")
                if game.phase == .morning, game.s.lesson == .shelf { Spacer() } else if game.phase == .morning {
                    Button("Open the store") { game.add(.door) }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true, size: 19))
                } else {
                    Spacer(minLength: 0)
                    if game.has(.watch) > 0, game.phase == .open { SlowButton(game: game); Spacer(minLength: 0) }
                    Button { game.fast.toggle() } label: { Image(systemName: "forward.fill") }.buttonStyle(ChunkyButton(fill: game.fast ? Paint.gold : Paint.paper)).accessibilityLabel("Faster").accessibilityValue(game.fast ? "on" : "off")
                }
                Button { wide = camera.toggleZoom() } label: { Image(systemName: wide ? "plus.magnifyingglass" : "minus.magnifyingglass") }.buttonStyle(ChunkyButton()).accessibilityLabel(wide ? "Closer" : "Whole store")
            }
            .frame(maxWidth: 520)
        }
    }
}

struct Meter: View {
    let value: Double; var fill = Paint.gold, line: CGFloat = 2
    var body: some View {
        GeometryReader { g in
            RoundedRectangle(cornerRadius: 4).fill(Paint.paper)
                .overlay(alignment: .leading) { Rectangle().fill(fill).frame(width: g.size.width * min(1, max(0, value))) }
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Paint.navy, lineWidth: line))
        }
        .animation(.spring(duration: 0.5), value: value)
    }
}

struct PauseCard: View {
    @Bindable var game: Game
    @State private var asking = false
    var body: some View {
        VStack(spacing: 12) {
            PixelText("PAUSED", size: 2.4, big: true)
            Button("Go on") { game.paused = false }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
            Button(game.s.sound ? "Sound is on" : "Sound is off") { game.toggleSound() }.buttonStyle(ChunkyButton(wide: true))
            if game.phase == .open { Button("Close for today") { game.paused = false; game.closeUp() }.buttonStyle(ChunkyButton(wide: true)) }
            Button("Start again from day 1") { asking = true }.buttonStyle(ChunkyButton(text: Paint.red, wide: true))
        }
        .padding(20).card().frame(maxWidth: 330).padding(24)
        .confirmationDialog("Start again from day 1?", isPresented: $asking, titleVisibility: .visible) {
            Button("Delete this store and start again", role: .destructive) { game.startOver(); game.paused = false; game.begin() }
            Button("Keep my store", role: .cancel) {}
        }
    }
}

// ---------------------------------------------------------------------- talking to people
struct QuestionCard: View {
    let game: Game, q: Question
    @Environment(\.verticalSizeClass) private var tall
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    if let c = game.customer(q.who) { PixelImage(key: "face\(c.id)", size: 2) { .portrait(c.fig) }.frame(width: 68, height: 68).background(Paint.wood).clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2.5)) }
                    Text("\u{201C}\(q.text)\u{201D}").font(.body(20, .heavy)).foregroundStyle(Paint.navy).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                let low = tall == .compact, row = low ? AnyLayout(HStackLayout(alignment: .top, spacing: 10)) : AnyLayout(VStackLayout(spacing: 12))
                row { ForEach(q.options) { c in
                    let out = q.hidden.contains(c.id)
                    Button { game.recommend(c) } label: {
                        HStack(spacing: 12) {
                            PixelImage(key: "cover\(c.id)", size: 1.7) { .cover(c) }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(c.title).font(.body(17, .heavy)).foregroundStyle(Paint.navy)
                                Text(out ? "The Spy specs say no." : c.blurb).font(.body(15, .medium)).foregroundStyle(Paint.navy.opacity(0.86)).fixedSize(horizontal: false, vertical: true)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .frame(maxHeight: low ? .infinity : nil, alignment: .top)
                        .padding(9).card(out ? Paint.soft : .white, radius: 8, line: 2, drop: 2.5)
                    }
                    .buttonStyle(.plain).disabled(out).opacity(out ? 0.55 : 1)
                } }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14).card(Paint.wall, radius: 12).frame(maxWidth: tall == .compact ? 760 : 520).padding(.horizontal, 12).padding(.bottom, 10)
        }
    }
}
struct RudeCard: View {
    let game: Game, id: Int
    var body: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if let c = game.customer(id) { PixelImage(key: "face\(c.id)", size: 2) { .portrait(c.fig) }.frame(width: 68, height: 68).background(Paint.wood).clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2.5)) }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("They shout at the others.").font(.body(19, .heavy))
                        Text("Most calm down after a warning. Some don't.").font(.body(15, .medium)).fixedSize(horizontal: false, vertical: true)
                    }.foregroundStyle(Paint.navy)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 10) {
                    Button("Warn them") { game.deal(throwOut: false) }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
                    Button("Show the door") { game.deal(throwOut: true) }.buttonStyle(ChunkyButton(fill: Paint.red, text: .white, wide: true))
                }
            }
            .padding(14).card(Paint.wall, radius: 12).frame(maxWidth: 520).padding(.horizontal, 12).padding(.bottom, 10)
        }
    }
}
/// Somebody looks suspicious. John only knows what he saw.
struct WatchCard: View {
    let game: Game, id: Int
    var body: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    if let c = game.customer(id) {
                        PixelImage(key: "face\(c.id)", size: 2) { .portrait(c.fig) }.frame(width: 68, height: 68).background(Paint.wood).clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2.5))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("What did John see?").font(.body(19, .heavy))
                            if game.has(.specs) > 1 { Text(c.lootWorth > 0 ? "X-ray: things for $\(c.lootWorth) in the bag." : "X-ray: the bag is empty.").font(.body(15, .heavy)).foregroundStyle(c.lootWorth > 0 ? Paint.red : Paint.green) }
                            ForEach(c.signs.suffix(3), id: \.self) { s in
                                HStack(alignment: .firstTextBaseline, spacing: 6) { Text("•").font(.body(15, .heavy)); Text(s.words).font(.body(15, .medium)).fixedSize(horizontal: false, vertical: true) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Paint.navy)
                Button("Let them be") { game.judge(.letBe) }.buttonStyle(ChunkyButton(wide: true))
                HStack(spacing: 10) {
                    Button("Ask nicely") { game.judge(.ask) }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
                    Button("Show the door") { game.judge(.out) }.buttonStyle(ChunkyButton(fill: Paint.red, text: .white, wide: true))
                }
            }
            .padding(14).card(Paint.wall, radius: 12).frame(maxWidth: 520).padding(.horizontal, 12).padding(.bottom, 10)
        }
    }
}
