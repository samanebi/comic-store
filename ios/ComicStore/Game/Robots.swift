import Foundation
import simd

/// Something with wheels, wings or paws that finds its own way.
final class Bot {
    let g: Gadget?, body: Thing
    var home: V2
    var way: Track?, at: Float = 0, t: Float = 0, goal: Int?, bay = -1, load = 0, kind = Kind.hero, step = 0
    var wild: Float = 0, rest: Float = 0, smoke: Float = 0, spinV: Float = 0
    init(_ g: Gadget?, _ k: Thing.Kind, _ p: V2) { self.g = g; body = Thing(k, p, yaw: 90); home = p }
}

extension Game {
    /// Buys, breaks and mends change what rolls around.
    func parkBots() {
        for g in Gadget.allCases where g.isRobot {
            let n = has(g)
            guard n > 0 else { if let old = bots[g] { world.things.removeAll { $0 === old.body }; bots[g] = nil }; continue }
            let k: Thing.Kind = g == .robot ? .robot(n) : g == .stacker ? .stacker(n, 0) : g == .drone ? .drone(n) : .barista(n)
            if bots[g] == nil { bots[g] = Bot(g, k, world.scene.open(near: garage(g))) }
            let b = bots[g]!
            b.home = world.scene.open(near: garage(g))
            if case .stacker(_, let l) = b.body.kind { b.body.kind = .stacker(n, l) } else { b.body.kind = k }
            b.body.off = s.broken.contains(g.rawValue)
            if b.body.off { b.body.z = 0 }
            if !world.things.contains(where: { $0 === b.body }) { world.things.append(b.body) }
        }
    }
    private func garage(_ g: Gadget) -> V2 { g == .robot ? V2(168, 26) : g == .stacker ? V2(108, 34) : g == .drone ? V2(150, 80) : V2(70, 214) }
    func works(_ g: Gadget) -> Bool { has(g) > 0 && !s.broken.contains(g.rawValue) && !dark }

    // ------------------------------------------------------------------ driving
    func drive(_ r: Bot, to p: V2) {
        r.at = 0
        r.way = world.router.route(from: r.body.p, to: p, heading: nil, end: nil, avoid: []).map { w in Track([r.body.p] + w.dropFirst(), radius: 12, free: { [unowned self] in world.scene.isFree(at: $0) }) }
    }
    /// One beat on the way. False when it has arrived.
    func roll(_ r: Bot, _ dt: Float, _ speed: Float) -> Bool {
        guard let w = r.way else { return false }
        let b = r.body, ahead = w.direction(r.at + 6), turn = Person.diff(atan2(ahead.y, ahead.x), rad(b.yaw)), slow = max(0.15, 1 - abs(turn)) * min(1, (w.length - r.at + 3) / 14)
        let blocked = world.people.contains { simd_distance($0.pos, b.p + ahead * 12) < 9 }
        r.rest = blocked ? r.rest + dt : 0
        b.yaw += turn * min(1, dt * 7) * 180 / .pi
        r.at += (blocked && r.rest < 2.5 ? 0 : speed * slow) * dt; b.spin += dt * 6
        b.p = w.point(r.at)
        if w.length - r.at < 1 { r.way = nil; r.t = 0; return false }
        return true
    }

