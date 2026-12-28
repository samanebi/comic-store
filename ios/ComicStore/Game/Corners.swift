import Foundation
import simd

/// The corners of the later chapters: what customers do there, and what John does.
extension Game {
    var canRoom: Int { 8 * max(1, stars(.can)) }
    var coinValue: Int { max(1, Int(Float(1 + level / 12) * (has(.magnet) > 2 ? 1.5 : 1) * (has(.suit) > 1 ? 2 : 1))) }
    var rareRoom: Int { 2 + 2 * stars(.glass) }
    var rarePrice: Int { 120 + 40 * stars(.glass) }
    var tokenRoom: Int { 40 * max(1, stars(.arcade)) }

    /// Something flew into the hungry bin.
    func feedCan() {
        s.can += 1
        let c = world.scene.layout.area(.can).center
        world.spark(V3(c.x, c.y, 26), 5, [0x63b553, 0xffffff, 0xffe07a], up: 34, out: 14, size: 1.3)
    }
    /// The floor is clean here. Sometimes something shines under the dirt.
    func cleaned(_ id: Int, by p: Person?) {
        guard let i = world.decals.firstIndex(where: { $0.id == id }) else { return }
        let q = world.decals[i].p
        world.decals.remove(at: i); jobs.removeAll { $0 == .sweep(id) }
        if p === john { today.dirt += 1 }
        world.spark(V3(q.x, q.y, 4), 6, [0xffffff, 0xffe07a], up: 40, out: 14, size: 1.3)
        guard p === john else { return }
        progress(.sweep)
        if level > 1 { gain(1) }
        if s.lesson == .done, Float.random(in: 0..<1) < 0.18 { world.dropCoin(coinValue * 2, from: V3(q.x, q.y, 6), toward: V2(0, 1)); world.sound(.chime(3)) }
    }
    /// The arm does it while John stays where he is.
    func sweepFromAfar(_ id: Int) {
        guard let d = world.decals.first(where: { $0.id == id }) else { return finish() }
        john.face(at: d.p)
        var from = V3.zero
        let to = V3(d.p.x, d.p.y, 5)
        john.script.call { [unowned self] in
            let v = d.p - john.pos, n = simd_length(v) > 1 ? simd_normalize(v) : V2(1, 0)
            from = V3(john.pos.x + n.x * 11, john.pos.y + n.y * 11, 39); john.set(.aim); world.sound(.zip)
        }
        john.script.add { [unowned self] dt in let k = min(1, (world.reach?.k ?? 0) + dt / 0.26); world.reach = Reach(from: from, to: to, k: k); return k >= 1 }
        var t: Float = 0
        john.script.call { [unowned self] in world.sound(.sweep) }
        john.script.add { [unowned self] dt in
            t += dt
            world.reach = Reach(from: from, to: to + V3(sin(t * 22) * 9, cos(t * 22) * 5, 0), k: 1)
            if let i = world.decals.firstIndex(where: { $0.id == id }) { world.decals[i].alpha = clamp(1.1 - t / 0.55) }
            return t > 0.55
        }
        john.script.call { [unowned self] in cleaned(id, by: john) }
        john.script.add { [unowned self] dt in let k = max(0, (world.reach?.k ?? 0) - dt / 0.26); world.reach = Reach(from: from, to: to, k: k); return k <= 0 }
        john.script.call { [unowned self] in world.reach = nil; john.set(.idle) }
        finish()
    }

    // ------------------------------------------------------------------ taps
    /// What a finger on this piece of furniture means right now.
    func touch(_ p: Layout.Piece) {
        func no(_ t: String) { haptic(true); world.sound(.tap); show(t) }
        switch p {
        case .can: s.can > 0 ? add(.use(.can)) : no("The bin is hungry.")
        case .coffee: once.contains("coffee") ? no("One coffee a day is enough for John.") : add(.use(.coffee))
        case .mirror: once.contains("mirror") ? no("John already looked like a hero today.") : add(.use(.mirror))
        case .desk: seller != nil ? add(.use(.desk)) : no("Nobody brought anything from the attic yet.")
        case .till2: add(.use(.till2))
        case .glass: no(s.rare == 0 ? "The glass case is empty. Buy a first issue in the evening." : "\(s.rare) of \(rareRoom) first issues. Each brings about $\(rarePrice).")
        case .stage: phase != .open ? no("Open the store first.") : onStage > 0 ? no("The show goes on!") : stageLeft == 0 ? no("The stage is tired. Tomorrow again.") : add(.use(.stage))
        case .arcade: stuckGame || tokens > 0 ? add(.use(.arcade)) : no("Beep, boop. Everything works.")
        case .print: once.contains("print") ? no(copies > 0 ? "\(copies) copies of John's comic are left." : "Sold out for today!") : add(.use(.print))
        case .parcels: s.parcels > 0 ? add(.use(.parcels)) : no("No orders from the internet right now.")
        default: break
        }
    }
    var seller: Customer? { world.people.lazy.compactMap { $0 as? Customer }.first { $0.role == .seller && $0.offers } }
    var stageLeft: Int { max(0, stars(.stage) - (0..<3).filter { once.contains("stage\($0)") }.count) }

