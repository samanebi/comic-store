import Foundation
import simd

/// Somebody John pays. They find their work themselves, and when there is none they have their own ideas.
final class Worker: Person {
    let who: Staff
    var prep: [Prep] = [], help = 0          // what they still get ready before the store opens
    var getsReady = false                       // still has something to do before the store opens
    var job: Game.Job?, wait: Float = 0, habit = Float.random(in: 14...40)
    /// What they carry goes back into the boxes if the day ends in between.
    var unload: (() -> Void)?
    init(_ g: Game, _ w: Staff, at p: V2) { who = w; super.init(g.world, look: Cast.look(w), at: p, yaw: 45, speed: 60) }
}

/// One of the two checkouts: where somebody stands behind it, where the comics go, and where the tips fly.
struct Counter { let stand: V2, yaw: Float, item: V2, coin: V2, out: V2 }

extension Game {
    // ------------------------------------------------------------------ who works here
    func hired(_ w: Staff) -> Bool { s.team[w.rawValue] != nil }
    func here(_ w: Staff) -> Bool { hired(w) && !s.resting.contains(w.rawValue) }
    var wages: Float { Staff.allCases.filter(here).reduce(0) { $0 + $1.wage } + (s.cat ? 0.5 : 0) }
    func canHire(_ w: Staff) -> Bool { !hired(w) && level >= w.level && s.cash - orderCost >= w.fee && !(w == .theo && !owns(.till2)) }
    func hire(_ w: Staff) {
        guard canHire(w) else { return haptic(false) }
        s.cash -= w.fee; s.team[w.rawValue] = 0; note(bought: "\(w.name) the \(w.job.lowercased())"); s.picks.removeAll { $0 == Offer.staff(w).key }
        muster(); haptic(false); world.sound(.cheer)
        if let p = team[w] { p.play(.wave); world.ring(p.pos, 40, V3(1, 0.93, 0.6)); world.spark(V3(p.pos.x + 6, p.pos.y + 6, 40), 34, [0xffd84a, 0xffffff, 0x7ff0e4, 0xcf3f33], up: 80, out: 44, size: 2) }
        save()
    }
    /// A day off costs nothing, and brings nothing.
    func dayOff(_ w: Staff) {
        guard hired(w) else { return }
        if s.resting.contains(w.rawValue) { s.resting.remove(w.rawValue) } else { s.resting.insert(w.rawValue) }
        muster(); haptic(true); world.sound(.tap); save()
    }
    /// Everybody who should be here is here.
    func muster() {
        for w in Staff.allCases {
            if here(w), team[w] == nil {
                let q = post(w), p = Worker(self, w, at: V2(q.x, q.y))
                p.fig.yaw = rad(q.z); p.turn(q.z)
                team[w] = p; world.people.append(p)
            } else if !here(w), let p = team[w] { letGo(p) }
        }
    }
    func letGo(_ p: Worker) {
        p.unload?(); p.unload = nil; p.job = nil; p.gone = true; team[p.who] = nil
        stockUsers.remove(p.id)
        for d in 0...1 where clerk(d) == nil {                         // this one gets finished on the way out
            for c in lines[d] where c.served > 0 && c.served < 3 { c.served = 3; world.things.removeAll { $0 === c.item } }
            lines[d].removeAll { $0.served == 3 }
        }
    }
    func dismissTeam() { for p in team.values { letGo(p) }; team = [:] }

    // ------------------------------------------------------------------ the checkouts
    func counter(_ n: Int) -> Counter {
        if n == 0 { let t = world.scene.till; return Counter(stand: tillStand, yaw: 0, item: V2(70, 270) + t, coin: V2(88, 262) + t, out: V2(1, -0.35)) }
        let c = world.scene.layout.area(.till2).center
        return Counter(stand: V2(c.x, c.y - 10), yaw: 90, item: V2(c.x - 4, c.y + 11), coin: V2(c.x, c.y + 30), out: V2(-0.7, 0.6))
    }
    func spots(_ n: Int) -> [V2] { n == 0 ? queueSpots : queueSpots2 }
    /// Who stands behind it. Mia has the first one, Theo the second, and each of them helps out when the other is not there.
    func clerk(_ n: Int) -> Worker? {
        if n == 0 { return team[.mia] ?? (owns(.till2) ? nil : team[.theo]) }
        return owns(.till2) ? team[.theo] : nil
    }
    func desk(of w: Worker) -> Int? { (0...1).first { clerk($0) === w } }
    /// The shorter line, if somebody is there to take the money.
    func bestDesk() -> Int { owns(.till2) && (clerk(1) != nil || atTill2) && lines[1].count < lines[0].count + (clerk(0) == nil && !atTill ? 1 : 0) ? 1 : 0 }

