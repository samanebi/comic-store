import SwiftUI

/// After closing: the day as a comic page, then tomorrow.
struct EveningView: View {
    @Bindable var game: Game
    enum Tab: String, CaseIterable { case page = "Today", order = "Order", build = "Store", team = "Team", events = "Events", john = "Gadgets" }
    private var tabs: [Tab] { Tab.allCases.filter { ($0 != .team || game.level >= 21) && ($0 != .events || game.level >= 12 || game.s.pages > 0) } }
    private func news(_ t: Tab) -> Bool {
        switch t {
        case .john: Gadget.allCases.contains { game.canBuy($0) && game.offered(.gadget($0)) }
        case .team: Staff.allCases.contains { game.canHire($0) && game.offered(.staff($0)) }
        case .build: Feature.allCases.contains { game.stars($0) == 0 && game.level >= $0.level && game.s.cash - game.orderCost >= $0.price && game.locked($0) == nil && game.offered(.feature($0)) }
        case .events: Style.allCases.contains(where: game.canBook)
        default: false
        }
    }
    @Binding var tab: Tab

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Evening of day \(game.s.day)").font(.body(18, .heavy)).foregroundStyle(Paint.navy)
                Spacer()
                PixelText("$\(game.s.cash - game.orderCost)", size: 2).padding(.horizontal, 10).frame(minHeight: 36).card(Paint.wall, drop: 2)
            }
            .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 10)
            ScrollView {
                Group {
                    switch tab {
                    case .page: ComicPage(game: game)
                    case .order: OrderList(game: game)
                    case .build: FeatureList(game: game)
                    case .team: TeamList(game: game)
                    case .events: EventsList(game: game)
                    case .john: GadgetList(game: game)
                    }
                }
                .frame(maxWidth: 560).padding(.horizontal, 16).padding(.vertical, 6).frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 11) {
                let many = tabs.count > 4
                HStack(spacing: many ? 4 : 7) {
                    ForEach(tabs, id: \.self) { t in
                        Button { withAnimation(.spring(duration: 0.3)) { tab = t } } label: {
                            Text(t.rawValue).overlay(alignment: .topTrailing) { if news(t), tab != t { Circle().fill(Paint.red).frame(width: 9, height: 9).offset(x: many ? 6 : 10, y: -7) } }
                        }
                        .buttonStyle(ChunkyButton(fill: tab == t ? Paint.navy : Paint.paper, text: tab == t ? Paint.paper : Paint.navy, wide: !many, size: many ? 14 : 15, inset: many ? 5 : 16))
                        .accessibilityAddTraits(tab == t ? .isSelected : [])
                    }
                }
                Button(game.orderCost > 0 ? "Order for $\(game.orderCost) and sleep" : "Good night") { game.sleep() }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true, size: 19))
            }
            .frame(maxWidth: 560).padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 12)
        }
        .background(Paint.sky.opacity(0.97).ignoresSafeArea())
    }
}

