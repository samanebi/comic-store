import Foundation
import simd

/// Somebody who came to look at comics.
final class Customer: Person {
    enum Sort: Int, CaseIterable {
        case student, collector, skater, office, parent
        var look: Look { [Cast.student, Cast.collector, Cast.skater, Cast.office, Cast.office][rawValue] }
        /// seconds they wait before they give up
        var patience: Float { [46, 42, 26, 32, 44][rawValue] }
        var readTime: ClosedRange<Float> { [9...15, 6...9, 3...5, 3...4.5, 4...7][rawValue] }
        var buys: Float { [0.6, 0.8, 0.75, 0.9, 0.88][rawValue] }
        var basket: ClosedRange<Int> { [1...1, 1...3, 1...2, 1...2, 2...3][rawValue] }
        var asks: Float { [0.12, 0.10, 0.10, 0.55, 0.30][rawValue] }
        var name: String { ["The student", "The collector", "The skater", "The office worker", "The parent"][rawValue] }
    }
    let sort: Sort
    unowned let game: Game
    var bay = -1, lastBay = -1, slot = -1, kind = Kind.hero
    var bill = 0, count = 0
    var item: Thing?
    var served = 0, ready = false, since: Float?
    var asking: Float?, question: Question?, attended = false
    var rude: Float?, confronted = false
    var score: Float = 5, done = false, bought = false
    var kid: Person?
    /// The first two customers show how the store works: they know what they want and have all the time in the world.
    var part = 0
    private var tries = 0, seat = -1
    var maxWait: Float { sort.patience * game.patienceFactor * (part == 0 ? 1 : game.s.lesson < .shop ? 50 : 3) }

    init(_ g: Game, _ s: Sort, at p: V2) {
        game = g; sort = s
        let twin = g.world.people.contains { ($0 as? Customer)?.sort == s }
        super.init(g.world, look: Cast.random(s.look, wild: twin || s == .parent || Float.random(in: 0..<1) < 0.55), at: p, yaw: 180, speed: Float.random(in: 45...52) * g.tempo)
    }
    override var patience: Float? {
        if let a = asking, !attended { let v = 1 - (world.time - a) / (maxWait * 0.8); return v < 0.6 ? v : nil }
        guard let w = since, served == 0 else { return nil }
        let v = 1 - (world.time - w) / maxWait
        return v < 0.55 ? v : nil
    }

    // ------------------------------------------------------------------ the visit
    func visit() { tries = 0; browse() }

