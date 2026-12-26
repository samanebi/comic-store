import Foundation
import simd

/// Something somebody gets ready before the store opens.
struct Prep { let at: () -> V3?, act: Act, secs: Float, icon: Icon?, held: Held, done: () -> Void }

/// Before the store opens: everybody comes in, and gets their part of the store ready.
extension Game {
    var preparing: Bool { phase == .morning && team.values.contains { $0.getsReady } }

    /// The team waits at the door, and comes in one after the other.
    func arriveForWork() {
        polish = 0
        for (k, w) in Staff.allCases.compactMap({ team[$0] }).enumerated() {
            w.script.clear(); w.brake(); w.job = nil; w.unload = nil; w.wait = 0; w.help = team.count > 4 ? 1 : 2; w.getsReady = true
            w.set(.idle)
            let q = world.scene.open(near: V2(286 + Float(k % 2) * 14, 238 + Float(k / 2) * 13))
            w.pos = q; w.fig.yaw = rad(180); w.turn(180)
            w.prep = Array(preps(for: w.who).shuffled().prefix(team.count > 4 ? 2 : 3))          // not everything every day, and nobody waits long
            w.script.wait(0.4 + 0.4 * Float(k))
            if k % 3 == 0 { w.script.call { w.say(.happy, 1.2) } }
        }
    }
    /// One more thing before the door opens. False when there is nothing left to do.
    func prepare(_ w: Worker, _ dt: Float) -> Bool {
        if w.help > 0, let j = early(for: w) {
            w.wait += dt
            if w.wait > 0.25 { w.wait = 0; w.help -= 1; w.job = j; begin(w, j) }
            return true
        }
        guard !w.prep.isEmpty else { w.getsReady = false; return false }
        let q = w.prep.removeFirst()
        guard let f = q.at() else { return true }
        w.go(f.x, f.y, f.z); w.face(f.z)
        w.script.call { w.fig.held = q.held; if let i = q.icon { w.say(i, min(1.6, q.secs)) } }
        w.hold(q.act, q.secs)
        w.script.call { [unowned self] in
            w.fig.held = .none; w.set(.idle)
            q.done(); polish += 1
            let d = V2(cos(rad(f.z)), sin(rad(f.z))) * 12
            world.spark(V3(w.pos.x + d.x, w.pos.y + d.y, 26), 6, [0xffffff, 0xffe07a], up: 34, out: 14, size: 1.3)
        }
        return true
    }
    /// Real work first: dirt, gaps on the shelves, everything that is broken. Two hands more for everybody, whatever they were hired for.
    private func early(for w: Worker) -> Job? {
        if w.who == .pip || w.who == .vera {
            if let q = trouble.first(where: { !claimed(.fix($0.id)) }) { return .fix(q.id) }
            if let g = Gadget.allCases.first(where: { s.broken.contains($0.rawValue) && !claimed(.repair($0)) }) { return .repair(g) }
            if owns(.print), !once.contains("print"), !claimed(.use(.print)) { return .use(.print) }
        }
        let dirt = world.decals.first(where: { $0.alpha >= 1 && $0.kind != 6 && !claimed(.sweep($0.id)) }).map { Job.sweep($0.id) }
        if w.who == .gus { if let dirt { return dirt }; if owns(.can), s.can > 0, !claimed(.use(.can)) { return .use(.can) } }
        if let b = openBays.filter({ !working($0) && comicsAt($0).count < 16 && s.inventory[Kind.at(bay: $0).rawValue] > 0 && !claimed(.shelf($0)) }).min(by: { comicsAt($0).count < comicsAt($1).count }) { return .shelf(b) }
        if owns(.figures), s.shown < figureRoom, s.figures > 0, !claimed(.figures) { return .figures }
        if owns(.island), s.island.count < islandRoom - 1, openKinds.contains(where: { s.inventory[$0.rawValue] > 2 }), !claimed(.island) { return .island }
        return w.who == .bruno ? nil : dirt
    }
    /// What everybody does before the first customer. The list grows with the store.
    private func preps(for w: Staff) -> [Prep] {
        let sc = world.scene, e = sc.layout.edge
        func spot(_ x: Float, _ y: Float, _ yaw: Float) -> () -> V3? { { let p = sc.open(near: V2(x, y)); return V3(p.x, p.y, yaw) } }
        func at(_ p: Layout.Piece, _ act: Act, _ secs: Float, _ i: Icon, _ s: Sound) -> Prep? {
            guard fronts[p] != nil else { return nil }
            return Prep(at: { [unowned self] in fronts[p] }, act: act, secs: secs, icon: i, held: .none, done: { [unowned self] in world.sound(s) })
        }
        func till(_ n: Int) -> Prep { Prep(at: { [unowned self] in let c = counter(n); return V3(c.stand.x, c.stand.y, c.yaw) }, act: .tinker, secs: 2.4, icon: .coin, held: .none, done: { [unowned self] in world.sound(.coin) }) }
        func sweep(_ x: Float, _ y: Float) -> Prep { Prep(at: spot(x, y, 200), act: .sweep, secs: 1.8, icon: nil, held: .broom, done: { [unowned self] in world.sound(.sweep) }) }
        func look(_ b: Int) -> Prep { Prep(at: { [unowned self] in let f = bayFront(b); return V3(f.x, f.y, 180) }, act: .sort, secs: 1.8, icon: .star, held: .none, done: { [unowned self] in world.sound(.stock) }) }
        var l: [Prep?] = []
        switch w {
        case .mia: l = [at(.coffee, .tinker, 1.6, .cup, .pop), till(0)]
        case .theo: l = [at(.glass, .tinker, 1.6, .star, .tap), owns(.till2) ? till(1) : nil]
        case .gus:
            l = [sweep(150, 150), sweep(e - 26, 190), sweep(170, 232)]
            if let h = sc.layout.has(.hall) ? sc.layout.space(.hall).lo : nil { l.append(sweep(h.x + 72, h.y + 112)) }
            l.append(at(.mirror, .tinker, 1.4, .star, .tap))
        case .bruno:
            l = [Prep(at: spot(238, 238, 0), act: .tinker, secs: 1.6, icon: .ok, held: .none, done: { [unowned self] in world.sound(.tap) }), Prep(at: spot(e - 16, 110, 0), act: .browse, secs: 1.6, icon: .eyes, held: .none, done: {})]
            if let h = sc.layout.has(.figures) ? sc.layout.space(.figures) : nil { l.append(Prep(at: spot(h.hi.x - 14, h.hi.y - 16, 225), act: .browse, secs: 1.4, icon: .eyes, held: .none, done: {})) }
        case .ines: l = [look(2), look(openBays[0]), at(.desk, .tinker, 1.6, .page, .page)]
        case .pip:
            for g in Gadget.allCases where bots[g] != nil {
                l.append(Prep(at: { [unowned self] in bots[g].map { let p = sc.open(near: $0.body.p + V2(16, 8)); return V3(p.x, p.y, 200) } }, act: .tinker, secs: 1.4, icon: .wrench, held: .none, done: { [unowned self] in s.wear[g.rawValue] = max(0, (s.wear[g.rawValue] ?? 0) - 0.12); world.sound(.fix) }))
            }
            l.append(at(.arcade, .tinker, 1.6, .coin, .chime(1)))
        case .nora:
            for f in islandFronts { l.append(Prep(at: { f }, act: .sort, secs: 1.4, icon: .star, held: .none, done: { [unowned self] in world.sound(.stock) })) }
            if owns(.figures) { l.append(Prep(at: { [unowned self] in figureFront }, act: .sort, secs: 1.4, icon: .star, held: .none, done: { [unowned self] in world.sound(.stock) })) }
        case .vera:
            l = [Prep(at: spot(120, 206, 225), act: .browse, secs: 1.2, icon: .eyes, held: .page, done: { [unowned self] in world.sound(.page) }), at(.stage, .tinker, 1.8, .song, .chime(3)), at(.arcade, .browse, 1, .eyes, .tap)]
        }
        return l.compactMap { $0 }
    }
}