    func use(_ p: Layout.Piece, by who: Person) {
        guard let f = p == .till2 ? { let c = counter(1); return V3(c.stand.x, c.stand.y, 90) }() : fronts[p] else { return over(who) }
        let c = world.scene.layout.area(p).center
        if p == .desk {
            let q = world.scene.open(near: V2(c.x, c.y - 20))
            who.go(q.x, q.y); who.face(at: c)
            who.script.call { [unowned self] in if let v = seller { v.look(at: who.pos); offer(v) } }
            who.script.until { [unowned self] in if case .card? = sheet { return false }; return true }
            return over(who)
        }
        who.go(f.x, f.y, f.z); who.face(f.z)
        switch p {
        case .can:
            who.script.call { who.set(.tinker) }; who.script.wait(who === john ? 1 : 1.6)
            who.script.call { [unowned self] in
                let n = s.can; s.can = 0; who.set(.idle); world.sound(.box); world.spark(V3(c.x, c.y, 26), 9, [0x63b553, 0xffffff], up: 40, out: 24)
                if n >= canRoom / 2, who === john { let v = Int.random(in: 1...4) * coinValue + 2; reward(john, xp: 3, cash: v, at: c); show(["Somebody threw away a comic with money in it.", "A coin under the gum.", "A lost earring. The owner says thank you."].randomElement()!) }
            }
        case .coffee:
            who.script.call { [unowned self] in who.fig.held = .cup; world.sound(.pop) }
            who.hold(.browse, 0.8)
            who.script.call { [unowned self] in who.fig.held = .none; once.insert("coffee"); boost = 45; gearUp(); who.say(.star, 1.4); world.sound(.zip); world.ring(who.pos, 40, V3(1, 0.85, 0.5)); show("Coffee! John is even quicker for a while.") }
        case .mirror:
            who.play(.levelUp, on: [(0.4, { [unowned self] in world.sound(.good); world.spark(V3(who.pos.x, who.pos.y, 60), 22, [0xffd84a, 0xffffff, 0xcf3f33], up: 60, out: 34) })])
            who.script.call { [unowned self] in
                once.insert("mirror"); reward(john, xp: 5, at: john.pos)
                for q in world.people { if let o = q as? Customer, simd_distance(o.pos, john.pos) < 140 { o.score += 0.6; o.say(.happy, 1.6) } }
                capture("mirror", 3.4, john.pos, "Nobody was looking. Everybody was looking.", "TA-DAA!")
            }
        case .stage:
            who.script.call { [unowned self] in
                if let k = (0..<3).first(where: { !once.contains("stage\($0)") }) { once.insert("stage\(k)") }
                let q = world.scene.layout.area(.stage).center
                onStage = 15; crowded = max(crowded, 16); nextGuest = min(nextGuest, 0.4); world.sound(.cheer)
                world.spark(V3(q.x, q.y, 40), 50, [0xffd84a, 0xffffff, 0x7ff0e4, 0xcf3f33, 0xec6f9a], up: 90, out: 60, paper: true)
                show(["Live drawing battle!", "Open microphone! Who reads the villain?", "The band plays every theme song."].randomElement()!)
            }
            who.play(.wave)
        case .arcade:
            if stuckGame { who.play(.angry, on: [(0.3, { [unowned self] in world.sound(.crash); world.shake = 0.08; world.spark(V3(c.x, c.y, 40), 14, [0xffe14a, 0x7ff0e4], up: 50, out: 30) })], rate: 1.6); who.script.wait(0.35) }
            who.script.call { [unowned self] in
                who.set(.idle)
                let n = tokens; tokens = 0
                if stuckGame { stuckGame = false; reward(john, xp: 6, at: c); show("One kick, and it works again.") }
                if n > 0 { s.cash += n; report.sales += n; world.float(V3(c.x, c.y, 62), "+$\(n)", 0xffe07a); world.sound(.coin) }
            }
        case .print:
            who.script.call { [unowned self] in who.set(.tinker); world.sound(.slow) }; who.script.wait(1.8)
            who.script.call { [unowned self] in
                who.set(.idle); once.insert("print"); copies = 10 + 6 * stars(.print); world.sound(.gift)
                world.spark(V3(c.x, c.y, 36), 26, [0xffffff, 0xf2eada, 0x4fb0e0, 0xffd84a], up: 80, out: 40, paper: true)
                reward(john, xp: 6, at: c); show("\(copies) copies of \"John and the Last Page\". Fresh from the press!")
            }
        case .parcels:
            func pack() {
                who.script.call { [unowned self] in
                    guard s.parcels > 0 else { return }
                    who.play(.tinker); who.hold(.sort, 1.1)
                    who.script.call { [unowned self] in
                        guard s.parcels > 0 else { return }
                        s.parcels -= 1
                        let v = Int.random(in: 40...70) + level / 2; furnish()
                        world.sound(.box); report.sales += v; s.cash += v; world.float(V3(c.x, c.y, 48), "+$\(v)", 0xffe07a); reward(john, xp: 4, at: who.pos); pack()
                    }
                }
            }
            pack()
        default: break
        }
        over(who)
    }

