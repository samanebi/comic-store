import SwiftUI
import simd

/// In the evening the store becomes a floor plan. Above it is the real store, and it changes at once.
struct PlanView: View {
    @Bindable var game: Game
    let camera: Camera
    @State private var hand: Hand?
    @State private var refused: String?

    /// What the finger holds right now.
    private struct Hand { var piece: Layout.Piece?; var left = false; var by: CGSize = .zero; var plan: Layout; var problem: String? }
    private var plan: Layout { hand?.plan ?? game.s.layout }
    /// The plan always has room for the whole store, so nothing jumps while a wall moves.
    private var deep: Int { game.backMost }
    private var out: Float { game.knownRooms.filter { $0 != .hall }.map { $0.size.y + 10 }.max() ?? 0 }
    /// And the hall behind the wall with the comics.
    private var hall: Bool { game.knownRooms.contains(.hall) }
    private var size: V2 { Map.size(deep, out, hall) }

    var body: some View {
        GeometryReader { g in
            let tall = g.size.height > g.size.width
            Group {
                if tall { VStack(spacing: 0) { Color.clear.frame(height: g.size.height * 0.36); panel } }
                else { HStack(spacing: 0) { Color.clear.frame(width: g.size.width * 0.5); panel } }
            }
            .onAppear { camera.window = tall ? SIMD4(0, 0.03, 1, 0.35) : SIMD4(0, 0, 0.5, 1) }
            .onChange(of: tall) { _, t in camera.window = t ? SIMD4(0, 0.03, 1, 0.35) : SIMD4(0, 0, 0.5, 1) }
        }
        .onDisappear { camera.window = nil }
    }

