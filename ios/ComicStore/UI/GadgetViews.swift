import SwiftUI

/// A gadget on a small tile.
struct GadgetPicture: View {
    let gadget: Gadget, step: Int; var size: CGFloat = 1.5, dim = false
    var body: some View {
        PixelImage(key: "gadget\(gadget.rawValue)\(step)", size: size) { .gadget(gadget, step: step) }
            .frame(width: 34 * size + 6, height: 32 * size + 6)
            .background(dim ? Paint.soft : Paint.sky.opacity(0.55)).clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paint.navy, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// What John is saving for. Always in sight, one tap from the shop.
struct GoalChip: View {
    let game: Game
    var body: some View {
        if let q = game.goal {
            let locked = q.step.level > game.level, ready = game.canBuy(q.gadget)
            Button { game.openShop() } label: {
                HStack(spacing: 8) {
                    GadgetPicture(gadget: q.gadget, step: game.has(q.gadget) + 1, size: 1.05, dim: locked)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ready ? "Buy \(q.step.name)" : q.step.name).font(.body(14, .heavy)).foregroundStyle(Paint.navy).lineLimit(1).minimumScaleFactor(0.75)
                        if locked { Text("Level \(q.step.level)").font(.body(13, .bold)).foregroundStyle(Paint.navy.opacity(0.8)) }
                        else { HStack(spacing: 6) { Meter(value: Double(game.s.cash) / Double(q.step.price), fill: ready ? Paint.green : Paint.gold, line: 1.5).frame(width: 56, height: 9); Text("$\(q.step.price)").font(.body(13, .heavy)).foregroundStyle(Paint.navy) } }
                    }
                }
                .padding(.leading, 5).padding(.trailing, 11).padding(.vertical, 5).card(ready ? Paint.gold : Paint.paper)
            }
            .buttonStyle(.plain)
            .phaseAnimator(ready ? [1, 1.05] : [1]) { v, k in v.scaleEffect(k, anchor: .topTrailing) } animation: { _ in .easeInOut(duration: 0.45) }
            .overlay(alignment: .bottom) { if game.s.lesson == .shop { TapHand().offset(y: 34) } }
            .accessibilityLabel(locked ? "Gadgets. Next: \(q.step.name) at level \(q.step.level)" : "Gadgets. Next: \(q.step.name) for \(q.step.price) dollars")
        } else {
            Button { game.openShop() } label: { Text("Gadgets") }.buttonStyle(ChunkyButton(size: 14))
        }
    }
}

/// The same hand as in the store, for things outside of it.
struct TapHand: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        PixelImage(key: "hand", size: 2.2) { .hand() }
            .phaseAnimator(calm ? [0] : [0, 9]) { v, y in v.offset(y: y) } animation: { _ in .easeInOut(duration: 0.38) }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Everything John can buy for himself.
struct GadgetList: View {
    let game: Game
    private var order: [Gadget] {
        func rank(_ g: Gadget) -> (Int, Int) { g.next(after: game.has(g)).map { $0.level <= game.level ? (0, $0.price) : (1, $0.level) } ?? (2, 0) }
        let all = Gadget.allCases.filter { game.has($0) > 0 || rank($0).0 != 0 || game.offered(.gadget($0)) }.sorted { rank($0) < rank($1) }, later = all.filter { rank($0).0 == 1 }.prefix(3).map { rank($0).1 }.last ?? 0
        return all.filter { rank($0).0 != 1 || rank($0).1 <= later }          // only what comes soon
    }
    var body: some View {
        VStack(spacing: 10) { ForEach(order) { g in row(g) } }
    }
    @ViewBuilder private func row(_ g: Gadget) -> some View {
        let n = game.has(g), q = g.next(after: n), open = q.map { $0.level <= game.level } ?? true, shown = q ?? g.steps[n - 1]
        HStack(spacing: 11) {
            GadgetPicture(gadget: g, step: q == nil ? n : n + 1, dim: !open)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(shown.name).font(.body(17, .heavy))
                    if g.steps.count > 1 { HStack(spacing: 3) { ForEach(0..<g.steps.count, id: \.self) { i in RoundedRectangle(cornerRadius: 2).fill(i < n ? Paint.green : .white).frame(width: 8, height: 8).overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Paint.navy, lineWidth: 1.5)) } }.accessibilityLabel("Step \(n) of \(g.steps.count)") }
                }
                Text(shown.text).font(.body(14, .medium)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if let q {
                if open, !game.offered(.gadget(g)) { Text("Another\nday").font(.body(13, .heavy)).multilineTextAlignment(.trailing) }
                else if open {
                    Button("$\(q.price)") { game.buy(g); if game.phase != .evening { game.sheet = nil } }
                        .buttonStyle(ChunkyButton(fill: Paint.gold)).disabled(!game.canBuy(g)).accessibilityLabel("Buy \(q.name) for \(q.price) dollars")
                } else { Text("Level \(q.level)").font(.body(15, .heavy)) }
            } else { Text("Done").font(.body(15, .heavy)).foregroundStyle(Paint.green) }
        }
        .foregroundStyle(Paint.navy).padding(11).card(open ? Paint.paper : Paint.soft, drop: 2.5).opacity(open ? 1 : 0.78)
    }
}

/// The shop during the day.
struct ShopCard: View {
    let game: Game
    var body: some View {
        VStack(spacing: 12) {
            HStack { PixelText("GADGETS", size: 2, big: true); Spacer(); PixelText("$\(game.s.cash)", size: 2).padding(.horizontal, 10).frame(minHeight: 36).card(Paint.wall, drop: 2) }
            ScrollView { GadgetList(game: game).padding(.vertical, 4).padding(.horizontal, 2) }.scrollBounceBehavior(.basedOnSize)
            Button("Back to work") { game.sheet = nil }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
        }
        .padding(16).card(Paint.sky, radius: 12).frame(maxWidth: 480).padding(.horizontal, 12).padding(.vertical, 20)
    }
}

/// A parcel for John.
struct GiftCard: View {
    let game: Game, gadget: Gadget
    @State private var open = false
    var body: some View {
        let q = gadget.next(after: game.has(gadget)) ?? gadget.steps.last!
        VStack(spacing: 14) {
            PixelText("LEVEL \(game.level)", size: 2.6, big: true, color: 0xffd84a, edge: 0x23385f)
            Text("A parcel for John").font(.body(17, .heavy))
            GadgetPicture(gadget: gadget, step: min(gadget.steps.count, game.has(gadget) + 1), size: 3.4)
                .scaleEffect(open ? 1 : 0.4).rotationEffect(.degrees(open ? 0 : -14))
            VStack(spacing: 3) { Text(q.name).font(.body(21, .heavy)); Text(q.text).font(.body(16, .medium)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            Button("Put them on") { game.acceptGift() }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true, size: 19))
        }
        .foregroundStyle(Paint.navy).padding(20).card().frame(maxWidth: 330).padding(24)
        .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.5)) { open = true } }
    }
}