    func run(_ r: Bot, _ dt: Float) {
        guard let g = r.g else { return }
        if s.broken.contains(g.rawValue) {                             // it sits there and smokes
            r.smoke -= dt; r.body.off = true
            if r.smoke < 0 { r.smoke = 0.32; world.spark(V3(r.body.p.x, r.body.p.y, 24), 2, [0x6b6f78, 0x9a9da5, 0x4a4d57], up: 34, out: 7, size: 2.2) }
            return
        }
        guard phase != .title || g == .robot, phase != .night, !dark else { return }
        if r.wild > 0 { return rage(r, dt) }
        tire(g, r, dt)
        switch g {
        case .robot: broom(r, dt)
        case .stacker: stack(r, dt)
        case .drone: hover(r, dt)
        default: tea(r, dt)
        }
    }
    // ------------------------------------------------------------------ the broom
    private func broom(_ r: Bot, _ dt: Float) {
        let n = has(.robot), quick: Float = n > 2 ? 2.2 : n > 1 ? 1.5 : 1, b = r.body
        if roll(r, dt, 52 * quick) { return }
        if let id = r.goal {
            guard let i = world.decals.firstIndex(where: { $0.id == id }) else { r.goal = nil; return }
            if r.t == 0 { world.sound(.sweep) }
            r.t += dt * quick; b.spin += dt * 15; b.yaw += dt * 150
            world.decals[i].alpha = clamp(1.1 - r.t / 1.5)
            if Int(r.t * 5) != Int((r.t - dt * quick) * 5) { world.spark(V3(b.p.x, b.p.y, 1), 2, [0xefe6d6, 0xd8cbb8], up: 16, out: 20, size: 1.2) }
            if r.t > 1.6 { cleaned(id, by: nil); r.goal = nil }
        } else if let d = world.decals.first(where: { $0.alpha >= 1 && $0.kind != 6 && current != .sweep($0.id) && !team.values.map(\.job).contains(.sweep($0.id)) }) { r.goal = d.id; drive(r, to: d.p) }
        else if n > 1, let c = world.coins.first(where: { $0.taken < 0 && !$0.pull && $0.t > 1 }) {
            if simd_distance(V2(c.p.x, c.p.y), b.p) < 22 { if let i = world.coins.firstIndex(where: { $0.id == c.id }) { world.coins[i].pull = true; world.coins[i].v = .zero } } else { drive(r, to: V2(c.p.x, c.p.y)) }
        } else if simd_distance(b.p, r.home) > 6 { drive(r, to: r.home) }
    }
    // ------------------------------------------------------------------ the forklift
    private func stack(_ r: Bot, _ dt: Float) {
        let n = has(.stacker), b = r.body
        if roll(r, dt, n > 1 ? 74 : 50) { return }
        switch r.step {
        case 0:                                                        // anything to do?
            r.t += dt
            guard phase == .open, r.t > 1 else { return }
            r.t = 0
            if let q = openBays.filter({ !working($0) && comicsAt($0).count < 10 && s.inventory[Kind.at(bay: $0).rawValue] > 0 && !claimed(.shelf($0)) }).min(by: { comicsAt($0).count < comicsAt($1).count }) {
                r.bay = q; r.kind = Kind.at(bay: q); r.step = 1; drive(r, to: V2(136, 26))
            } else if simd_distance(b.p, r.home) > 6 { drive(r, to: r.home) }
        case 1:                                                        // the box from the back room
            if r.t == 0 { stockUsers.insert(-1); world.scene.wanted[.inventory] = true; world.sound(.open) }
            r.t += dt
            guard r.t > 0.9 else { return }
            r.load = min(n > 1 ? 16 : 8, s.inventory[r.kind.rawValue], 16 - comicsAt(r.bay).count); s.inventory[r.kind.rawValue] -= r.load
            stockUsers.remove(-1); world.scene.wanted[.inventory] = !stockUsers.isEmpty
            b.kind = .stacker(n, r.load); world.sound(.box); r.step = 2; r.t = 0
            let f = bayFront(r.bay); drive(r, to: V2(f.x + 2, f.y))
        case 2:                                                        // one after the other
            b.yaw += Person.diff(rad(180), rad(b.yaw)) * min(1, dt * 7) * 180 / .pi
            r.t += dt
            guard r.t > (n > 1 ? 0.13 : 0.24) else { return }
            r.t = 0
            guard r.load > 0, let k = world.scene.comics[r.bay].firstIndex(of: false) else { s.inventory[r.kind.rawValue] += r.load; r.load = 0; r.bay = -1; r.step = 0; b.kind = .stacker(n, 0); return }
            r.load -= 1; b.kind = .stacker(n, r.load)
            world.scene.setComic(r.bay, k, true); s.shelves[r.bay][k] = true
            if r.load % 3 == 0 { world.sound(.stock); world.spark(V3(20 + world.scene.bay(r.bay).x, world.scene.bay(r.bay).y, 46), 4, [0xffffff, 0xffe07a], up: 26, out: 14, size: 1.2) }
        default: r.step = 0
        }
    }
    // ------------------------------------------------------------------ the drone
    private func hover(_ r: Bot, _ dt: Float) {
        let b = r.body, up: Float = phase == .open || phase == .closing ? 62 : 0
        b.z += (up - b.z) * min(1, dt * 1.4); b.spin += dt * (b.z > 3 ? 10 : 0)
        guard b.z > 20 else { return }
        r.t += dt
        let thief = world.people.lazy.compactMap { $0 as? Customer }.first { $0.guilty && !$0.done }
        let e = world.scene.layout.edge, l = world.scene.layout.pull
        let to = thief?.pos ?? V2((e - l) / 2 + cos(r.t * 0.35) * (e + l) * 0.32, 104 + sin(r.t * 0.5) * 70)
        let d = to - b.p, far = simd_length(d)
        if far > 1 { b.p += d / far * min(far, (thief == nil ? 30 : 120) * dt); b.yaw += Person.diff(atan2(d.y, d.x), rad(b.yaw)) * min(1, dt * 5) * 180 / .pi }
        if let c = thief, far < 14, r.goal != c.id {                   // beep
            r.goal = c.id; world.sound(.alarm); haptic(false)
            world.ring(c.pos, 26, V3(1, 0.4, 0.3)); c.say(.eyes, 3, alert: true); c.heardBeep()
            if has(.drone) > 1, Float.random(in: 0..<1) < 0.7 {
                let took = c.lootWorth
                if case .runs = c.judged(.ask) { show("The drone found them, but they run!") } else { s.caught += 1; world.sound(.good); world.float(V3(c.pos.x, c.pos.y, 84), "$\(took) SAVED", 0x9be08a); capture("caught", 4.1, c.pos, "A lamp from above. A bag full of comics.", "BEEP!") }
            } else { show("The drone saw something go into a bag.") }
        }
    }
    // ------------------------------------------------------------------ something warm for the line
    private func tea(_ r: Bot, _ dt: Float) {
        if roll(r, dt, has(.barista) > 1 ? 66 : 48) { return }
        r.t += dt
        if let id = r.goal {
            r.goal = nil
            if let c = customer(id), c.served == 0, c.since != nil, simd_distance(c.pos, r.body.p) < 40 {
                c.since = world.time; c.tea = true; c.score += 0.6
                c.say(.cup, 1.8); world.sound(.pop); world.spark(V3(c.pos.x, c.pos.y, 44), 6, [0xffffff, 0xf0dcae], up: 24, out: 12, size: 1.4)
            }
            r.t = -2.2
            return
        }
        guard r.t > 0.6 else { return }
        r.t = 0
        if let c = (lines[0] + lines[1]).filter({ c in c.served == 0 && c.since.map { world.time - $0 > c.maxWait * 0.32 } ?? false }).max(by: { (world.time - $0.since!) / $0.maxWait < (world.time - $1.since!) / $1.maxWait }) {
            r.goal = c.id
            let p = [V2(0, -20), V2(0, 20), V2(20, 0), V2(-20, 0)].map { c.pos + $0 }.first { world.scene.isFree(at: $0) } ?? c.pos
            drive(r, to: p)
        } else if simd_distance(r.body.p, r.home) > 8 { drive(r, to: r.home) }
    }