    /// Where somebody waits for work. Never in the way.
    func post(_ w: Staff) -> V3 {
        if w == .mia { return V3(tillStand.x, tillStand.y, 0) }
        if w == .theo, owns(.till2) { let c = counter(1); return V3(c.stand.x, c.stand.y, 90) }
        if w == .theo, !here(.mia) { return V3(tillStand.x, tillStand.y, 0) }
        return posts[w] ?? V3(150, 190, 45)
    }
    func findPosts() {
        let sc = world.scene, e = sc.layout.edge
        let want: [(Staff, V2)] = [(.gus, V2(e - 24, 78)), (.bruno, V2(246, 284)), (.ines, V2(140, 192)), (.pip, sc.layout.has(.office) ? sc.layout.space(.office).lo + V2(50, 34) : V2(112, 36)), (.nora, V2(e - 40, 34)), (.vera, V2(104, 212)), (.theo, V2(120, 212))]
        var used = queueSpots + queueSpots2 + readSpots.map { V2($0.x, $0.y) } + fronts.values.map { V2($0.x, $0.y) } + [V2(136, 18), V2(228, 250), V2(44, 20)]
        let ways = sc.layout.openDoors.map { $0.clear.grown(3) }
        for (w, p) in want { let q = sc.open(near: p) { a in !used.contains { simd_distance($0, a) < 17 } && !ways.contains { $0.has(a) } }; used.append(q); posts[w] = V3(q.x, q.y, 45) }
    }

    // ------------------------------------------------------------------ what they do
    func claimed(_ j: Job) -> Bool { current == j || jobs.contains(j) || team.values.contains { $0.job == j } }
    /// The end of a piece of work, for John and for everybody else.
    func over(_ p: Person) { if p === john { finish() } else { p.script.call { (p as? Worker)?.job = nil } } }
    func stock(_ p: Person, _ on: Bool) { if on { stockUsers.insert(p.id) } else { stockUsers.remove(p.id) }; world.scene.wanted[.inventory] = !stockUsers.isEmpty }

