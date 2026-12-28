import Foundation
import simd

/// What makes a day different from the one before.
enum Special: String, CaseIterable {
    case school, rich, cat, shelf, leak, lost, film, fuse, seller, star, critic, alien
    var level: Int { switch self { case .lost: 2; case .rich: 3; case .leak: 4; case .cat: 6; case .school: 8; case .shelf: 14; case .film: 24; case .fuse: 41; case .seller: 43; case .star: 55; case .critic: 61; case .alien: 77 } }
    /// Something to enjoy. The others are work.
    var nice: Bool { [.rich, .cat, .film, .star, .alien, .seller, .critic].contains(self) }
    var accident: Bool { [.shelf, .leak, .fuse].contains(self) }
    var name: String { switch self { case .school: "School class"; case .rich: "Rich customer"; case .cat: "Stray cat"; case .shelf: "Shelf falls"; case .leak: "Leak"; case .lost: "Lost child"; case .film: "Film maker"; case .fuse: "Blown fuse"; case .seller: "Attic seller"; case .star: "Famous artist"; case .critic: "Secret critic"; case .alien: "Alien" } }
}
struct Happening { var at: Float, what: Special }

/// Something that is not where it should be.
struct Trouble { enum Kind { case pile, leak, fuse }; let id: Int, kind: Kind, p: V2; var bay = -1, thing: Thing?, comics: [Int] = [], t: Float = 0, drip: Float = 0 }

/// A child without a parent next to it: from the school class, or lost.
final class Pupil: Person {
    unowned let game: Game
    weak var teacher: Customer?
    var lost = false, found = false, wait: Float = 0
    private var litter = 0
    init(_ g: Game, at p: V2) { game = g; super.init(g.world, look: Cast.kid(), at: p, yaw: 180, speed: .random(in: 50...64)) }
    /// Looks at everything, touches everything, and drops something.
    func roam() {
        script.call { [unowned self] in
            guard teacher?.busyWithClass == true else { return }
            let sc = world.scene, n = Float.random(in: 0..<1)
            if litter < 2, n < 0.34 {
                litter += 1
                if game.owns(.can), game.s.can < game.canRoom, Bool.random(), let f = game.fronts[.can] {
                    go(f.x, f.y, f.z); face(f.z)
                    play(.take, on: [(0.44, { [unowned self] in game.feedCan(); say(.happy, 1.2) })], rate: 1.5)
                } else { play(.cheer, rate: 1.6); script.call { [unowned self] in game.dropDirt(near: pos, .random(in: 3...5), most: 10); world.sound(.page) } }
            } else if n < 0.62 {
                let b = game.openBays.randomElement()!, f = game.bayFront(b), q = sc.open(near: V2(f.x + .random(in: 4...16), f.y + .random(in: -12...12)))
                go(q.x, q.y, 180); face(180); hold(.browse, .random(in: 1.5...3))
                if Bool.random() { script.call { [unowned self] in say([.comic, .love, .happy, .ask].randomElement()!, 1.3) } }
            } else {
                let piece = [Layout.Piece.mirror, .arcade, .stage, .glass].filter { game.fronts[$0] != nil }.randomElement(), e = sc.layout.edge
                let q = piece.flatMap { game.fronts[$0] }.map { V2($0.x + .random(in: -9...9), $0.y + .random(in: 0...8)) } ?? V2(.random(in: 66...e - 14), .random(in: 60...196)), p = sc.open(near: q)
                go(p.x, p.y); hold([.browse, .cheer, .lookAround].randomElement()!, 1.6)
            }
            roam()
        }
    }
    func goHome() {
        leader = nil; script.clear(); set(.idle)
        let e = game.exits.randomElement()!
        go(e.x, e.y); script.call { [unowned self] in gone = true }
    }
    override func update(_ dt: Float) {
        super.update(dt)
        if lost, !found { wait += dt; if bubble == nil { say(.cry, 1.6, alert: true) } }
        if teacher == nil, !lost, script.isEmpty { goHome() }          // the class went without it
    }
}