    // ------------------------------------------------------------------ they wear out, and then they go crazy
    private func tire(_ g: Gadget, _ r: Bot, _ dt: Float) {
        guard phase == .open, s.lesson == .done else { return }
        let old = s.wear[g.rawValue] ?? 0, now = old + dt / 300 * (has(.tools) > 1 ? 0.2 : 0.42) * (g == .robot && has(.robot) > 2 ? 0.6 : 1)
        s.wear[g.rawValue] = now
        guard now > 0.8, s.broken.isEmpty, trouble.isEmpty, rushT <= 0, sheet == nil, dayPart > 0.1, dayPart < 0.86, !bots.values.contains(where: { $0.wild > 0 }), world.time - lastPlan > 14 else { return }
        if Float.random(in: 0..<1) < dt * 0.012 * (now - 0.6) * 3 { goCrazy(g) }
    }
    func goCrazy(_ g: Gadget) {
        guard let r = bots[g], r.wild <= 0, !s.broken.contains(g.rawValue) else { return }
        r.wild = 3.4; r.way = nil; r.goal = nil; r.spinV = 0; r.t = 0
        lastPlan = world.time
        world.sound(.zap); haptic(false)
        show(["The broom has its own ideas!", "The Stacker plays basketball!", "The drone is dizzy!", "The tea robot had too much tea!"][g == .robot ? 0 : g == .stacker ? 1 : g == .drone ? 2 : 3])
    }
    private func rage(_ r: Bot, _ dt: Float) {
        let b = r.body, g = r.g!
        r.wild -= dt; r.t += dt; r.spinV = min(900, r.spinV + dt * 700)
        b.yaw += r.spinV * dt; b.spin += dt * 24
        let a = r.t * 3.1 + Float(g.rawValue.count), q = b.p + V2(cos(a), sin(a * 1.3)) * 64 * dt
        if g == .drone { b.p = q; b.z = 46 + sin(r.t * 9) * 18 } else if world.scene.isFree(at: q) { b.p = q }
        r.smoke -= dt
        if r.smoke < 0 {
            r.smoke = 0.3
            world.spark(V3(b.p.x, b.p.y, b.z + 16), 5, [0xffe14a, 0xffffff, 0x7ff0e4], up: 50, out: 40, size: 1.5)
            if g == .robot, world.decals.count < 8, Bool.random(), world.scene.isFree(at: b.p) { world.addDirt(at: b.p + V2(.random(in: -9...9), .random(in: -9...9))) }
            if g == .stacker { world.spark(V3(b.p.x, b.p.y, 20), 4, [0xcf3f33, 0x2468b4, 0xeab32f, 0x1f9c93], up: 90, out: 60, paper: true) }
            for p in world.people where p !== john && !p.moving && simd_distance(p.pos, b.p) < 46 { p.say(.jam, 1) }
        }
        guard r.wild <= 0 else { return }
        if r.load > 0 { s.inventory[r.kind.rawValue] += r.load; r.load = 0 }
        r.bay = -1; r.step = 0
        stockUsers.remove(-1); world.scene.wanted[.inventory] = !stockUsers.isEmpty
        if g == .barista, world.scene.isFree(at: b.p) { world.addDirt(at: b.p, 0) }
        s.broken.insert(g.rawValue); s.wear[g.rawValue] = 0
        b.off = true; b.z = 0; b.p = world.scene.open(near: b.p); b.kind = g == .stacker ? .stacker(has(g), 0) : b.kind
        world.sound(.crash); world.shake = 0.12
        capture("robot", 3.9, b.p, "\(name(of: g)) worked very hard. Too hard.", ["BZZZT!", "KLONK!", "PFFFT."].randomElement()!)
        show("\(name(of: g)) is broken. Tap it to repair it.")
    }
    func name(of g: Gadget) -> String { "The \(g.steps[max(0, has(g) - 1)].name.lowercased())" }