struct ComicPage: View {
    let game: Game
    var body: some View {
        VStack(spacing: 14) {
            let r = game.report
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    PixelText("DAY \(game.s.day)", size: 1.7, big: true)
                    Spacer()
                    Text(title(r)).font(.body(15, .heavy)).foregroundStyle(Paint.navy).multilineTextAlignment(.trailing)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(Array(game.page.enumerated()), id: \.element.id) { i, m in Panel(moment: m, left: i % 2 == 0) }
                }
            }
            .padding(12).background(.white).overlay(Rectangle().strokeBorder(Paint.navy, lineWidth: 2.5))
            VStack(spacing: 7) {
                row("Visitors", "\(r.visitors)"); row("Sales", "$\(r.sales)"); row("Tips and level gifts", "$\(r.tips)"); row("Rent, power and wages", "-$\(Int(r.spent))")
                if r.toys > 0 { row("Action figures sold", "\(r.toys)") }
                if r.stolen > 0 { row("Stolen", "$\(r.stolen) of goods") }
                if r.jams > 0 { row("People got stuck", r.jams == 1 ? "once" : "\(r.jams) times") }
                Rectangle().fill(Paint.navy).frame(height: 2)
                row("Left over", "$\(r.profit)", heavy: true)
                row("Satisfaction", String(format: "%.1f of 10", r.mood)); row("Experience", "+\(r.xp)")
            }
            .padding(14).card(drop: 2.5)
            PickList(game: game)
        }
    }
    private func row(_ a: String, _ b: String, heavy: Bool = false) -> some View {
        HStack { Text(a).font(.body(16, heavy ? .heavy : .medium)); Spacer(); Text(b).font(.body(16, .heavy)).monospacedDigit() }.foregroundStyle(Paint.navy).accessibilityElement(children: .combine)
    }
    private func title(_ r: DayReport) -> String {
        r.levels > 0 ? "A big day" : r.lost > 4 ? "Not enough hands" : r.mood >= 8 ? "Everybody's favorite place" : r.mood < 5 ? "One of those days" : r.sales > 300 ? "The till sings" : "Just a normal day"
    }
    struct Panel: View {
        let moment: Moment, left: Bool
        var body: some View {
            VStack(spacing: 0) {
                Text(moment.caption).font(.body(13, .bold)).foregroundStyle(Paint.navy).lineLimit(3).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .topLeading).padding(6).background(Paint.wall)
                Rectangle().fill(Paint.navy).frame(height: 2)
                GeometryReader { g in
                    PixelImage(key: moment.id.uuidString, size: max(1.05, g.size.width / 132)) { moment.photo }.frame(width: g.size.width, height: g.size.height)
                }
                .aspectRatio(132 / 96, contentMode: .fit).clipped()
                .overlay(alignment: left ? .bottomLeading : .bottomTrailing) {
                    if let s = moment.shout { PixelText(s, size: min(1.25, 22 / CGFloat(s.count)), color: 0xffd84a, edge: 0xa8322a).rotationEffect(.degrees(left ? -5 : 5)).padding(7) }
                }
            }
            .overlay(Rectangle().strokeBorder(Paint.navy, lineWidth: 2.5))
        }
    }
}