extension Game {
    // ------------------------------------------------------------------ the plan of the day
    func planDay() {
        plans = []; lastPlan = -99; mess = 0; crowded = 0
        guard level >= 2, s.day > 1, s.lesson == .done, !Brain.shared.ready else { return }          // the director decides during the day
        let most = level < 4 ? 1 : level < 30 ? Int.random(in: 1...2) : Int.random(in: 2...3)
        var pool = Special.allCases.filter { fresh($0) }
        var picked: [Special] = []
        if let new = pool.filter({ !s.told.contains("new-\($0.rawValue)") }).min(by: { $0.level < $1.level }) { picked.append(new); pool.removeAll { $0 == new } }          // what has never happened comes first
        while picked.count < most, let x = pool.randomElement() {
            pool.removeAll { $0 == x }
            if x.accident, picked.contains(where: \.accident) || Float.random(in: 0..<1) < 0.35 { continue }          // never two accidents on one day
            picked.append(x)
        }
        let slots = [Float.random(in: 0.14...0.24), .random(in: 0.64...0.72), .random(in: 0.36...0.42)]
        plans = zip(picked.shuffled(), slots).map { Happening(at: $1, what: $0) }.sorted { $0.at < $1.at }
        s.events = Array((s.events + picked.map(\.rawValue)).suffix(4))
    }
    /// Possible at this level, and not one of the last things that happened. With few to choose from, only the very last one waits.
    func fresh(_ x: Special) -> Bool {
        let n = Special.allCases.filter { $0.level <= level && possible($0) }.count
        return x.level <= level && possible(x) && !s.events.suffix(max(0, min(4, n - 2))).contains(x.rawValue)
    }
    func possible(_ x: Special) -> Bool {
        switch x {
        case .cat: !s.cat && !s.told.contains("cat")
        case .seller: owns(.desk)
        case .shelf: showToday == nil
        default: true
        }
    }
    /// Everything on the plan, and everything that goes on by itself.
    func happenings(_ dt: Float) {
        if crowded > 0 { crowded -= dt }
        if phase == .open, let x = plans.first, dayPart > x.at, rushT <= 0, sheet == nil, trouble.isEmpty, world.time - lastPlan > 12, !bots.values.contains(where: { $0.wild > 0 }) {
            plans.removeFirst(); happen(x.what)
        }
        if mess > 0 {                                                  // the class is gone, and there is something to win
            mess -= dt
            if !world.decals.contains(where: { $0.kind != 6 }) {
                mess = 0
                let n = 12 + level
                s.cash += n; report.tips += n; gain(6); world.sound(.gift)
                world.float(V3(john.pos.x, john.pos.y, 88), "CLEAN AGAIN +$\(n)", 0x9be08a)
            }
        }
        corners(dt)
    }
    func happen(_ x: Special) {
        lastPlan = world.time; s.told.insert("new-\(x.rawValue)")
        switch x {
        case .school: schoolClass()
        case .rich: guest(.rich, Cast.rich(), .collector); show("A rich collector walks in. Keep the shelves full!"); world.sound(.gift)
        case .critic: guest(.critic, Cast.critic(), .office)
        case .alien: guest(.alien, Cast.alien(), .student); show("Is that a costume?"); world.sound(.zip)
        case .film: guest(.film, Cast.star(), .student); show("Somebody films your store. Let it shine!")
        case .star: guest(.star, Cast.star(), .office); show("A famous artist is here! Everybody wants an autograph."); crowded = 34; nextGuest = 0.2; world.sound(.cheer)
        case .seller: guest(.seller, Cast.random(Cast.collector), .collector)
        case .cat:
            let p = world.scene.open(near: V2(250, 250)), k = Bot(nil, .cat(0), p)
            kitty = k; world.things.append(k.body); drive(k, to: world.scene.open(near: V2(170, 224))); world.sound(.meow)
            k.step = 1; k.t = 60
            john.script.call { [unowned self] in john.say(.paw, 2) }
            catCard()
        case .shelf: collapse()
        case .leak: leak()
        case .fuse: blowFuse()
        case .lost:
            let c = Pupil(self, at: exits.randomElement()!), q = world.scene.open(near: V2(140, 196))
            c.lost = true; c.fade = 0; world.people.append(c)
            c.go(q.x, q.y, 45); c.face(45); world.sound(.pop)
            show("A child is all alone. Tap them.")
        }
    }
    @discardableResult func guest(_ r: Customer.Role, _ look: Look, _ sort: Customer.Sort) -> Customer {
        let c = Customer(self, sort, at: exits.randomElement()!)
        c.fig.look = look; c.role = r; c.fade = 0; c.thief = false
        world.people.append(c); report.visitors += 1; note(visit: c)
        c.visit()
        return c
    }