    /// How quickly something gets fixed.
    var tinker: Float { [2.6, 1.3, 0.6][has(.tools)] }
    func repair(_ g: Gadget, by p: Person) {
        guard let r = bots[g], s.broken.contains(g.rawValue) else { return over(p) }
        let q = [V2(19, 0), V2(0, 19), V2(-19, 0), V2(0, -19)].map { r.body.p + $0 }.filter { world.scene.isFree(at: $0) }.min { simd_distance($0, p.pos) < simd_distance($1, p.pos) } ?? r.body.p
        p.go(q.x, q.y); p.face(at: r.body.p)
        tinkering(p, at: V3(r.body.p.x, r.body.p.y, 16)) { [unowned self] in
            guard s.broken.remove(g.rawValue) != nil else { return }
            r.body.off = false; r.wild = 0; r.t = 0; s.wear[g.rawValue] = 0
            world.ring(r.body.p, 34, V3(0.6, 1, 0.9)); reward(p, xp: 8, at: r.body.p)
            if let w = p as? Worker, w.who == .pip { w.say(.love, 1.4) }
        }
        over(p)
    }
    /// Hammering, sparks, and then it works again.
    func tinkering(_ p: Person, at q: V3, then: @escaping () -> Void) {
        let long = (p as? Worker)?.who == .pip ? 1.4 : tinker
        var t: Float = 0, beat: Float = 0
        p.script.call { p.fig.held = .wrench; p.set(.tinker) }
        p.script.add { [unowned self] dt in
            t += dt; beat -= dt; p.bar = min(1, t / long)
            if beat < 0 { beat = 0.36; world.sound(.fix); world.spark(q, 5, [0xffe14a, 0xffffff, 0xffb040], up: 46, out: 30, size: 1.3) }
            return t >= long
        }
        p.script.call { [unowned self] in p.bar = -1; p.fig.held = .none; p.set(.idle); world.sound(.good); then() }
    }
    /// Work that is not selling is worth something too, but only when John does it himself.
    func reward(_ p: Person, xp: Int, cash: Int = 0, at q: V2) {
        if p === john { gain(xp); world.float(V3(q.x, q.y, 50), cash > 0 ? "+$\(cash)" : "+\(xp) XP", 0x9be08a) }
        if cash > 0 { s.cash += cash; report.tips += cash }
    }