/// What the director thinks would help this player most. The other lists show the same things and nothing else.
struct PickList: View {
    let game: Game
    var body: some View {
        if game.choosing { Text("John thinks about tomorrow...").font(.body(15, .medium)).foregroundStyle(Paint.navy).frame(maxWidth: .infinity, alignment: .leading) }
        else if !game.s.picks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("John could use").font(.body(18, .heavy)).foregroundStyle(Paint.navy).accessibilityAddTraits(.isHeader)
                if game.picks.isEmpty { Text("That is all for tonight.").font(.body(15, .medium)).foregroundStyle(Paint.navy) }
                ForEach(game.picks, id: \.key) { o in row(o) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func words(_ o: Game.Offer) -> (String, String) {
        switch o {
        case .gadget(let g): g.next(after: game.has(g)).map { ($0.name, $0.text) } ?? ("", "")
        case .feature(let f): (game.stars(f) > 0 ? "\(f.name), star \(game.stars(f) + 1)" : f.name, f.text)
        case .staff(let w): ("\(w.name), \(w.job.lowercased())", w.text)
        }
    }
    private func buy(_ o: Game.Offer) { switch o { case .gadget(let g): game.buy(g); case .feature(let f): game.buy(f); case .staff(let w): game.hire(w) } }
    private func row(_ o: Game.Offer) -> some View {
        let (name, text) = words(o), price = game.price(o)
        return HStack(spacing: 11) {
            if case .gadget(let g) = o { GadgetPicture(gadget: g, step: game.has(g) + 1) }
            if case .staff(let w) = o { Face(key: "staff\(w.rawValue)", look: { Figure(look: Cast.look(w), yaw: 0) }, size: 1.7) }
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.body(17, .heavy))
                Text(text).font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("$\(price)") { buy(o) }.buttonStyle(ChunkyButton(fill: Paint.gold)).disabled(!game.affordable(o)).accessibilityLabel("Buy \(name) for \(price) dollars")
        }
        .foregroundStyle(Paint.navy).padding(11).card(drop: 2.5)
    }
}

struct OrderList: View {
    let game: Game
    var body: some View {
        VStack(spacing: 10) {
            ForEach(game.openKinds) { k in
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 4).fill(Color(hex: k.color)).frame(width: 16, height: 16).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Paint.navy, lineWidth: 2))
                        Text(k.name).font(.body(18, .heavy))
                        Spacer()
                        Text(hype(k)).font(.body(14, .heavy)).foregroundStyle(game.s.hype[k.rawValue] > 1.3 ? Paint.red : Paint.navy.opacity(0.8))
                    }
                    HStack {
                        Text("On the shelf \(game.onShelf(k)), in the back \(game.s.inventory[k.rawValue])").font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 6)
                        Button { game.changeOrder(k, -4) } label: { Image(systemName: "minus") }.buttonStyle(ChunkyButton()).disabled(game.s.order[k.rawValue] == 0).accessibilityLabel("Fewer \(k.name)")
                        Text("\(game.s.order[k.rawValue])").font(.body(21, .heavy)).monospacedDigit().contentTransition(.numericText()).frame(minWidth: 38)
                        Button { game.changeOrder(k, 4) } label: { Image(systemName: "plus") }.buttonStyle(ChunkyButton(fill: Paint.gold)).accessibilityLabel("More \(k.name)")
                    }
                }
                .foregroundStyle(Paint.navy).padding(13).card(drop: 2.5)
            }
            if game.owns(.figures) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 8) { IconView(icon: .figure, size: 2.2); Text("Action figures").font(.body(18, .heavy)); Spacer(); Text("$\(Plan.figureCost) each").font(.body(14, .heavy)) }
                    HStack {
                        Text("On the shelf \(game.s.shown) of \(game.figureRoom), in the back \(game.s.figures)").font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 6)
                        Button { game.changeFigures(-1) } label: { Image(systemName: "minus") }.buttonStyle(ChunkyButton()).disabled(game.s.figureOrder == 0).accessibilityLabel("Fewer figures")
                        Text("\(game.s.figureOrder)").font(.body(21, .heavy)).monospacedDigit().contentTransition(.numericText()).frame(minWidth: 38)
                        Button { game.changeFigures(1) } label: { Image(systemName: "plus") }.buttonStyle(ChunkyButton(fill: Paint.gold)).accessibilityLabel("More figures")
                    }
                }
                .foregroundStyle(Paint.navy).padding(13).card(drop: 2.5)
            }
            if game.owns(.glass) {
                HStack(spacing: 10) {
                    IconView(icon: .page, size: 2.4)
                    VStack(alignment: .leading, spacing: 2) { Text("First issues").font(.body(18, .heavy)); Text("\(game.s.rare) of \(game.rareRoom) in the glass case. Each brings about $\(game.rarePrice).").font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true) }
                    Spacer(minLength: 6)
                    Button("$\(game.rareCost)") { game.buyRare() }.buttonStyle(ChunkyButton(fill: Paint.gold)).disabled(game.s.rare >= game.rareRoom || game.s.cash - game.orderCost < game.rareCost).accessibilityLabel("Buy a first issue for \(game.rareCost) dollars")
                }
                .foregroundStyle(Paint.navy).padding(13).card(drop: 2.5)
            }
            Text("Each comic costs $3. The truck comes in the morning.").font(.body(15, .medium)).foregroundStyle(Paint.navy).padding(.top, 2).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func hype(_ k: Kind) -> String { let h = game.s.hype[k.rawValue]; return h > 1.5 ? "Everybody wants it" : h > 1.12 ? "Going up" : h < 0.8 ? "Out of fashion" : "Steady" }
}