    private func browse() {
        script.call { [unowned self] in
            let open = game.openBays, work = game.workBay
            let busy = Set(world.people.compactMap { ($0 as? Customer).flatMap { $0 === self ? nil : $0.bay } })
            var opts = open.filter { !busy.contains($0) && $0 != work && $0 != lastBay }
            if opts.isEmpty { opts = open.filter { $0 != work && $0 != lastBay } }
            if opts.isEmpty { opts = open }
            // they want what is in fashion
            let sum = opts.reduce(Float(0)) { $0 + game.s.hype[Kind.at(bay: $1).rawValue] }
            var r = Float.random(in: 0..<max(0.01, sum))
            if part > 0 { opts = [2] }
            bay = opts.last!
            for b in opts { r -= game.s.hype[Kind.at(bay: b).rawValue]; if r < 0 { bay = b; break } }
            lastBay = bay; kind = Kind.at(bay: bay)
            let mine = bay, away = { [unowned self] in mine == game.workBay }
            go(32, Spot.bayY[mine] - 1, 180, drop: away)
            script.call { [unowned self] in
                if away() { step(aside: mine); return }
                face(180)
                script.call { [unowned self] in set(.browse) }
                var t = part > 0 ? 0.9 : Float.random(in: 2.2...4.2) / game.tempo
                script.add { dt in t -= dt; return t <= 0 || away() }
                script.call { [unowned self] in
                    set(.idle)
                    if away() { step(aside: mine) } else if part > 0 { part == 2 && tries == 0 ? ask() : grab() } else if game.level >= 21, rude == nil, !confronted, Float.random(in: 0..<1) < 0.09 { beRude() } else if tries == 0, Float.random(in: 0..<1) < sort.asks { ask() } else { grab() }
                }
            }
        }
    }
    /// John needs this part of the shelf: make room, then try again.
    private func step(aside b: Int) {
        bay = -1
        let y = Spot.bayY[b] - 1
        go(68, y + (b < 2 ? 30 : -34), 180)
        script.wait(Float.random(in: 0.6...1.4))
        browse()
    }
    private func grab() {
        let have = game.comicsAt(bay)
        guard !have.isEmpty else {
            say(.none, 2)
            world.sound(.bad)
            score -= tries == 0 ? 2.4 : 1.4
            game.emptyShelf(self)
            tries += 1
            if tries > 1 || game.openBays.count < 2 || Float.random(in: 0..<1) < 0.4 {
                go(62, Spot.bayY[bay] - 1); face(45); play(.shrug)
                script.call { [unowned self] in bay = -1; leave() }
            } else { script.wait(0.5); browse() }
            return
        }
        slot = have.first { $0 > 3 && $0 < 12 } ?? have[0]
        score += 1.4
        play(.take, on: [(0.44, { [unowned self] in game.takeComic(bay, slot); fig.held = .comic; count = 1 })])
        script.call { [unowned self] in stand = .comicIdle; read() }
    }
    private func read() {
        let from = bay
        if part > 0 { script.call { [unowned self] in bay = -1; queue() }; return }          // no time to read
        if let c = game.freeChair(), sort != .office, Float.random(in: 0..<1) < 0.8 {
            seat = c; game.chairs[c] = id
            let p = game.chairAt(c)
            go(p.x, p.y + 19, 90)
            script.call { [unowned self] in bay = -1 }
            face(90)
            script.call { [unowned self] in seated = true; fig.held = .book; set(.sitRead) }
            slide(to: p, 0.5)
            script.wait(Float.random(in: sort.readTime) * 1.3)
            script.call { [unowned self] in score += 1.6; fig.held = .comic; set(.comicIdle) }
            slide(to: p + V2(0, 19), 0.5)
            script.call { [unowned self] in seated = false; game.chairs[c] = nil; seat = -1 }
        } else {
            let k = game.takeSpot(self), p = Game.readSpots[k]
            go(p.x, p.y, p.z)
            script.call { [unowned self] in bay = -1 }
            face(p.z)
            script.call { [unowned self] in fig.held = .book; set(.read) }
            script.wait(Float.random(in: sort.readTime) / game.tempo)
            script.call { [unowned self] in score += 0.3; fig.held = .comic; set(.comicIdle); game.leaveSpot(self) }
        }
        script.call { [unowned self] in
            game.wear(kind)
            let p = sort.buys * min(1.15, 0.6 + 0.4 * game.s.hype[kind.rawValue])
            if Float.random(in: 0..<1) < p { queue() } else { putBack(from) }
        }
    }
    private func putBack(_ b: Int) {
        say(.no, 1.5)
        var t: Float = 10
        script.add { [unowned self] dt in t -= dt; return t < 0 || game.workBay != b && !world.people.contains { $0 !== self && ($0 as? Customer)?.bay == b } }
        script.call { [unowned self] in bay = b }
        go(32, Spot.bayY[b] - 1, 180)
        face(180)
        script.call { [unowned self] in stand = .idle }
        play(.take, on: [(0.44, { [unowned self] in fig.held = .none; count = 0; game.returnComic(b, slot) })], backwards: true)
        script.call { [unowned self] in bay = -1; bargain() }
    }
    /// Maybe something cheap from the bin on the way out.
    private func bargain() {
        guard game.owns(.bin), game.s.worn > 0, Float.random(in: 0..<1) < 0.55 else { return leave() }
        go(168, 264, 90); face(90)
        hold(.browse, 1.8)
        script.call { [unowned self] in
            guard game.s.worn > 0 else { return leave() }
            game.sellWorn(); bill = 4; count = 1; score += 0.8
            fig.held = .comic; stand = .comicIdle; set(.comicIdle)
            queue(cheap: true)
        }
    }
    private func queue(cheap: Bool = false) {
        if !cheap {
            let more = part > 0 ? 2 : Int.random(in: sort.basket)
            bill = kind.price
            for _ in 1..<max(2, more + 1) where count < more { if let k = game.takeAny(kind) { bill += k.price; count += 1 } else { break } }
        }
        say(.buy, 1.5)
        game.line.append(self)
        var at = -1
        func advance() {
            script.call { [unowned self] in
                let i = min(game.line.firstIndex { $0 === self } ?? 0, Game.queueSpots.count - 1)
                if i != at { at = i; ready = false; let q = Game.queueSpots[i]; go(q.x, q.y, 180) }
                script.call { [unowned self] in
                    if since == nil, !moving { since = world.time }
                    ready = i == 0
                    let place = i
                    script.until { [unowned self] in
                        served > 0 || min(game.line.firstIndex { $0 === self } ?? 0, Game.queueSpots.count - 1) != place || world.time - (since ?? world.time) > maxWait
                    }
                    script.call { [unowned self] in
                        if served > 0 { pay() } else if world.time - (since ?? world.time) > maxWait { giveUp() } else {
                            if world.time - (since ?? 0) > maxWait * 0.6 { say(.angry, 1.4, alert: true) }
                            advance()
                        }
                    }
                }
            }
        }
        advance()
    }
    private func pay() {
        stand = .idle
        play(.pay, on: [(0.44, { [unowned self] in
            fig.held = .none
            let t = Thing(.comic(fig.look.cover), V2(70, 270), z: 27)
            item = t; world.things.append(t); served = 2
        })])
        script.until { [unowned self] in served == 3 }
        script.call { [unowned self] in bubble = nil; fig.held = .bag; bought = true }
        script.wait(0.3)
        script.call { [unowned self] in game.line.removeAll { $0 === self }; leave() }
    }
    private func giveUp() {
        game.line.removeAll { $0 === self }
        ready = false; score -= 4.5
        say(.angry, 2.6, alert: true); world.sound(.angry)
        game.gaveUp(self)
        stand = .idle
        play(.angry); hold(.angry, 1.3)
        script.call { [unowned self] in fig.held = .none; game.returnToStock(kind, count) }
        leave()
    }
    func leave() {
        script.call { [unowned self] in
            asking = nil; bay = -1; game.leaveSpot(self)
            if seat >= 0 { game.chairs[seat] = nil; seat = -1 }
            stand = .idle
        }
        if part == 0, Float.random(in: 0..<1) < 0.26 { script.call { [unowned self] in game.dropDirt(near: pos) } }
        script.call { [unowned self] in leaving = true }
        let e = part > 0 ? Game.exits[2] : Game.exits.randomElement()!
        go(e.x, e.y)
        script.call { [unowned self] in finish(); gone = true; kid?.gone = true }
    }
    private var leaving = false
    override func update(_ dt: Float) {
        super.update(dt)
        if leaving, pos.x > 262 { finish() }          // the judgement falls at the door
    }
    private func finish() {
        guard !done else { return }
        done = true
        if let w = since { score -= 2.2 * clamp((world.time - w) / maxWait) * (served > 0 ? 0.6 : 0) }
        game.scored(self)
    }