    // ------------------------------------------------------------------ the school class
    private func schoolClass() {
        let n = level < 14 ? 4 : level < 40 ? 5 : 6
        let t = guest(.teacher, Cast.teacher(), .office)
        t.script.clear()
        var before: Person = t
        for _ in 0..<n { let k = Pupil(self, at: t.pos); k.teacher = t; k.leader = before; k.fade = 0; before = k; world.people.append(k); t.pupils.append(k) }
        t.guide()
        show("A school class! Watch the floor."); world.sound(.cheer)
    }
    func classLeft(_ t: Customer) {
        for k in t.pupils { k.goHome() }
        t.pupils = []
        if world.decals.contains(where: { $0.kind != 6 }) { mess = 45; show("What a mess! Clean it up quickly for a bonus.") }
        capture("class", 4.1, t.pos, "\(level < 14 ? "Four" : "Five or six") children, two hundred questions, one tired teacher.", "CAN I TOUCH THIS?")
    }
    // ------------------------------------------------------------------ the lost child
    func comfort(_ id: Int) {
        guard let k = world.people.first(where: { $0.id == id }) as? Pupil, k.lost, !k.found else { return finish() }
        walk(to: k, by: john)
        john.script.call { [unowned self] in
            guard !k.found, !k.gone else { return }
            k.found = true; k.script.clear(); k.set(.idle); k.look(at: john.pos); k.say(.happy, 1.6)
            john.play(.talk); world.sound(.good)
            john.script.call { k.leader = self.john }
            reward(john, xp: 8, at: k.pos)
            show("They hold John's hand. The parents can't be far.")
            parents(of: k, kind: true)
        }
        finish()
    }
    private func parents(of k: Pupil, kind: Bool) {
        k.found = true
        let c = Customer(self, .office, at: exits[2])
        c.role = .family; c.fade = 0; c.topSpeed *= 1.5
        world.people.append(c); report.visitors += 1
        c.script.wait(kind ? 3 : 0.2)
        c.script.call { c.go(232, 250) }
        c.script.call { [unowned self] in
            c.say(.love, 2.2); k.leader = nil; k.script.clear(); k.go(world.scene.open(near: c.pos + V2(-14, 0)).x, c.pos.y); world.sound(.cheer)
            c.hold(.cheer, 1.2)
            c.script.call { [unowned self] in
                k.leader = c; c.score = kind ? 10 : 6
                if kind { for _ in 0..<6 { world.dropCoin(coinValue, from: V3(c.pos.x, c.pos.y, 30), toward: V2(-1, 0)) }; capture("lost", 4.2, c.pos, "Lost for five minutes. Found at John's.", "MAMA!") }
                c.kid = k; c.leave()
            }
        }
    }
    // ------------------------------------------------------------------ accidents
    private func collapse() {
        let ready = openBays.filter { !working($0) && comicsAt($0).count > 5 }
        guard let b = call({ $0.kind.map { ready.contains($0.bay) } ?? false })?.kind?.bay ?? ready.randomElement() else { return }
        let have = comicsAt(b), c = world.scene.bay(b), p = V2(c.x + 32, c.y)
        for k in have { world.scene.setComic(b, k, false); s.shelves[b][k] = false }
        let t = Thing(.pile(have.count + 4), p, yaw: 180); world.things.append(t)
        trouble.append(Trouble(id: world.nextID(), kind: .pile, p: p, bay: b, thing: t, comics: have))
        world.sound(.crash); world.shake = 0.34; haptic(false)
        world.spark(V3(p.x, p.y, 10), 40, [0xcf3f33, 0x2468b4, 0xeab32f, 0x1f9c93, 0xffffff], up: 110, out: 60, paper: true)
        world.spark(V3(p.x, p.y, 3), 14, [0xefe6d6, 0xd8cbb8], up: 24, out: 40, size: 2.2)
        for q in world.people where q !== john && simd_distance(q.pos, p) < 80 { q.say(.jam, 1.4, alert: true) }
        capture("shelf", 4.4, p, "One screw. It was one single screw.", "CRASH!")
        show("Part of the shelf fell down! Tap it.")
    }
    private func leak() {
        let e = world.scene.layout.edge
        var q = V2(120, 150)
        let far = call { $0 != .door }.flatMap(room(at:))
        for i in 0..<30 { let a = i < 12 && far != nil ? far! + V2(.random(in: -18...18), .random(in: -18...18)) : V2(.random(in: 70...e - 24), .random(in: 60...196)); if world.scene.isFree(at: a), world.scene.isFree(at: a + V2(-14, 0)), !(queueSpots + readSpots.map { V2($0.x, $0.y) }).contains(where: { simd_distance($0, a) < 20 }) { q = a; break } }
        trouble.append(Trouble(id: world.nextID(), kind: .leak, p: q))
        world.addDirt(at: q, 6); world.sound(.pop)
        show("It drips from the ceiling. Tap the puddle.")
    }
    private func blowFuse() {
        trouble.append(Trouble(id: world.nextID(), kind: .fuse, p: V2(158, 16)))
        dark = true; world.dim = true; world.sound(.zap); haptic(false)
        for r in bots.values { r.way = nil }
        for q in world.people where q !== john { q.say(.jam, 1.4) }
        furnish()
        show("The lights are out! Tap the fuse next to the back room.")
    }
    func fix(_ id: Int, by p: Person) {
        guard let q = trouble.first(where: { $0.id == id }) else { return over(p) }
        let to = q.kind == .fuse ? V2(158, 18) : world.scene.open(near: q.p + V2(q.kind == .pile ? 24 : 17, 0))
        p.go(to.x, to.y); p.face(at: q.kind == .fuse ? V2(158, 0) : q.p)
        tinkering(p, at: V3(q.p.x, q.kind == .fuse ? 4 : q.p.y, q.kind == .fuse ? 36 : 10)) { [unowned self] in
            guard let i = trouble.firstIndex(where: { $0.id == id }) else { return }
            let q = trouble.remove(at: i)
            undo(q)
            reward(p, xp: 8, at: q.p)
            if q.kind == .fuse { for c in world.people where c !== p && !(c is Pupil) && !c.moving && !c.seated && c.act == c.stand { c.set(.cheer) }; world.sound(.cheer); capture("fuse", 3.8, john.pos, "For a moment the store was only voices.", "LET THERE BE LIGHT") }
        }
        over(p)
    }
    private func undo(_ q: Trouble) {
        world.things.removeAll { $0 === q.thing }
        switch q.kind {
        case .pile:
            for k in q.comics { world.scene.setComic(q.bay, k, true); s.shelves[q.bay][k] = true }
            world.spark(V3(world.scene.bay(q.bay).x + 20, q.p.y, 46), 14, [0xffffff, 0xffe07a], up: 40, out: 26, size: 1.4)
        case .leak:
            world.decals.removeAll { $0.kind == 6 }
            world.things.append(Thing(.bucket, q.p))
        case .fuse: dark = false; world.dim = false; furnish()
        }
    }
    /// Drops keep falling, and the player hears it.
    func mend(_ dt: Float) {
        for i in trouble.indices where trouble[i].kind == .leak {
            trouble[i].drip -= dt
            if trouble[i].drip < 0 { trouble[i].drip = 0.5; let p = trouble[i].p; world.sparks.append(Spark(p: V3(p.x, p.y, 84), v: V3(0, 0, -20), color: V3(0.55, 0.78, 0.92), size: 2, life: 0.62)); world.spark(V3(p.x, p.y, 1), 2, [0x9ccfe8, 0xe6f6ff], up: 26, out: 14, size: 1.1) }
        }
        for case let k as Pupil in world.people where k.lost && !k.found && k.wait > 42 { parents(of: k, kind: false) }
        if boost > 0 { boost -= dt; if boost <= 0 { gearUp() } }
    }
    /// Overnight everything is as it was.
    func clearTrouble() {
        for q in trouble { undo(q) }
        trouble = []; dark = false; world.dim = false
        world.decals.removeAll { $0.kind == 6 }
        world.things.removeAll { if case .bucket = $0.kind { return true }; return false }
    }