    private var panel: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Text("Floor plan").font(.body(19, .heavy))
                Spacer(minLength: 4)
                Text("$\(Int(game.costPerMinute.rounded())) a minute").font(.body(15, .heavy)).monospacedDigit().contentTransition(.numericText()).accessibilityLabel("Rent, power and wages: \(Int(game.costPerMinute.rounded())) dollars a minute")
            }
            GeometryReader { g in
                let across = g.size.width / CGFloat(size.x), down = g.size.height / CGFloat(size.y)
                map(min(across, down)).frame(width: g.size.width, height: g.size.height)
            }
            HStack(spacing: 8) {
                Circle().fill(good ? Paint.green : Paint.red).frame(width: 11, height: 11)
                Text(words).font(.body(15)).lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            }
            HStack(spacing: 10) {
                Button("Tidy up") { withAnimation(.spring(duration: 0.35)) { refused = game.tidyPlan() } }.buttonStyle(ChunkyButton(wide: true)).accessibilityHint("Puts everything where it is least in the way")
                Button("Done") { game.stopPlanning() }.buttonStyle(ChunkyButton(fill: Paint.gold, wide: true))
            }
        }
        .foregroundStyle(Paint.navy)
        .frame(maxWidth: 560).padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 10).frame(maxWidth: .infinity)
        .background { UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14).fill(Paint.sky).overlay(alignment: .top) { Rectangle().fill(Paint.navy).frame(height: 2.5).padding(.horizontal, 12) }.ignoresSafeArea() }
    }
    private var good: Bool { hand.map { $0.problem == nil } ?? (refused == nil && game.flow.good) }
    private var words: String {
        if let h = hand { return h.problem ?? (h.piece.map { "\($0.name): this works." } ?? "\(h.left ? h.plan.back : h.plan.wall) of \(h.left ? game.backMost : game.wallMost) squares more. Rent grows with every square.") }
        if let refused { return refused }
        return game.flow.good && game.s.layout == game.firstPlan ? "Drag something. \(game.wallMost > 0 ? game.backMost > 0 ? "The gold handles move the walls." : "The gold handle moves the wall." : "People need room to walk.")\(plan.built.isEmpty ? "" : " Tap a wall to open a door.")" : game.flow.words
    }

    // ------------------------------------------------------------------ the plan
    private func map(_ u: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            PixelImage(key: "floor\(plan.wall)-\(plan.back)-\(deep)-\(Int(out))-\(hall)-\(plan.order.map { plan.has($0) ? $0.rawValue : "-" })-\(plan.openDoors.map(\.id))", size: u * 3) { Map.floor(plan, deep, out, hall) }.accessibilityHidden(true)
            ways(u)
            ForEach(game.knownRooms.filter { !plan.has($0) }) { r in lot(r, u) }
            ForEach(game.pieces) { p in piece(p, u) }
            if hand == nil {
                ForEach(plan.doorways) { d in door(d, u) }
                if plan.has(.figures) { mover(u) }
            }
            if game.wallMost > 0 { handle(u, left: false) }
            if game.backMost > 0 { handle(u, left: true) }
        }
        .frame(width: CGFloat(size.x) * u, height: CGFloat(size.y) * u, alignment: .topLeading)
        .coordinateSpace(name: "map")
        .animation(.spring(duration: 0.3, bounce: 0.25), value: game.s.layout)
    }
    private func at(_ p: V2, _ u: CGFloat) -> CGPoint { CGPoint(x: CGFloat(p.x - Map.corner(deep, out, hall).x) * u, y: CGFloat(p.y - Map.corner(deep, out, hall).y) * u) }

    // ------------------------------------------------------------------ rooms and doors
    /// A place where a room can be built.
    private func lot(_ r: Room, _ u: CGFloat) -> some View {
        let a = plan.space(r), p = at(a.center, u), f = r.feature, enough = game.s.cash - game.orderCost >= f.price && game.locked(f) == nil
        return Button {
            if game.locked(f) == nil, !enough { refused = "\(r.name): $\(f.price). Not enough money yet." } else { let n = game.stars(f); game.buy(f); refused = game.stars(f) > n ? nil : game.locked(f).map { "First: \($0.name)." } ?? game.toast }
        } label: {
            VStack(spacing: 2) { Text(r.name).font(.body(11, .heavy)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.7); Text("$\(f.price)").font(.body(12, .heavy)).monospacedDigit() }
                .foregroundStyle(Paint.navy.opacity(enough ? 1 : 0.6)).padding(3)
                .frame(width: CGFloat(a.hi.x - a.lo.x) * u, height: CGFloat(a.hi.y - a.lo.y) * u)
                .background { RoundedRectangle(cornerRadius: 4).fill((enough ? Paint.gold : Paint.paper).opacity(0.35)); RoundedRectangle(cornerRadius: 4).strokeBorder(Paint.navy.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [6, 5])) }
        }
        .buttonStyle(.plain).position(p).accessibilityLabel("Build the \(r.name.lowercased()) for \(f.price) dollars")
    }
    /// Every place a door can be. A tap opens or closes the wall there.
    private func door(_ d: Doorway, _ u: CGFloat) -> some View {
        let open = plan.doors.contains(d.id), long = max(20, CGFloat(d.half * 2 - 6) * u), size = d.across ? CGSize(width: 15, height: long) : CGSize(width: long, height: 15)
        return Button { withAnimation(.spring(duration: 0.25, bounce: 0.3)) { refused = game.toggle(d) } } label: {
            RoundedRectangle(cornerRadius: 5).fill(open ? Paint.gold : Paint.paper.opacity(0.9))
                .overlay { if open { RoundedRectangle(cornerRadius: 5).strokeBorder(Paint.navy, lineWidth: 2) } else { RoundedRectangle(cornerRadius: 5).strokeBorder(Paint.navy.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])) } }
                .overlay { Image(systemName: open ? "door.left.hand.open" : "plus").font(.system(size: 10, weight: .black)).foregroundStyle(Paint.navy) }
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle().inset(by: -10))
        }
        .buttonStyle(.plain).position(at(d.at, u)).zIndex(2.5)
        .accessibilityLabel("Door \(d.room.name.lowercased()) to \(d.other?.name.lowercased() ?? "store")").accessibilityValue(open ? "open" : "wall")
    }
    /// The figure room has two places: next to the office, or next to the front door.
    private func mover(_ u: CGFloat) -> some View {
        let a = plan.space(.figures), right = plan.order[1] == .figures
        return Button { withAnimation(.spring(duration: 0.35, bounce: 0.25)) { refused = game.swap(1) } } label: {
            Image(systemName: right ? "arrow.right" : "arrow.left").font(.system(size: 14, weight: .black)).foregroundStyle(Paint.paper).frame(width: 32, height: 28)
                .background { RoundedRectangle(cornerRadius: 6).fill(Paint.navy) }.contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain).position(at(V2(right ? a.hi.x + 6 : a.lo.x - 6, a.center.y), u)).offset(x: right ? 22 : -22).zIndex(2.6)
        .accessibilityLabel(right ? "Move the figure room next to the front door" : "Move the figure room next to the office")
    }

    /// How people walk, and where they get stuck.
    private func ways(_ u: CGFloat) -> some View {
        Canvas { c, _ in
            guard hand == nil else { return }
            for w in game.flow.ways {
                var p = Path(); p.addLines(w.map { at($0, u) })
                c.stroke(p, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 2.4 * u, lineCap: .round, lineJoin: .round, dash: [0.1, 7 * u]))
            }
            for p in game.flow.narrow { let q = at(p, u), r = 5.5 * u; c.fill(Path(roundedRect: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r), cornerRadius: 2 * u), with: .color(Paint.red.opacity(0.4))) }
            for (k, p) in (Array(game.queueSpots.prefix(3).enumerated()) + Array(game.queueSpots2.prefix(3).enumerated())) {
                let q = at(p, u), r = 4.6 * u
                c.fill(Path(ellipseIn: CGRect(x: q.x - r - u, y: q.y - r - u, width: 2 * r + 2 * u, height: 2 * r + 2 * u)), with: .color(Paint.navy))
                c.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .color([Paint.gold, Paint.red, Paint.green][k]))
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func piece(_ p: Layout.Piece, _ u: CGFloat) -> some View {
        let held = hand?.piece == p, area = game.s.layout.area(p), size = area.hi - area.lo, lo = at(area.lo, u), bad = held && hand?.problem != nil
        let big = CGSize(width: CGFloat(size.x) * u, height: CGFloat(size.y) * u), reach = max(0, (44 - min(big.width, big.height)) / 2)
        return ZStack {
            if held, let h = hand {                                    // the squares it would stand on
                let to = h.plan[p] - game.s.layout[p]
                RoundedRectangle(cornerRadius: 3).fill((bad ? Paint.red : Paint.green).opacity(0.35)).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(bad ? Paint.red : Paint.green, lineWidth: 2))
                    .frame(width: big.width, height: big.height).offset(x: CGFloat(to.x) * u, y: CGFloat(to.y) * u)
            }
            PixelImage(key: "piece\(p.rawValue)\(game.owns(.shelf2))", size: u * 3) { Map.piece(p, second: game.owns(.shelf2)) }
                .frame(width: big.width, height: big.height)
                .colorMultiply(bad ? Color(hex: 0xff9a8a) : .white)
                .shadow(color: Paint.navy.opacity(held ? 0.45 : 0), radius: 0, x: 0, y: held ? 5 : 0)
                .scaleEffect(held ? 1.05 : 1)
                .contentShape(Rectangle().inset(by: -min(reach, 9)))
                .offset(held ? hand!.by : .zero)
                .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("map")).onChanged { v in drag(p, v.translation, u) }.onEnded { _ in drop() })
        }
        .frame(width: big.width, height: big.height)
        .position(x: lo.x + big.width / 2, y: lo.y + big.height / 2)
        .zIndex(held ? 2 : 1)
        .animation(.spring(duration: 0.18), value: held)
        .accessibilityElement().accessibilityLabel(p.name)
        .accessibilityAction(named: "Left") { step(p, -1, 0) }.accessibilityAction(named: "Right") { step(p, 1, 0) }
        .accessibilityAction(named: "Up") { step(p, 0, -1) }.accessibilityAction(named: "Down") { step(p, 0, 1) }
    }
    private func handle(_ u: CGFloat, left: Bool) -> some View {
        let held = hand != nil && hand?.piece == nil && hand?.left == left, l = game.s.layout
        let p = at(V2(left ? -l.pull - 4 : l.edge + 4, 104), u)
        return RoundedRectangle(cornerRadius: 5).fill(Paint.gold).overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Paint.navy, lineWidth: 2.5))
            .overlay { Image(systemName: "arrow.left.and.right").font(.system(size: 13, weight: .black)) }
            .frame(width: 30, height: 46).contentShape(Rectangle().inset(by: -8)).scaleEffect(held ? 1.12 : 1)
            .position(x: p.x + (held ? hand!.by.width : 0), y: p.y).zIndex(3)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("map")).onChanged { v in drag(nil, v.translation, u, left: left) }.onEnded { _ in drop() })
            .animation(.spring(duration: 0.18), value: held)
            .accessibilityElement().accessibilityLabel(left ? "Wall behind the comics" : "Window wall").accessibilityValue(left ? "\(plan.back) of \(game.backMost) squares out" : "\(plan.wall) of \(game.wallMost) squares out")
            .accessibilityAdjustableAction { d in var l = game.s.layout; let n = d == .increment ? 1 : -1; if left { l = l.pulled(to: max(0, l.back + n)) } else { l.wall += n }; settle(l) }
    }

    private func drag(_ p: Layout.Piece?, _ by: CGSize, _ u: CGFloat, left: Bool = false) {
        if hand == nil { hand = Hand(piece: p, left: left, plan: game.s.layout); refused = nil; game.feel() }
        guard hand?.piece == p, hand?.left == left else { return }                         // a second finger does nothing
        var l = game.s.layout, move = by
        let one = CGFloat(Layout.square) * u, x = Int((by.width / one).rounded()), y = Int((by.height / one).rounded())
        if let p { let (a, b) = l.squares(p); l.put(p, a + x, b + y) }
        else if left {
            let n = min(max(0, l.back - x), game.backMost)
            move.width = min(max(by.width, -CGFloat(game.backMost - l.back) * one - 6), CGFloat(l.back) * one + 6)
            l = l.pulled(to: n)
        } else {
            l.wall = min(max(0, l.wall + x), game.wallMost)
            move.width = min(max(by.width, -CGFloat(game.s.layout.wall) * one - 6), CGFloat(game.wallMost - game.s.layout.wall) * one + 6)
        }
        hand!.by = move
        if l != hand!.plan { hand!.plan = l; hand!.problem = l == game.s.layout ? nil : game.problem(with: l); game.feel() }
    }
    private func drop() {
        guard let h = hand else { return }
        withAnimation(.spring(duration: 0.3, bounce: 0.3)) { hand = nil; settle(h.plan) }
    }
    private func settle(_ l: Layout) { if l != game.s.layout { refused = game.problem(with: l); game.move(to: l) } }
    private func step(_ p: Layout.Piece, _ x: Int, _ y: Int) { var l = game.s.layout; let (a, b) = l.squares(p); l.put(p, a + x, b + y); settle(l) }
}