    // ------------------------------------------------------------------ what goes on by itself
    func corners(_ dt: Float) {
        if onStage > 0 {
            let was = onStage
            onStage -= dt
            let q = world.scene.layout.area(.stage).center
            if Int(was * 2) != Int(onStage * 2) { world.spark(V3(q.x, q.y, 34), 3, [0xffd84a, 0xec6f9a, 0x7ff0e4], up: 50, out: 30, paper: true); if Int(onStage) % 3 == 0 { for p in world.people where p is Customer && !p.moving && !p.seated && p.act == p.stand && simd_distance(p.pos, q) < 130 { p.set(.cheer) } } }
            if Int(was) != Int(onStage), Int(onStage) % 2 == 0 { world.dropCoin(coinValue, from: V3(q.x, q.y + 26, 20), toward: V2(-0.2, 1)) }
            if onStage <= 0 { for p in world.people { (p as? Customer)?.score += 0.8 }; capture("stage", 3.7, q, "Three songs, two pens, one very loud guitar.", "ENCORE!") }
        }
        guard phase == .open else { return }
        // orders from the internet
        if owns(.parcels), dayPart < 0.9, s.parcels < 1 + stars(.parcels), Float.random(in: 0..<1) < dt / 70 { s.parcels += 1; furnish(); world.sound(.pop) }
        if owns(.arcade), !stuckGame, !once.contains("stuck"), dayPart > 0.3, Float.random(in: 0..<1) < dt / 200 { stuckGame = true; once.insert("stuck"); world.sound(.zap) }
    }
    /// Which corner somebody passes on their way through the store.
    func attraction(for c: Customer) -> Layout.Piece? {
        if let p = leastDoing?.piece, Bool.random() { return p }          // what customers do least
        let r = Float.random(in: 0..<1)
        var at: Float = 0
        for (p, odds) in [(Layout.Piece.mirror, 0.10), (.coffee, 0.16 + 0.05 * Float(stars(.coffee))), (.arcade, c.sort == .student || c.sort == .skater ? 0.30 : 0.10), (.glass, c.sort == .collector ? 0.42 : 0.05)] as [(Layout.Piece, Float)] {
            guard fronts[p] != nil else { continue }
            if p == .arcade, stuckGame || dark { continue }
            if p == .glass, s.rare == 0 { continue }
            at += odds
            if r < at { return p }
        }
        return nil
    }