    // ------------------------------------------------------------------ the slow watch
    /// How much time passes for everybody but John.
    func slowly(_ dt: Float) -> Float {
        guard slow > 0 || slowRest > 0 || slowLeft > 0 || slowWait > 0 else { return dt }
        let k: Float = slow > 0 ? 0.32 : 1
        for p in world.people { p.rate = p === john || p is Worker ? 1 : k }
        if slow > 0 { slow = max(0, slow - dt); if slow == 0 { world.sound(.close); for p in world.people { p.rate = 1 } } } else if phase == .open { slowRest = max(0, slowRest - dt) }
        let a = Int(slow.rounded(.up)), b = Int(slowRest.rounded(.up))
        if a != slowLeft { slowLeft = a }; if b != slowWait { slowWait = b }
        return dt * k
    }
    func slowDown() {
        guard has(.watch) > 0, slow <= 0, slowRest <= 0, phase == .open else { return haptic(false) }
        slow = has(.watch) > 1 ? 14 : 8; slowRest = has(.watch) > 1 ? 50 : 90; slowLeft = Int(slow)
        world.sound(.slow); haptic(false)
        world.ring(john.pos, 90, V3(0.5, 0.94, 0.9)); world.ring(john.pos, 54, V3(1, 1, 1))
        john.say(.star, 1.2)
    }
}