    // ------------------------------------------------------------------ the store cat
    func bringCat(from p: V2? = nil) {
        guard kitty == nil else { return }
        kitty = Bot(nil, .cat(p == nil ? 2 : 0), p ?? world.scene.open(near: V2(150, 150)))
        world.things.append(kitty!.body)
        if p == nil { kitty!.step = 2; kitty!.t = 20 }
    }
    func purr(_ r: Bot, _ dt: Float) {
        guard phase != .night else { return }
        r.body.spin += dt
        if roll(r, dt, 34) { r.body.kind = .cat(0); return }
        r.t -= dt
        guard r.t <= 0 else { return }
        switch r.step {
        case 0: r.step = 1; r.t = .random(in: 6...14); r.body.kind = .cat(1)          // sits and looks at people
        case 1 where Bool.random(): r.step = 2; r.t = .random(in: 20...45); r.body.kind = .cat(2)
        default:
            r.step = 0
            let e = world.scene.layout.edge, p = V2(.random(in: 70...e - 14), .random(in: 34...196))
            // it goes where the sun is
            drive(r, to: world.scene.open(near: p) { [unowned self] a in !queueSpots.contains { simd_distance($0, a) < 16 } })
        }
    }
    func petCat() {
        guard let k = kitty else { return finish() }
        k.way = nil; k.t = 6; k.step = 1; k.body.kind = .cat(1)
        let q = world.scene.open(near: k.body.p + V2(16, 4))
        john.go(q.x, q.y); john.face(at: k.body.p)
        john.hold(.tinker, 1)
        john.script.call { [unowned self] in
            world.sound(.meow); john.say(.love, 1.4)
            world.spark(V3(k.body.p.x, k.body.p.y, 16), 8, [0xcf3f33, 0xe58aa0], up: 36, out: 14, size: 1.6)
            if once.insert("cat").inserted { reward(john, xp: 3, at: k.body.p); for c in world.people { if let c = c as? Customer { c.score += 0.3 } } }
        }
        finish()
    }
}