    func work(_ w: Worker, _ dt: Float) {
        guard phase == .open || phase == .closing || phase == .morning else { return }
        w.job = nil
        if phase == .morning, prepare(w, dt) { return }
        if let d = desk(of: w) {
            if simd_distance(w.pos, counter(d).stand) < 5, !w.moving {
                if let c = lines[d].first, c.ready, c.served == 0 { return serve(w, c) }
                return idle(w, dt)
            }
        } else if w.who == .vera, clerk(0) == nil, !atTill, current != .till, let c = lines[0].first, c.ready, c.served == 0 {
            let p = tillStand
            if simd_distance(w.pos, p) < 5 { return serve(w, c) }
            w.go(p.x, p.y, 0); w.face(0); return
        } else if let j = chore(for: w) {
            w.wait += dt
            if w.wait > w.slowness(level) { w.wait = 0; w.job = j; begin(w, j) }
            return
        }
        w.wait = 0
        let p = post(w.who)
        if simd_distance(w.pos, V2(p.x, p.y)) > 6 { w.go(p.x, p.y, p.z); w.face(p.z) } else { idle(w, dt) }
    }
    private func chore(for w: Worker) -> Job? {
        let all = w.who == .vera
        func people() -> [Customer] { world.people.compactMap { $0 as? Customer } }
        if w.who == .bruno || all {
            if let c = people().first(where: { $0.rude != nil && !$0.confronted && !claimed(.confront($0.id)) }) { return .confront(c.id) }
            if w.who == .bruno, let c = people().first(where: { $0.guilty && !$0.done && $0.id % 7 != 0 && !claimed(.confront($0.id)) && $0.pos.x < 250 }) { return .confront(c.id) }
        }
        if w.who == .ines || all, let c = people().first(where: { $0.asking != nil && !$0.attended && $0.role == .guest && world.time - $0.asking! > 2.5 && !claimed(.answer($0.id)) }) { return .answer(c.id) }
        if w.who == .ines || all, let c = people().first(where: { $0.searching && !$0.attended && world.time - $0.needed! > 4 && !claimed(.find($0.id)) }) { return .find(c.id) }
        if w.who == .pip || all {
            if phase == .open, owns(.parcels), s.parcels > 0, !claimed(.use(.parcels)), trouble.isEmpty { return .use(.parcels) }          // the office is theirs
            if let q = trouble.first(where: { !claimed(.fix($0.id)) }) { return .fix(q.id) }
            if let g = Gadget.allCases.first(where: { s.broken.contains($0.rawValue) && !claimed(.repair($0)) }) { return .repair(g) }
        }
        if w.who == .gus || all {
            if let d = world.decals.first(where: { $0.alpha >= 1 && $0.kind != 6 && !claimed(.sweep($0.id)) && bots[.robot]?.goal != $0.id }) { return .sweep(d.id) }
            if owns(.can), s.can >= canRoom, !claimed(.use(.can)) { return .use(.can) }
        }
        if w.who == .nora || all {
            if let x = strays.first(where: { !claimed(.tidy($0.id)) }) { return .tidy(x.id) }
            if let b = openBays.filter({ !working($0) && comicsAt($0).count < 11 && s.inventory[Kind.at(bay: $0).rawValue] > 0 && !claimed(.shelf($0)) }).min(by: { comicsAt($0).count < comicsAt($1).count }) { return .shelf(b) }
            if owns(.island), s.island.count < islandRoom - 6, openKinds.contains(where: { s.inventory[$0.rawValue] > 3 }), !claimed(.island) { return .island }
            if owns(.figures), s.shown < figureRoom - 2, s.figures > 0, !claimed(.figures) { return .figures }
        }
        return nil
    }
    func begin(_ w: Worker, _ j: Job) {
        switch j {
        case .sweep(let i): sweep(i, by: w)
        case .repair(let g): repair(g, by: w)
        case .fix(let i): fix(i, by: w)
        case .use(let p): use(p, by: w)
        case .answer(let i): advise(w, i)
        case .confront(let i): calm(w, i)
        case .shelf(let b): restock(w, b)
        case .tidy(let i): tidy(i, by: w)
        case .find(let i): find(i, by: w)
        case .island, .figures: restock(w, j)
        default: w.job = nil
        }
    }
    /// Everybody is a little strange when nobody looks.
    private func idle(_ w: Worker, _ dt: Float) {
        w.habit -= dt
        guard w.habit < 0 else { return }
        w.habit = .random(in: 24...60)
        switch w.who {
        case .mia: w.say(.coin, 1.6); w.play(.lookAround)
        case .gus: w.say(.song, 2.4); w.hold(.browse, 2)
        case .bruno: w.say(.cry, 2.2); w.script.call { w.fig.held = .book }; w.hold(.read, 2.6); w.script.call { w.fig.held = .none }
        case .ines: w.script.call { w.fig.held = .book }; w.hold(.read, 5); w.script.call { w.fig.held = .none; w.say(.love, 1.4) }
        case .pip: w.say(.love, 1.6); w.play(.wave)
        case .theo: w.say(.page, 1.8); w.hold(.tinker, 1.6)
        case .nora: w.say(.star, 1.6); w.play(.point)
        case .vera: w.say(.eyes, 1.4); w.play(.point); w.play(.point)
        }
    }