    // ------------------------------------------------------------------ a question for John
    private func ask() {
        go(74, Spot.bayY[bay] + 4, 45)
        script.call { [unowned self] in
            bay = -1; asking = world.time; attended = false
            question = part == 2 ? Question.first(for: id) : Question.make(for: id, kinds: game.openKinds, specs: game.has(.specs) > 0)
            world.sound(.pop)
            var next: Float = 0
            script.add { [unowned self] dt in
                bubble = Bubble(icon: .ask, until: world.time + 0.3, born: bubble?.icon == .ask ? bubble!.born : world.time)
                next -= dt
                if next <= 0, !attended { next = Float.random(in: 3.5...6); set(.ask) }
                if attended && act == .ask { set(.idle) }
                return question == nil || (!attended && world.time - (asking ?? 0) > maxWait * 0.8)
            }
            script.call { [unowned self] in
                if question != nil {                                   // nobody came
                    question = nil; asking = nil; score -= 2
                    say(.angry, 2, alert: true); world.sound(.bad)
                    game.jobs.removeAll { $0 == .answer(id) }
                    play(.shrug); browse(); tries = 1
                }
            }
        }
    }
    /// John recommended something. grade: 2 perfect, 1 half right, 0 wrong
    func answered(_ c: Comic, _ grade: Int) {
        question = nil; asking = nil; attended = false
        script.clear(); set(.idle)
        script.wait(0.9)
        script.call { [unowned self] in
            score += [-1.2, 0.8, 2.8][grade]
            say([.none, .soso, .love][grade], 2)
            world.sound(grade == 2 ? .good : grade == 1 ? .pop : .bad)
            if grade == 2 { world.spark(V3(pos.x, pos.y, 58), 12, [0xcf3f33, 0xe58aa0, 0xffd84a], up: 40, out: 22) }
            tries = 1
            if grade == 0 { play(.shrug); if Bool.random() { leave() } else { browse() } } else {
                kind = c.kind; bay = c.kind.bay; lastBay = bay
                let b = bay
                go(32, Spot.bayY[b] - 1, 180, drop: { [unowned self] in b == game.workBay })
                script.call { [unowned self] in if b == game.workBay { step(aside: b) } else { face(180); script.call { [unowned self] in grab() } } }
            }
        }
    }

    // ------------------------------------------------------------------ bad manners
    private func beRude() {
        go(84, 170 + Float.random(in: -30...30), 45)
        script.call { [unowned self] in
            bay = -1; rude = world.time
            set(.angry)
            var next: Float = 0
            script.add { [unowned self] dt in
                bubble = Bubble(icon: .rude, until: world.time + 0.3, born: bubble?.icon == .rude ? bubble!.born : world.time, alert: true)
                next -= dt
                if next < 0 { next = 3; world.sound(.angry); for q in world.people { if let c = q as? Customer, c !== self, simd_distance(c.pos, pos) < 110 { c.score -= 0.5 } } }
                return rude == nil || (!confronted && world.time - (rude ?? 0) > 26)
            }
            script.call { [unowned self] in if rude != nil { rude = nil; confronted = true; bubble = nil; set(.idle); score = min(score, 3); leave() } }
        }
    }
    func warned() -> Bool {
        let calm = Float.random(in: 0..<1) < 0.68
        rude = nil; bubble = nil
        script.clear(); set(.idle)
        script.wait(0.8)
        if calm { script.call { [unowned self] in say(.sorry, 2) }; script.wait(0.8); browse() } else { script.call { [unowned self] in confronted = false; beRude() } }
        return calm
    }
    func thrownOut() {
        rude = nil; bubble = nil; score = 1
        script.clear(); set(.idle)
        say(.angry, 2, alert: true)
        script.wait(0.7)
        topSpeed *= 1.3
        leave()
    }
}