struct FeatureList: View {
    let game: Game
    /// What can be bought comes first, then what comes next, then what is finished.
    private var order: [Feature] {
        func rank(_ f: Feature) -> (Int, Int) { let n = game.stars(f); return game.level < f.level || game.locked(f) != nil ? (2, f.level) : n >= f.most ? (3, f.level) : (n > 0 ? 1 : 0, f.price(star: n + 1)) }
        let all = Feature.allCases.filter { game.stars($0) > 0 || game.level < $0.level || game.locked($0) != nil || game.offered(.feature($0)) }.sorted { rank($0) < rank($1) }, last = all.filter { game.level < $0.level }.prefix(3).last?.level ?? 0
        return all.filter { $0.level <= max(game.level, last) }
    }
    var body: some View {
        VStack(spacing: 10) {
            if game.level >= Feature.space.level {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) { Text(game.level >= Feature.figureRoom.level ? "Rooms and doors" : "Move things").font(.body(18, .heavy)); Text(game.flow.words).font(.body(14, .medium)).foregroundStyle(game.flow.good ? Paint.navy : Paint.red).fixedSize(horizontal: false, vertical: true) }
                    Spacer(minLength: 6)
                    Button("Floor plan") { game.startPlanning() }.buttonStyle(ChunkyButton(fill: Paint.navy, text: Paint.paper))
                }
                .foregroundStyle(Paint.navy).padding(13).card(Paint.wall, drop: 2.5)
            }
            ForEach(order) { f in
                let n = game.stars(f), top = f.most, open = game.level >= f.level, price = f.price(star: n + 1)
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Text(f.name).font(.body(18, .heavy))
                            if n > 0, top > 1 { HStack(spacing: 1) { ForEach(0..<top, id: \.self) { i in Image(systemName: i < n ? "star.fill" : "star").font(.system(size: 12, weight: .bold)).foregroundStyle(Paint.gold) } }.accessibilityLabel("\(n) of \(top) stars") }
                        }
                        Text(f.text).font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
                        if f == .space { Text(n == 0 ? "$8 a minute for \(Plan.squares[1]) squares" : "$\(Int(Plan.spaceRent[game.s.layout.wall])) a minute for \(game.s.layout.wall) of \(game.wallMost) squares").font(.body(13, .bold)).foregroundStyle(Paint.navy.opacity(0.8)) }
                        else if f == .space2 { Text(n == 0 ? "$2 a minute for every square" : "$\(2 * game.s.layout.back) a minute for \(game.s.layout.back) of \(game.backMost) squares").font(.body(13, .bold)).foregroundStyle(Paint.navy.opacity(0.8)) }
                        else if f.perMinute > 0 { Text("$\(f.cost(stars: max(1, n)), specifier: "%.0f") a minute\(f.hasSwitch ? " while it is on" : "")").font(.body(13, .bold)).foregroundStyle(Paint.navy.opacity(0.8)) }
                    }
                    Spacer(minLength: 6)
                    if !open { Text("Level \(f.level)").font(.body(15, .heavy)) }
                    else if let first = game.locked(f) { Text("First:\n\(first.name)").font(.body(13, .heavy)).multilineTextAlignment(.trailing) }
                    else if n >= top { Text("Done").font(.body(15, .heavy)).foregroundStyle(Paint.green) }
                    else if !game.offered(.feature(f)) { Text("Another\nday").font(.body(13, .heavy)).multilineTextAlignment(.trailing) }
                    else { Button("$\(price)") { game.buy(f) }.buttonStyle(ChunkyButton(fill: Paint.gold)).disabled(game.s.cash - game.orderCost < price).accessibilityLabel("Buy \(f.name) for \(price) dollars") }
                }
                .foregroundStyle(Paint.navy).padding(13).card(open ? Paint.paper : Paint.soft, drop: 2.5).opacity(open ? 1 : 0.75)
            }
        }
    }
}