    // ------------------------------------------------------------------ balloons, hints, taps
    func moreBalloons() -> [Tip] {
        var t: [Tip] = []
        for g in Gadget.allCases where s.broken.contains(g.rawValue) && !claimed(.repair(g)) { if let r = bots[g] { t.append(Tip(icon: .wrench, p: V3(r.body.p.x, r.body.p.y, 34), alert: true)) } }
        for q in trouble where !claimed(.fix(q.id)) { t.append(Tip(icon: q.kind == .leak ? .drop : q.kind == .fuse ? .plug : .wrench, p: V3(q.p.x, q.kind == .fuse ? 2 : q.p.y, q.kind == .fuse ? 78 : q.kind == .leak ? 14 : 30), alert: true)) }
        for x in world.things { if case .page = x.kind, !claimed(.page(x.tag)) { t.append(Tip(icon: .page, p: V3(x.p.x, x.p.y, 22))) } }
        for x in strays where !claimed(.tidy(x.id)) { t.append(Tip(icon: .lying, p: V3(x.thing.p.x, x.thing.p.y, 8))) }
        guard phase == .open else { return t }
        func tip(_ p: Layout.Piece, _ i: Icon, alert: Bool = false) { if fronts[p] != nil, !claimed(.use(p)) { t.append(Tip(icon: i, p: world.scene.tip(Spot(p)!), alert: alert)) } }
        if owns(.can), s.can >= canRoom { tip(.can, .trash) }
        if seller != nil { tip(.desk, .ask) }
        if stuckGame { tip(.arcade, .plug, alert: true) } else if tokens >= tokenRoom { tip(.arcade, .coin) }
        if owns(.stage), stageLeft > 0, onStage <= 0, dayPart > (stageLeft == stars(.stage) ? 0.1 : stageLeft > 1 ? 0.36 : 0.66), rushT <= 0 { tip(.stage, .song) }
        if owns(.print), !once.contains("print") { tip(.print, .comic) }
        if owns(.parcels), s.parcels > 0 { tip(.parcels, .parcel) }
        return t
    }
    func moreHints() -> String? {
        if trouble.contains(where: { $0.kind == .fuse }) { return "The lights are out. Tap the fuse next to the back room." }
        if trouble.contains(where: { $0.kind == .pile && !claimed(.fix($0.id)) }) { return "The shelf fell down. Tap it." }
        if world.people.contains(where: { let k = $0 as? Pupil; return k?.lost == true && k?.found == false && !claimed(.comfort($0.id)) }) { return "A child is lost. Tap them." }
        if let f = silly { return f == .ac ? "The AC is on, and it is cold. People freeze!" : "The heater is on, and it is warm. People melt!" }
        if let g = Gadget.allCases.first(where: { s.broken.contains($0.rawValue) && !claimed(.repair($0)) }) { return "\(name(of: g)) needs a repair." }
        if trouble.contains(where: { !claimed(.fix($0.id)) }) { return "It drips from the ceiling. Tap the puddle." }
        if seller != nil, !claimed(.use(.desk)) { return "Somebody brought an old comic. Tap the desk." }
        return nil
    }
    /// Robots, the cat, a page on the floor, something broken: the nearest one under the finger.
    func hit(_ col: Float, _ row: Float, _ reach: Float) -> Job? {
        let sc = world.scene
        var best: (Float, Job)?
        func look(_ p: V3, _ wide: Float, _ tall: Float, _ j: Job) {
            let dx = abs(col - sc.col(p.x, p.y)), up = sc.row(p.x, p.y, p.z) - row, w = max(wide, reach * 0.6)
            if dx < w, up > -8, up < tall, best == nil || dx < best!.0 { best = (dx, j) }
        }
        for g in Gadget.allCases where s.broken.contains(g.rawValue) { if let r = bots[g] { look(V3(r.body.p.x, r.body.p.y, 0), 16, 56, .repair(g)) } }
        for q in trouble { look(V3(q.p.x, q.kind == .fuse ? 2 : q.p.y, q.kind == .fuse ? 20 : 0), q.kind == .pile ? 26 : 18, q.kind == .fuse ? 90 : 46, .fix(q.id)) }
        for k in world.people { if let k = k as? Pupil, k.lost, !k.found { look(V3(k.pos.x, k.pos.y, 0), 17, 70, .comfort(k.id)) } }
        for x in world.things { if case .page = x.kind { look(V3(x.p.x, x.p.y, 0), 15, 40, .page(x.tag)) } }
        for x in strays { look(V3(x.thing.p.x, x.thing.p.y, 0), 14, 34, .tidy(x.id)) }
        if best == nil, let k = kitty { look(V3(k.body.p.x, k.body.p.y, 0), 13, 20, .pet) }
        return best?.1
    }
    /// The same for test runs and the title picture.
    func autoMore() -> Job? {
        if let q = trouble.first(where: { !claimed(.fix($0.id)) }) { return .fix(q.id) }
        if let k = world.people.compactMap({ $0 as? Pupil }).first(where: { $0.lost && !$0.found && !$0.moving }) { return .comfort(k.id) }
        guard phase == .open else { return nil }
        if owns(.till2), clerk(1) == nil, lines[1].contains(where: { $0.ready }), !atTill2 { return .use(.till2) }
        if let g = Gadget.allCases.first(where: { s.broken.contains($0.rawValue) && !claimed(.repair($0)) }) { return .repair(g) }
        if seller != nil { return .use(.desk) }
        if owns(.can), s.can >= canRoom, !claimed(.use(.can)) { return .use(.can) }
        if let x = world.things.first(where: { if case .page = $0.kind { return true }; return false }) { return .page(x.tag) }
        guard line.isEmpty || clerk(0) != nil else { return nil }
        if owns(.print), !once.contains("print") { return .use(.print) }
        if owns(.stage), stageLeft > 0, onStage <= 0, dayPart > 0.3 * Float(stars(.stage) - stageLeft) + 0.1 { return .use(.stage) }
        if stuckGame || tokens >= tokenRoom { return .use(.arcade) }
        if owns(.parcels), s.parcels > 0 { return .use(.parcels) }
        if owns(.mirror), !once.contains("mirror") { return .use(.mirror) }
        return nil
    }
}