/// Small drawings for the plan: one tile is a quarter of a floor square wide.
enum Map {
    /// `deep`: how many squares the wall behind the comics could go out.
    /// `out`: how far the rooms in front reach. `hall`: there is a hall behind that wall, or could be.
    static func corner(_ deep: Int, _ out: Float, _ hall: Bool) -> V2 { V2(hall ? -207 - Float(deep) * 12 : out > 0 ? min(-18, -9 - Float(deep) * 12) : -9 - Float(deep) * 12, -9) }
    static func size(_ deep: Int, _ out: Float, _ hall: Bool) -> V2 { let c = corner(deep, out, hall); return V2(273 - c.x, out > 0 ? 309 + (out / 3).rounded(.up) * 3 : 312) }
    static func floor(_ l: Layout, _ deep: Int, _ out: Float, _ hall: Bool) -> Bitmap {
        let all = size(deep, out, hall)
        var b = Bitmap(Int(all.x / 3), Int(all.y / 3), ax: 0, ay: 0)
        let corner = corner(deep, out, hall), o = -l.pull
        func box(_ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ c: UInt32) { let i = Int(((x0 - corner.x) / 3).rounded()), j = Int(((y0 - corner.y) / 3).rounded()); b.fill(i, j, Int(((x1 - corner.x) / 3).rounded()) - i, Int(((y1 - corner.y) / 3).rounded()) - j, c) }
        let e = l.edge
        box(o - 6, -6, e + 6, 210, 0x23385f); box(o - 6, 198, 268, 299, 0x23385f)                 // walls
        box(o, 0, e, 204, 0xdcab7c); box(o, 204, 262, 293, 0xdcab7c)
        for k in -l.back...24 { let v = Float(k) * 12; if v > o, v < e { box(v, 0, v + 3, 204, 0xd3a071) }; if v > o, v < 262 { box(v, 204, v + 3, 293, 0xd3a071) }; if v > 0, v < 293 { box(o, v, v < 204 ? e : 262, v + 3, 0xd3a071) } }
        box(62, 84, 134, 185, 0xf0e2c0); box(68, 90, 98, 135, 0x2b4a7c); box(98, 90, 128, 135, 0xe8823a); box(68, 135, 98, 179, 0x2f9c8c); box(98, 135, 128, 179, 0xe0b23c)       // the rug
        box(28, -6, 60, 0, 0xc98d4e); box(120, -6, 152, 0, 0xc98d4e)                          // stairs and back room
        box(e, 60, e + 6, 146, 0x9adcf5)                                                     // the window
        for r in l.built {                                                                   // the other rooms
            let a = l.space(r), (c, line): (UInt32, UInt32) = r == .hall ? (0x9a7bb8, 0x8d6fab) : r == .figures ? (0xcfe3e4, 0xf2e6cb) : (0xd3d8da, 0xc3c9cc)
            box(a.lo.x - 6, a.lo.y - 6, a.hi.x + 6, a.hi.y + 6, 0x23385f); box(a.lo.x, a.lo.y, a.hi.x, a.hi.y, c)
            if r == .figures { for i in 0..<Int((a.hi.x - a.lo.x) / 12) + 1 { for j in 0..<8 where (i + j) % 2 == 0 { box(a.lo.x + Float(i) * 12, a.lo.y + Float(j) * 12, min(a.hi.x, a.lo.x + Float(i) * 12 + 12), a.lo.y + Float(j) * 12 + 12, line) } } }
            else if r == .hall {
                for y in stride(from: a.lo.y + 12, to: a.hi.y, by: 12) { box(a.lo.x, y, a.hi.x, y + 3, line) }
                for i in 0..<5 { for j in 0..<4 { box(a.lo.x + 36 + Float(i) * 12, a.lo.y + 52 + Float(j) * 12, a.lo.x + 48 + Float(i) * 12, a.lo.y + 64 + Float(j) * 12, [0xec6f9a, 0x4fb0e0, 0xffd84a, 0x63c47a][(i + j * 3) % 4]) } }
                for q in l.exhibits(3) { let c = q.area.center; box(c.x - 7, c.y - 7, c.x + 7, c.y + 7, 0x23385f); box(c.x - 4, c.y - 4, c.x + 4, c.y + 4, [0xf5c542, 0xd8432f, 0xd8432f, 0xfffdf6, 0x5fd8cc, 0x63b553, 0xb8c4d0, 0xec6f9a, 0xb8c4d0][q.kind]) }
            }
            else { for y in stride(from: a.lo.y + 12, to: a.hi.y, by: 12) { box(a.lo.x, y, a.hi.x, y + 3, line) } }
        }
        for d in l.openDoors { box(d.hole.lo.x, d.hole.lo.y, d.hole.hi.x, d.hole.hi.y, 0xdcab7c) }
        box(262, 216, 268, 286, 0x7fc4ee); box(238, 228, 262, 274, 0x77808e)                  // front door and mat
        return b
    }
    static func piece(_ p: Layout.Piece, second: Bool) -> Bitmap {
        let a = p.home, w = Int(((a.hi.x - a.lo.x) / 3).rounded()), h = Int(((a.hi.y - a.lo.y) / 3).rounded()), line: UInt32 = 0x23385f
        var b = Bitmap(w, h, ax: 0, ay: 0)
        func body(_ x: Int, _ y: Int, _ ww: Int, _ hh: Int, _ c: UInt32) { b.fill(x, y, ww, hh, line); b.fill(x + 1, y + 1, ww - 2, hh - 2, c) }
        switch p {
        case .shelf:
            body(0, 0, w, h, 0xc9ced6)
            for k in 0..<4 {
                let y = Int(((Spot.bayY[k] - 18 - a.lo.y) / 3).rounded()), c = Kind.at(bay: k).color
                let on = second || k < 2
                for i in 0..<12 where y + i > 0 && y + i < h - 1 { b.fill(2, y + i, 3, 1, on ? (i % 3 == 0 ? 0xfffdf6 : c) : (i % 4 == 0 ? 0xb0b4ba : 0xe6e4dc)) }
            }
        case .till:
            b.fill(1, 1, w - 2, h - 2, 0xe9c79c)                     // John's place behind it
            body(7, 0, w - 7, 6, 0xf0bd7e); body(19, 0, 8, h, 0xf0bd7e); b.fill(25, 1, 1, h - 2, 0x1f5fae); b.fill(20, 5, 1, 1, 0xf0bd7e)
            b.fill(21, 8, 2, 4, 0x2a2d33); b.fill(20, 9, 1, 2, 0x8fd3f0); b.fill(11, 2, 3, 2, 0x8a5fc0)
            body(2, 10, 5, 5, 0xeab32f)
        case .bin: body(0, 0, w, h, 0xdca05a); for i in 0..<(w - 2) { b.fill(1 + i, 1, 1, h - 3, [0xcf3f33, 0x1f5fae, 0xfffdf6, 0xeab32f, 0x2f8f5b][i % 5]) }
        case .chairs: body(0, 0, 8, h, 0x2f9c8c); b.fill(2, 2, 4, h - 3, 0x55bfae); body(9, 0, 7, h, 0xeab32f); b.fill(11, 2, 3, h - 3, 0xffd257); b.fill(16, 1, 2, 2, 0xfff0b8); b.fill(16, 3, 2, 1, line)
        case .jukebox: body(0, 0, w, h, 0xcf3f33); b.fill(2, 1, w - 4, 2, 0x2bb5ab); b.fill(2, 3, w - 4, 2, 0xffd257)
        case .heater: b.fill(0, 0, w, h, line); for i in 0..<(w - 2) { b.fill(1 + i, 0, 1, h - 1, i % 2 == 0 ? 0xf59a4c : 0xc4622a) }
        case .figures:
            body(0, 0, w, h, 0xfffdf6); b.fill(1, 1, w - 2, 2, 0xd8432f)
            for i in 0..<4 { b.fill(2 + i * 3, 3, 2, 2, [0x8d9aa8, 0x855433, 0x63b553, 0x8f64c8][i]) }
            for i in 0..<5 { b.fill(1 + i * 3, 6, 1, 2, [0xf27e2c, 0x2bafa4, 0xf2b92c, 0xd8432f, 0xec6f9a][i]) }
        case .island, .island2, .island3:
            body(0, 0, w, h, 0xf0bd7e)
            for i in 0..<(h - 3) / 2 { b.fill(1, 1 + i * 2 + 1, 1, 1, [0xcf3f33, 0x2468b4, 0x1f9c93, 0x754f91][i % 4]); b.fill(w - 2, 1 + i * 2, 1, 1, [0x2468b4, 0xcf3f33, 0x754f91, 0x1f9c93][i % 4]) }
            b.fill(w / 2 - 1, h / 2 - 5, 2, 10, p == .island ? 0xd8432f : p == .island2 ? 0x3a6fb8 : 0x2f9f70)
        case .table: body(0, 0, w, h, 0xfffdf6); for i in 0..<4 { b.fill(1 + i * 3, 2, 2, 2, [0xf27e2c, 0x2bafa4, 0xf2b92c, 0xd8432f][i]); b.fill(1 + i * 3, 5, 1, 2, [0x8f64c8, 0x63b553, 0xec6f9a, 0x2468b4][i]) }
        case .giant: body(0, 0, w, h, 0xb7bfca); b.fill(1, 1, w - 2, 2, 0x2468b4); b.fill(w / 2 - 1, 1, 1, 1, 0x7ff0e4); b.fill(w / 2, 1, 1, 1, 0x7ff0e4)
        case .can: body(0, 0, w, h, 0x4fa04a); b.fill(1, 1, 1, 1, 0xffffff); b.fill(3, 1, 1, 1, 0xffffff); b.fill(1, 3, 3, 1, 0x23262e)
        case .coffee: body(0, 0, w, h, 0xb97d3c); b.fill(2, 1, 4, 3, 0x4a4d57); b.fill(3, 2, 1, 1, 0xcf3f33); for i in 0..<3 { b.fill(8 + i * 2, 2, 1, 2, 0xfffdf6) }
        case .mirror: body(0, 0, w, h, 0x9adcf5); b.fill(2, 1, 1, 1, 0xffffff)
        case .desk: body(0, 0, w, h, 0xe0a05c); b.fill(2, 1, 3, 3, 0xfffdf6); b.fill(3, 2, 1, 1, 0xcf3f33); b.fill(8, 1, 2, 2, 0x4fb0e0)
        case .till2: b.fill(1, 0, w - 2, h - 5, 0xe9c79c); body(0, h - 6, w, 6, 0xf0bd7e); b.fill(1, h - 2, w - 2, 1, 0x1f5fae); b.fill(5, h - 5, 4, 2, 0x2a2d33)
        case .glass: body(0, 0, w, h, 0xcdeefa); for i in 0..<4 { b.fill(2 + i * 3, 2, 2, 2, [0xcf3f33, 0xffd84a, 0x2468b4, 0x1f9c93][i]) }
        case .stage: body(0, 0, w, h, 0xe0a05c); b.fill(1, 1, w - 2, 3, 0xcf3f33); for i in 0..<6 { b.fill(2 + i * 3, 1, 1, 3, 0xa8322a) }; b.fill(w / 2, 6, 1, 3, 0x23262e); b.fill(2, h - 4, 2, 2, 0x4a4d57); b.fill(w - 4, h - 4, 2, 2, 0x4a4d57)
        case .arcade: body(0, 0, w / 2, h, 0x2468b4); body(w / 2, 0, w - w / 2, h, 0xec6f9a); b.fill(2, 2, w / 2 - 4, 2, 0x7ff0e4); b.fill(w / 2 + 2, 2, w / 2 - 4, 2, 0xffe14a)
        case .print: body(0, 0, w, h, 0xc9ced6); b.fill(2, 1, 5, 4, 0xfffdf6); b.fill(9, 2, 1, 1, 0x4fb0e0); b.fill(10, 2, 1, 1, 0xec6f9a); b.fill(11, 2, 1, 1, 0xffd84a)
        case .parcels: body(0, 0, w, h, 0xe0a05c); for i in 0..<2 { b.fill(2 + i * 5, 1, 4, 3, 0xc98f52); b.fill(3 + i * 5, 1, 1, 3, 0xf0dcae) }
        }
        return b
    }
}