    // ------------------------------------------------------------------ Bruno
    private func calm(_ w: Worker, _ id: Int) {
        guard let c = customer(id), !c.done else { return over(w) }
        let thief = c.rude == nil
        if thief { c.halted = true; w.say(.eyes, 1.2, alert: true) } else { c.confronted = true }
        walk(to: c, by: w)
        w.script.call { [unowned self] in
            guard !c.done, !c.gone, thief ? c.guilty : c.rude != nil else { c.halted = false; return }
            c.look(at: w.pos)
            w.play(thief ? .point : .talk)
            if thief {
                let took = c.lootWorth
                _ = c.judged(.out); s.caught += 1; world.sound(.good)
                world.float(V3(w.pos.x, w.pos.y, 84), "$\(took) SAVED", 0x9be08a)
                capture("caught", 4.2, (w.pos + c.pos) / 2, "Bruno only raised one eyebrow.", "OOPS.")
            } else if c.warned(sure: true) { world.sound(.good); c.score += 0.5 }
        }
        over(w)
    }
    // ------------------------------------------------------------------ Ines
    private func advise(_ w: Worker, _ id: Int) {
        guard let c = customer(id), c.question != nil else { return over(w) }
        c.attended = true
        walk(to: c, by: w)
        w.hold(.talk, 1.3)
        w.script.call {
            guard let q = c.question else { return }
            let right = Float.random(in: 0..<1) < (w.who == .ines ? 0.92 : 0.7)
            c.answered(right ? q.answer : q.options.first { q.grade($0) == 1 } ?? q.answer, right ? 2 : 1)
        }
        over(w)
    }
    // ------------------------------------------------------------------ Nora
    /// A box from the back room, put down in front of a shelf, and everything finds its place.
    private func haul(_ w: Worker, to f: V3, take: @escaping () -> Int, put: @escaping () -> Bool, rest: @escaping () -> Void) {
        var n = 0, crate: Thing?
        w.go(136, 18, 270); w.face(270)
        w.script.call { [unowned self] in stock(w, true); world.sound(.open) }
        w.script.wait(0.2)
        w.steps(V2(136, -26)); w.script.wait(0.5)
        w.script.call { [unowned self] in n = take(); w.unload = rest; if n > 0 { w.fig.held = .box(n); w.stand = .carryIdle; w.set(.carryIdle); world.sound(.box) } }
        w.steps(V2(136, 18))
        w.script.call { [unowned self] in
            stock(w, false)
            guard n > 0 else { return }
            w.go(f.x, f.y, f.z); w.face(f.z)
            w.play(.putDown, rate: 1.4)
            w.script.call { [unowned self] in
                let d = V2(cos(rad(f.z + 90)), sin(rad(f.z + 90)))
                crate = Thing(.crate(n), w.pos + d * 15); world.things.append(crate!)
                w.fig.held = .none; w.stand = .idle; w.set(.sort); world.sound(.box)
            }
            var t: Float = 0.3, k = 0
            w.script.add { [unowned self] dt in
                t -= dt
                guard t <= 0 else { return false }
                t = 0.2; k += 1
                if !put() { return true }
                n -= 1; crate?.kind = .crate(max(1, n))
                if k % 3 == 0 { world.sound(.stock) }
                return false
            }
            w.script.call { w.unload = nil; rest(); crate?.folding = true; w.set(.idle); w.say(.ok, 1) }
        }
        over(w)
    }
    private func restock(_ w: Worker, _ b: Int) {
        let k = Kind.at(bay: b), f = bayFront(b)
        var left = 0
        haul(w, to: V3(f.x + 4, f.y, 180), take: { [unowned self] in left = min(16, s.inventory[k.rawValue], 16 - comicsAt(b).count); s.inventory[k.rawValue] -= left; return left }, put: { [unowned self] in
            guard left > 0, let g = world.scene.comics[b].firstIndex(of: false) else { return false }
            left -= 1; world.scene.setComic(b, g, true); s.shelves[b][g] = true
            return true
        }, rest: { [unowned self] in s.inventory[k.rawValue] += left; left = 0 })
    }
    private func restock(_ w: Worker, _ j: Job) {
        if j == .figures {
            var left = 0
            return haul(w, to: figurePlace(), take: { [unowned self] in left = min(s.figures, figureRoom - s.shown); s.figures -= left; return left }, put: { [unowned self] in
                guard left > 0, s.shown < figureRoom else { return false }
                left -= 1; s.shown += 1; showFigures(); return true
            }, rest: { [unowned self] in s.figures += left; left = 0 })
        }
        var load: [Int] = []
        haul(w, to: nextIsland(), take: { [unowned self] in
            for _ in 0..<min(16, islandRoom - s.island.count) { guard let k = openKinds.filter({ s.inventory[$0.rawValue] > 2 }).max(by: { s.inventory[$0.rawValue] < s.inventory[$1.rawValue] }) else { break }; s.inventory[k.rawValue] -= 1; load.append(k.rawValue) }
            return load.count
        }, put: { [unowned self] in
            guard s.island.count < islandRoom, let k = load.popLast() else { return false }
            s.island.append(k); showFigures(); return true
        }, rest: { [unowned self] in for k in load { s.inventory[k] += 1 }; load = [] })
    }
}
extension Worker {
    /// John is always a bit quicker, so there is something left for him.
    func slowness(_ level: Int) -> Float { who == .vera ? 2.6 : who == .bruno ? 1.2 : who == .gus ? 1.8 : who == .pip ? 2.4 : 1.4 }
}
