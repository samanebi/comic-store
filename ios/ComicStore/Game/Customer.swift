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
        /// how often they look at the figures first
        var collects: Float { [0.05, 0.24, 0.12, 0.08, 0.14][rawValue] }
        var asks: Float { [0.12, 0.10, 0.10, 0.55, 0.30][rawValue] }
        var name: String { ["The student", "The collector", "The skater", "The office worker", "The parent"][rawValue] }
    }
    let sort: Sort
    unowned let game: Game
    var bay = -1, lastBay = -1, slot = -1, kind = Kind.hero
    var bill = 0, count = 0
    private var extra = 0                      // what the comic from the middle shelf costs
    var item: Thing?
    var served = 0, ready = false, since: Float?
    var asking: Float?, question: Question?, attended = false
    var rude: Float?, confronted = false
    /// They want John to find a comic, or bring one back.
    var need: Need?, needed: Float?, lookFor = false, careless = false, brought = false
    var score: Float = 5, done = false, bought = false
    var kid: Person?
    // what the director knows about them, and what it wants them to do next
    var fate: Director.Fate?, helped: Int?, missed = false
    let cameIn: Float
    /// An action figure they want to buy.
    var toy: Int?
    // chapter 4: some want to leave without paying, others only look as if. John has to watch what they do.
    enum Sign: Int { case looks, took, stash, phone, till, door
        var words: String { ["They look over their shoulder all the time.", "They took a comic. It is in their hand.", "A comic went into their bag.", "Something went into their bag. The comic is still in their hand.", "They want to go to the checkout.", "They walk to the door and did not pay."][rawValue] }
    }
    var thief = false, nervous = false, regrets = false
    enum Wish { case shout, figure }
    var wish: Wish?                            // only set by the tester menu
    private(set) var signs: [Sign] = [], heard = 0, loot = 0, lootWorth = 0
    private var lootKind = Kind.hero, lootToy = false, lastEyes: Float = -9, jams = 0, squeezes = 0
    /// Something new to see that John has not asked about yet.
    var suspicious: Bool { signs.count > heard && !settled && !done && !halted && rude == nil && asking == nil && need == nil }
    var guilty: Bool { loot > 0 }
    /// Some come for a special reason.
    enum Role { case guest, rich, teacher, critic, alien, film, star, seller, family, returner }
    var role = Role.guest, desk = 0, tea = false, feels: Icon?, appetite = 6, toured = false
    var pupils: [Pupil] = [], busyWithClass = false, gathered = false          // the school class
    var offers = false, fake = false, asks = 0                                 // an old comic from the attic
    private var rare = false, figures = 0
    private(set) var settled = false                                           // somebody looked into the bag already
    /// The first two customers show how the store works: they know what they want and have all the time in the world.
    var part = 0
    private var tries = 0, seat = -1
    var maxWait: Float { sort.patience * game.patienceFactor * (role == .guest ? 1 : 1.7) * (part == 0 ? 1 : game.s.lesson < .shop ? 50 : 3) * (fate == .buy ? 1.15 : fate == .leave || fate == .angry ? 0.9 : 1) }

    init(_ g: Game, _ s: Sort, at p: V2) {
        game = g; sort = s; cameIn = g.world.time
        let twin = g.world.people.contains { ($0 as? Customer)?.sort == s }
        super.init(g.world, look: Cast.random(s.look, wild: twin || s == .parent || Float.random(in: 0..<1) < 0.55), at: p, yaw: 180, speed: Float.random(in: 45...52) * g.tempo)
    }
    override var patience: Float? {
        if let a = asking ?? needed, !attended { let v = 1 - (world.time - a) / (maxWait * 0.8); return v < 0.6 ? v : nil }
        guard let w = since, served == 0 else { return nil }
        let v = 1 - (world.time - w) / maxWait
        return v < 0.55 ? v : nil
    }

    // ------------------------------------------------------------------ the visit
    func visit() {
        tries = 0
        if let f = feels { script.wait(2.5); script.call { [unowned self] in say(f, 2.2); score -= 0.5 } }
        switch role {
        case .teacher, .family: return
        case .film: return film()
        case .star: return sign()
        case .seller: return sell()
        case .returner: return bringBack()
        default: if regrets { apologize() } else { browse() }
        }
    }
    /// Back after a few days, with something to say.
    private func apologize() {
        script.call { [unowned self] in let p = game.queueSpots[1]; go(p.x, p.y, 180) }
        script.call { [unowned self] in set(.ask); say(.sorry, 2.6); world.sound(.good); score += 3; game.capture("sorry", 4.2, pos, "\(sort.name) came back to say sorry.", "NO HARD FEELINGS") }
        script.wait(2.4)
        script.call { [unowned self] in set(.idle) }
        browse()
    }

    private func browse() {
        script.call { [unowned self] in
            let open = game.openBays
            let busy = Set(world.people.compactMap { ($0 as? Customer).flatMap { $0 === self ? nil : $0.bay } })
            var opts = open.filter { !busy.contains($0) && !game.working($0) && $0 != lastBay }
            if opts.isEmpty { opts = open.filter { !game.working($0) && $0 != lastBay } }
            if opts.isEmpty { opts = open }
            // they want what is in fashion
            let sum = opts.reduce(Float(0)) { $0 + game.s.hype[Kind.at(bay: $1).rawValue] }
            var r = Float.random(in: 0..<max(0.01, sum))
            if part > 0 { opts = [2] }
            bay = opts.last!
            for b in opts { r -= game.s.hype[Kind.at(bay: b).rawValue]; if r < 0 { bay = b; break } }
            lastBay = bay; kind = Kind.at(bay: bay)
            let mine = bay, away = { [unowned self] in game.working(mine) }
            let front = game.bayFront(mine)
            go(front.x, front.y, 180, drop: away)
            script.call { [unowned self] in
                if away() { step(aside: mine); return }
                face(180)
                script.call { [unowned self] in set(.browse) }
                var t = part > 0 ? 0.9 : Float.random(in: 2.2...4.2) / game.tempo
                script.add { dt in t -= dt; return t <= 0 || away() }
                script.call { [unowned self] in
                    set(.idle)
                    if away() { step(aside: mine) } else if let w = wish { wish = nil; w == .shout ? beRude() : game.owns(.figures) ? admire() : grab() } else if regrets { grab() } else if thief || nervous, signs.isEmpty { sneak() } else if role != .guest { tries == 0 && role != .critic ? ask() : grab() } else if part > 0 { part == 2 && tries == 0 ? ask() : grab() } else if tries == 0, count == 0, helped == nil, lookFor || game.chance(.find) { seek() } else if game.directed, let fate { follow(fate) } else if game.level >= 21, rude == nil, !confronted, Float.random(in: 0..<1) < 0.09 { beRude() } else if tries == 0, Float.random(in: 0..<1) < sort.asks { ask() } else if tries == 0, game.owns(.figures), Float.random(in: 0..<1) < (game.leastDoing == .figures ? 0.4 : 0) + sort.collects * (0.8 + 0.2 * Float(game.stars(.figures)) + 0.12 * Float(game.stars(.figureRoom))) { admire() } else { grab() }
                }
            }
        }
    }
    /// In front of the shelf, the director says what happens.
    private func follow(_ f: Director.Fate) {
        switch f {
        case .ask where tries == 0: ask()
        case .angry where game.level >= 21 && !confronted: beRude()
        case .angry, .leave: say(f == .angry ? .angry : .soso, 1.6); if f == .angry { score -= 1 }; play(.shrug); script.call { [unowned self] in bay = -1; leave() }
        default: if tries == 0, game.owns(.figures), Float.random(in: 0..<1) < (game.leastDoing == .figures ? 0.4 : 0) + sort.collects * (0.8 + 0.2 * Float(game.stars(.figures)) + 0.12 * Float(game.stars(.figureRoom))) { admire() } else { grab() }
        }
    }
    /// John needs this part of the shelf: make room, then try again.
    private func step(aside b: Int) {
        bay = -1
        let f = game.bayFront(b)
        go(f.x + 36, f.y + (b < 2 ? 30 : -34), 180)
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
                let f = game.bayFront(bay); go(f.x + 30, f.y); face(45); play(.shrug)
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
        if let c = game.freeChair(), game.leastDoing == .sit || (sort != .office && Float.random(in: 0..<1) < 0.8) {
            seat = c; game.chairs[c] = id
            let p = game.chairAt(c)
            go(p.x, p.y + 19, 90)
            script.call { [unowned self] in bay = -1 }
            face(90)
            script.call { [unowned self] in seated = true; fig.held = .book; set(.sitRead); game.does(.sit) }
            slide(to: p, 0.5)
            script.wait(Float.random(in: sort.readTime) * 1.3)
            script.call { [unowned self] in score += 1.6; fig.held = .comic; set(.comicIdle) }
            slide(to: p + V2(0, 19), 0.5)
            script.call { [unowned self] in seated = false; game.chairs[c] = nil; seat = -1 }
        } else {
            let k = game.takeSpot(self), p = game.readSpots[k]
            go(p.x, p.y, p.z)
            script.call { [unowned self] in bay = -1 }
            face(p.z)
            script.call { [unowned self] in fig.held = .book; set(.read) }
            script.wait(Float.random(in: sort.readTime) / game.tempo)
            script.call { [unowned self] in score += 0.3; fig.held = .comic; set(.comicIdle); game.leaveSpot(self) }
        }
        script.call { [unowned self] in
            game.wear(kind)
            let p = role != .guest ? 2 : sort.buys * min(1.15, 0.6 + 0.4 * game.s.hype[kind.rawValue])
            let buys = game.directed && fate != nil ? fate == .buy || fate == .ask : Float.random(in: 0..<1) < p
            let drops = role == .guest && part == 0 && (careless || game.chance(.lying)); careless = false
            if drops, let q = game.call().flatMap(game.room(at:)) { go(q.x, q.y) }          // they walk around with it, to where John has not been
            script.call { [unowned self] in decided(buys, drops, from) }
        }
    }
    private func decided(_ buys: Bool, _ drops: Bool, _ from: Int) {
        if buys { if drops, let k = game.takeAny(kind), !game.leaveLying(k, near: pos) { game.returnToStock(k, 1) }; oneMore() } else if drops { layDown(from) } else { putBack(from) }          // they read two and buy one
    }
    /// On the way to the checkout they pass the middle shelf.
    private func oneMore() { detour(buyer: true) { [unowned self] in island() } }
    /// A coffee, a game, a look into the mirror.
    private func detour(buyer: Bool, _ then: @escaping () -> Void) {
        guard part == 0, !toured, !thief, !nervous, role == .guest || role == .critic, let p = game.attraction(for: self), buyer || p != .glass, let f = game.fronts[p],
              !world.people.contains(where: { $0 !== self && simd_distance($0.pos, V2(f.x, f.y)) < 13 }) else { return then() }
        toured = true
        go(f.x, f.y, f.z); face(f.z)
        if let d = Doing.allCases.first(where: { $0.piece == p }) { script.call { [unowned self] in game.does(d) } }
        switch p {
        case .mirror: play(.cheer); script.call { [unowned self] in score += 0.8; say(.happy, 1.4) }
        case .coffee:
            script.wait(0.9)
            script.call { [unowned self] in
                let n = 3 + game.stars(.coffee); game.s.cash += n; game.report.sales += n; score += 1; tea = true
                world.float(V3(pos.x, pos.y, 78), "+$\(n)", 0xffe07a); world.sound(.coin); say(.cup, 1.6)
                if Float.random(in: 0..<1) < 0.1 { game.dropDirt(near: pos, 0) }
            }
        case .arcade: hold(.tinker, .random(in: 3...6)); script.call { [unowned self] in game.tokens = min(game.tokenRoom, game.tokens + 2 + game.stars(.arcade)); score += 1; say([.happy, .angry, .love].randomElement()!, 1.4); world.sound(.chime(2)) }
        case .glass:
            hold(.browse, 2.4)
            script.call { [unowned self] in if game.s.rare > 0, Float.random(in: 0..<1) < 0.6 { game.s.rare -= 1; rare = true; extra += game.rarePrice; score += 1.6; say(.love, 2); world.sound(.gift) } else { say(.soso, 1.2) } }
        default: break
        }
        script.call { then() }
    }
    private func island() {
        guard game.owns(.island), !game.s.island.isEmpty, Float.random(in: 0..<1) < 0.34 + 0.08 * Float(game.stars(.island)) + 0.07 * Float(game.islands.count - 1) else { return queue() }
        let q = game.besideIsland()
        go(q.x, q.y, q.z); face(q.z)
        script.wait(Float.random(in: 0.8...1.8))
        play(.take, on: [(0.44, { [unowned self] in if let k = game.takeFromIsland() { extra += k.price; score += 0.5; say(.love, 1.2) } })])
        script.call { [unowned self] in queue() }
    }
    private func putBack(_ b: Int) {
        say(.no, 1.5)
        var t: Float = 10
        script.add { [unowned self] dt in t -= dt; return t < 0 || !game.working(b) && !world.people.contains { $0 !== self && ($0 as? Customer)?.bay == b } }
        script.call { [unowned self] in bay = b }
        let f = game.bayFront(b)
        go(f.x, f.y, 180)
        face(180)
        script.call { [unowned self] in stand = .idle }
        play(.take, on: [(0.44, { [unowned self] in fig.held = .none; count = 0; game.returnComic(b, slot) })], backwards: true)
        script.call { [unowned self] in bay = -1; detour(buyer: false) { [unowned self] in bargain() } }
    }
    /// Too lazy for the way back to the shelf.
    private func layDown(_ b: Int) {
        say(.no, 1.5)
        play(.stockLow, on: [(0.5, { [unowned self] in
            fig.held = .none; count = 0
            if !game.leaveLying(kind, near: pos, cover: fig.look.cover) { game.returnToStock(kind, 1) }
        })], rate: 1.2)
        script.call { [unowned self] in stand = .idle; set(.idle); bargain() }
    }
    /// Maybe something cheap from the bin on the way out.
    private func bargain() {
        guard game.owns(.bin), game.s.worn > 0, Float.random(in: 0..<1) < 0.55 else { return leave() }
        let q = V2(168, 264) + world.scene.layout[.bin]
        go(q.x, q.y, 90); face(90)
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
            let more = role == .rich ? appetite : role == .alien ? 3 : toy != nil ? 1 : part > 0 ? 2 : regrets ? 3 : Int.random(in: sort.basket) + (game.showToday != nil && Bool.random() ? 1 : 0)
            bill = toy != nil ? Plan.figurePrice : kind.price
            bill += extra; if extra > 0 { count += 1 }
            if nervous { signs.append(.till) }
            for _ in 1..<max(2, more + 1) where count < more + (extra > 0 ? 1 : 0) { if let k = game.takeAny(kind) { bill += k.price; count += 1 } else { break } }
        }
        if role == .rich, game.owns(.figures) { while figures < 2, game.takeFigure() { figures += 1; bill += Plan.figurePrice } }
        if !cheap, game.copies > 0, part == 0, Float.random(in: 0..<1) < 0.36 { game.copies -= 1; bill += 10 + 2 * game.stars(.print); count += 1 }          // John's own comic lies next to the checkout
        say(.buy, 1.5)
        desk = part > 0 ? 0 : game.bestDesk()
        game.lines[desk].append(self)
        let d = desk
        var at = -1
        func advance() {
            script.call { [unowned self] in
                let i = min(game.lines[d].firstIndex { $0 === self } ?? 0, game.spots(d).count - 1)
                if i != at { at = i; ready = false; let q = game.spots(d)[i]; go(q.x, q.y, d == 0 ? 180 : i == 0 ? 270 : 0) }
                script.call { [unowned self] in
                    if since == nil, !moving { since = world.time }
                    ready = i == 0
                    let place = i
                    script.until { [unowned self] in
                        served > 0 || min(game.lines[d].firstIndex { $0 === self } ?? 0, game.spots(d).count - 1) != place || world.time - (since ?? world.time) > maxWait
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
            guard served < 3 else { return }          // the cashier went home
            let t = Thing(toy.map { .figure($0) } ?? .comic(fig.look.cover), game.counter(desk).item, z: 27)
            item = t; world.things.append(t); served = 2
        })])
        script.until { [unowned self] in served == 3 }
        script.call { [unowned self] in bubble = nil; fig.held = .bag; bought = true }
        script.wait(0.3)
        script.call { [unowned self] in game.lines[desk].removeAll { $0 === self }; leave() }
    }
    private func giveUp() {
        game.lines[desk].removeAll { $0 === self }
        ready = false; score -= 4.5
        say(.angry, 2.6, alert: true); world.sound(.angry)
        game.gaveUp(self)
        stand = .idle
        play(.angry); hold(.angry, 1.3)
        script.call { [unowned self] in fig.held = .none; if rare { rare = false; game.s.rare += 1; count = max(0, count - 1) }; while figures > 0 { figures -= 1; game.returnFigure() }; if toy != nil { game.returnFigure(); toy = nil } else { game.returnToStock(kind, count) } }
        leave()
    }
    func leave() {
        if role == .teacher, !pupils.isEmpty, !gathered { gathered = true; return callClass() }
        script.call { [unowned self] in
            asking = nil; need = nil; needed = nil; bay = -1; game.leaveSpot(self)
            if seat >= 0 { game.chairs[seat] = nil; seat = -1 }
            stand = .idle
            if thief, loot > 0, !signs.contains(.door) { signs.append(.door) }
        }
        if part == 0, Float.random(in: 0..<1) < (kid != nil ? 0.5 : 0.24) { script.call { [unowned self] in kid != nil ? game.dropDirt(near: pos, .random(in: 3...5)) : game.dropDirt(near: pos) } }          // children always leave something
        script.call { [unowned self] in leaving = true }
        let e = part > 0 ? game.exits[2] : game.exits.randomElement()!
        go(e.x, e.y)
        script.call { [unowned self] in finish(); gone = true; kid?.gone = true }
    }
    private var leaving = false
    override func update(_ dt: Float) {
        super.update(dt)
        if rate < 1, rate > 0 { let lost = dt / rate - dt; since = since.map { $0 + lost }; asking = asking.map { $0 + lost }; needed = needed.map { $0 + lost } }          // nobody loses patience while time is slow
        if leaving, pos.x > 262 { finish() }          // the judgement falls at the door
        if halted, game.current != .confront(id) { if case .watch(let i)? = game.sheet, i == id {} else { halted = false } }          // John had something else to do
        if suspicious, bubble == nil, world.time - lastEyes > 3.2 { lastEyes = world.time; say(.eyes, 1.3) }
    }
    /// Once is fine, but nobody likes to do it all the time.
    override func squeeze() { if game.level >= Feature.space.level, part == 0, !done { squeezes += 1; if squeezes > 1, squeezes < 6 { score -= 0.35 } } }
    override func stuck() {
        guard game.level >= Feature.space.level, part == 0, jams < 4 else { return }
        jams += 1; score -= 0.9
        say(.jam, 1.5, alert: true); world.sound(.bad)
        game.jammed(self)
    }
    private func finish() {
        guard !done else { return }
        done = true
        if loot > 0 { return game.robbed(self) }
        if let w = since { score -= 2.2 * clamp((world.time - w) / maxWait) * (served > 0 ? 0.6 : 0) }
        game.scored(self)
    }

    // ------------------------------------------------------------------ a question for John
    private func ask() {
        let f = game.bayFront(bay)
        go(f.x + 42, f.y + 5, 45)
        script.call { [unowned self] in
            bay = -1; asking = world.time; attended = false; game.does(.ask)
            question = part == 2 ? Question.first(for: id) : Question.make(for: id, kinds: game.openKinds, specs: game.has(.specs) > 0)
            if role == .alien, let q = question { question = Question(who: id, answer: q.answer, options: q.options, text: "Bzzt. \(q.answer.theme.rawValue.uppercased()). \(q.answer.mood.rawValue.uppercased()). For my planet. Zzt.", hidden: q.hidden) }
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
                    game.today.ignored += 1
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
            score += [-1.2, 0.8, 2.8][grade]; appetite = [4, 8, 12][grade]
            say([.none, .soso, .love][grade], 2)
            world.sound(grade == 2 ? .good : grade == 1 ? .pop : .bad)
            if grade == 2 { world.spark(V3(pos.x, pos.y, 58), 12, [0xcf3f33, 0xe58aa0, 0xffd84a], up: 40, out: 22) }
            tries = 1
            if grade == 0 { play(.shrug); if Bool.random() { leave() } else { browse() } } else {
                kind = c.kind; bay = c.kind.bay; lastBay = bay
                let b = bay, f = game.bayFront(b)
                go(f.x, f.y, 180, drop: { [unowned self] in game.working(b) })
                script.call { [unowned self] in if game.working(b) { step(aside: b) } else { face(180); script.call { [unowned self] in grab() } } }
            }
        }
    }

    // ------------------------------------------------------------------ a comic they cannot find, or do not want any more
    /// They stand there with a balloon until somebody comes. `ignored`: nobody did.
    private func wait(for n: Need, _ icon: Icon, ignored: @escaping () -> Void) {
        script.call { [unowned self] in
            need = n; needed = world.time; attended = false; world.sound(.pop)
            game.hello(returning ? .back : .find)
            var next: Float = 0
            script.add { [unowned self] dt in
                if attended, !game.helps(id) { attended = false }          // John had something else to do
                if !attended { bubble = Bubble(icon: icon, until: world.time + 0.3, born: bubble?.icon == icon ? bubble!.born : world.time) }
                next -= dt
                if next <= 0, !attended, stand == .idle { next = .random(in: 3.5...6); set(.ask) }
                if attended, act == .ask { set(.idle) }
                return need == nil || (!attended && world.time - (needed ?? 0) > maxWait * 0.8)
            }
            script.call { [unowned self] in
                guard need != nil else { return }
                game.jobs.removeAll { $0 == .find(id) || $0 == .check(id) }
                need = nil; needed = nil; score -= 2; game.today.count("unhelped")
                say(.angry, 2, alert: true); world.sound(.bad)
                ignored()
            }
        }
    }
    private func seek() {
        lookFor = false
        let there = game.openKinds.filter { game.comicsAt($0.bay).count > 2 }
        guard let k = game.call({ $0.kind.map(there.contains) ?? false })?.kind ?? there.randomElement() else { return grab() }          // from the shelf John has not been at
        let x = Comic.all.filter { $0.kind == k }.randomElement()!
        play(.shrug)
        script.call { [unowned self] in let f = game.bayFront(bay); go(f.x + 42, f.y + 5, 45); script.call { [unowned self] in bay = -1 } }
        wait(for: .comic(x), .search) { [unowned self] in play(.shrug); tries = 1; if Bool.random() { leave() } else { browse() } }
    }
    /// John found it.
    func received(_ x: Comic) {
        need = nil; needed = nil; attended = false; brought = true; helped = 2; tries = 1
        script.clear()
        kind = x.kind; count = 1; score += 2.8; fig.look.cover = x.kind.color; fig.held = .comic; stand = .comicIdle; set(.comicIdle)
        say(.love, 2); world.sound(.good); world.spark(V3(pos.x, pos.y, 58), 10, [0xcf3f33, 0xe58aa0, 0xffd84a], up: 40, out: 22)
        script.wait(0.9)
        script.call { [unowned self] in oneMore() }
    }
    func soldOut() {
        need = nil; needed = nil; attended = false; tries = 1; score -= 1.2
        script.clear(); set(.idle)
        say(.soso, 1.8); script.wait(0.8); browse()
    }
    /// They come only for this, and keep away from the line.
    private func bringBack() {
        fig.held = .comic; stand = .comicIdle; set(.comicIdle)
        let r = Return.make(for: id, kinds: game.openKinds, level: game.level), busy = game.queueSpots + game.queueSpots2
        fig.look.cover = r.comic.kind.color
        let p = game.call().flatMap(game.room(at:)) ?? world.scene.open(near: V2(138, 200)) { a in !busy.contains { simd_distance($0, a) < 26 } }
        go(p.x, p.y, 45); face(45)
        wait(for: .back(r), .giveBack) { [unowned self] in leave() }
    }
    /// What John said about their comic.
    func returned(_ r: Return, refund: Bool) {
        let good = r.fault == nil
        need = nil; needed = nil; attended = false
        script.clear(); set(stand)
        score = refund ? 7.6 : good ? 0.5 : 4.6
        if refund { fig.held = .none; stand = .idle; set(.idle); say(.happy, 2) } else if good || Float.random(in: 0..<1) < 0.25 { say(.angry, 2.2, alert: true); if !good { score -= 1.6 } } else { say(.sorry, 2) }
        script.wait(1.1)
        script.call { [unowned self] in
            guard refund, good, Bool.random() else { return leave() }
            role = .guest; browse()                                    // and now something else
        }
    }

    // ------------------------------------------------------------------ bad manners
    private func beRude() {
        let p = world.scene.open(near: V2(84, 170 + Float.random(in: -30...30)))
        go(p.x, p.y, 45)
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
    func warned(sure: Bool = false) -> Bool {
        let calm = sure || Float.random(in: 0..<1) < 0.68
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

    // ------------------------------------------------------------------ action figures
    private func admire() {
        script.call { [unowned self] in bay = -1; let f = game.figurePlace(); go(f.x, f.y, f.z); face(f.z); hold(.browse, Float.random(in: 2...3.5)) }
        script.call { [unowned self] in
            game.does(.figures)
            guard game.takeFigure() else {
                say(.none, 2); score -= 1; world.sound(.bad)
                if tries == 0 { game.emptyShelf(self) }
                tries = 1; script.wait(0.6); return browse()
            }
            game.returnFigure()
            play(.take, on: [(0.44, { [unowned self] in if game.takeFigure() { toy = Int.random(in: 0..<Toy.count); fig.held = .toy(toy!); count = 1; score += 2.2; say(.love, 1.6) } })])
            script.call { [unowned self] in if toy != nil { stand = .comicIdle; set(.comicIdle); queue() } else { browse() } }
        }
    }

    // ------------------------------------------------------------------ is this one a thief?
    /// Both look around first. Then the comic goes into the bag, or it does not.
    private func sneak() {
        let b = bay
        func peek() {
            play(.lookAround)
        }
        script.call { [unowned self] in signs = [.looks]; lastEyes = world.time; say(.eyes, 1.9) }
        peek()
        script.call { [unowned self] in
            let have = game.comicsAt(b)
            guard have.count > 2 else { thief = false; nervous = false; heard = signs.count; return grab() }          // nothing worth the trouble
            slot = have.first { $0 > 3 && $0 < 12 } ?? have[0]
            play(.take, on: [(0.44, { [unowned self] in game.takeComic(b, slot); fig.held = .comic; count = 1 })])
            script.call { [unowned self] in
                stand = .comicIdle; signs.append(.took); score += 1.4
                let k = game.takeSpot(self), p = game.readSpots[k]
                go(p.x, p.y, p.z)
                script.call { [unowned self] in bay = -1 }
                face(p.z)
                peek()
                if thief { pocket() } else {
                    if Bool.random() { play(.phone, on: [(0.6, { [unowned self] in signs.append(.phone); world.sound(.page) })]); script.wait(1) }
                    script.call { [unowned self] in game.leaveSpot(self); queue() }
                }
            }
        }
    }
    private func pocket() {
        play(.stash, on: [(0.62, { [unowned self] in
            fig.held = .none; count = 0; loot = 1; lootKind = kind; lootWorth = kind.price; stand = .idle
            // the rest of the bag was filled on the way
            for _ in 0..<Int.random(in: 1...3) { if let k = game.takeAny(kind) { loot += 1; lootWorth += k.price } }
            if game.owns(.figures), Float.random(in: 0..<1) < 0.3, game.takeFigure() { lootToy = true; lootWorth += Plan.figurePrice }
            signs.append(.stash); world.sound(.page)
        })])
        script.wait(1.8)
        script.call { [unowned self] in topSpeed *= 0.88; leave() }
    }
    private func giveBack() {
        guard loot > 0 || count > 0 || toy != nil else { return }
        if loot > 0 { game.returnToStock(lootKind, loot); if lootToy { game.returnFigure() } }
        else if toy != nil { game.returnFigure() } else { game.returnToStock(kind, count) }
        loot = 0; lootWorth = 0; lootToy = false; count = 0; toy = nil
        fig.held = .none; stand = .idle
    }
    /// John came over and heard what they have to say.
    enum Answer { case goesOn, sorry, runs, thrown, wrong }
    func judged(_ v: Game.Verdict) -> Answer {
        heard = signs.count; halted = false; bubble = nil; settled = v == .out || (v == .ask && thief)
        switch v {
        case .letBe:
            if !thief { score -= 0.2 }
            return .goesOn
        case .ask:
            guard thief else { score -= 1.6; say(.soso, 2); return .goesOn }          // that was not nice, but they understand
            if loot > 0, Float.random(in: 0..<1) < 0.28 {
                script.clear(); set(.idle); game.leaveSpot(self)
                topSpeed *= 2; say(.angry, 1.5, alert: true)
                leave()
                return .runs
            }
            giveBack(); score = 5; thief = false
            script.clear(); set(.idle); game.leaveSpot(self)
            say(.sorry, 2.4); script.wait(1.2); leave()
            return .sorry
        case .out:
            let right = loot > 0
            giveBack()
            game.lines[desk].removeAll { $0 === self }
            thrownOut()
            if !right { score = 0 }
            return right ? .thrown : .wrong
        }
    }

    // ------------------------------------------------------------------ people with a special reason
    /// The drone told John already.
    func heardBeep() { if !signs.contains(.stash) { signs.append(.stash) } }

    /// The teacher stands in the middle and counts children.
    func guide() {
        let p = world.scene.open(near: V2(116, 190))
        go(p.x, p.y, 45)
        script.call { [unowned self] in busyWithClass = true; for k in pupils { k.leader = nil; k.script.clear(); k.roam() } }
        for k in 0..<5 {
            hold(k % 2 == 0 ? .talk : .browse, 2.6); play(.lookAround)
            script.call { [unowned self] in say([.hush, .eyes, .sorry, .hush, .soso][k], 1.4) }
        }
        script.call { [unowned self] in
            for _ in pupils { if let k = game.takeAny(openKind) { bill += k.price; count += 1 } }
            guard count > 0 else { score -= 2; game.emptyShelf(self); return leave() }
            score += 2; fig.held = .stack; stand = .comicIdle; queue(cheap: true)
        }
    }
    private var openKind: Kind { game.openKinds.randomElement()! }
    /// Everybody in a row, and then out.
    private func callClass() {
        let p = world.scene.open(near: V2(200, 232))
        go(p.x, p.y, 45)
        script.call { [unowned self] in
            busyWithClass = false; say(.eyes, 1.6, alert: true); play(.point)
            for (n, k) in pupils.enumerated() { k.script.clear(); k.set(.idle); let q = world.scene.open(near: pos + V2(-16 - Float(n % 3) * 13, Float(n / 3) * 14 - 8)); k.go(q.x, q.y, 0) }
        }
        var t: Float = 0
        script.add { [unowned self] dt in t += dt; return t > 7 || (t > 1 && pupils.allSatisfy { !$0.moving }) }
        script.call { [unowned self] in var last: Person = self; for k in pupils where simd_distance(k.pos, pos) < 90 { k.script.clear(); k.leader = last; last = k } }
        leave()
    }
    /// Somebody makes a film about the store. A clean floor helps.
    private func film() {
        fig.held = .camera
        let e = world.scene.layout.edge
        for q in [V2(100, 196), V2(e - 34, 120), V2(70, 120)] {
            let p = world.scene.open(near: q); go(p.x, p.y, 225); face(225)
            script.call { [unowned self] in say(.camera, 1.6); if world.decals.isEmpty { score += 0.9 } else { score -= 0.9 }; world.ring(pos, 20, V3(1, 1, 1)) }
            hold(.comicIdle, 3.4)
        }
        script.call { [unowned self] in fig.held = .none; leave() }
    }
    /// Autographs for everybody.
    private func sign() {
        let f = game.fronts[.stage] ?? game.fronts[.desk] ?? { let p = world.scene.open(near: V2(120, 176)); return V3(p.x, p.y, 45) }()
        go(f.x, f.y, 45); face(45)
        for k in 0..<7 {
            script.call { [unowned self] in fig.held = k % 2 == 0 ? .page : .none; say(k % 3 == 0 ? .star : .happy, 1.6)
                world.spark(V3(pos.x, pos.y, 62), 6, [0xffd84a, 0xffffff, 0xec6f9a], up: 44, out: 26, size: 1.5)
                for q in world.people { if let c = q as? Customer, c !== self, simd_distance(c.pos, pos) < 120 { c.score += 0.4 } } }
            hold(k % 2 == 0 ? .talk : .browse, 2.4); if k % 3 == 1 { play(.wave) }
        }
        script.call { [unowned self] in fig.held = .none; score = 9; game.capture("star", 4.3, pos, "They signed comics, bags, a cast and one confused cat.", "WHO'S NEXT?"); leave() }
    }
    /// Something old, in a plastic bag.
    private func sell() {
        guard let f = game.fronts[.desk] else { return leave() }
        fake = Float.random(in: 0..<1) < 0.5; fig.held = .comic; stand = .comicIdle; set(.comicIdle)
        go(f.x, f.y, f.z); face(f.z)
        script.call { [unowned self] in offers = true; say(.ask, 2); world.sound(.pop) }
        var t: Float = 48
        script.add { [unowned self] dt in if case .card? = game.sheet {} else { t -= dt }; return !offers || t < 0 }
        script.call { [unowned self] in if offers { offers = false; score = 4; say(.soso, 1.6) }; leave() }
    }
    /// What they leave behind when the door closes.
    func farewell(_ n: Int) {
        switch role {
        case .teacher: game.classLeft(self)
        case .rich: if bill > 0, bought { game.capture("rich", 4, pos, "\(count + figures) things in one bag. No, two bags.", "KEEP THE CHANGE") } else { game.show("The rich collector left with nothing.") }
        case .critic: if n >= 7 { game.s.buzz += 0.25; game.tomorrow = "A critic wrote: \"I came for one comic and stayed for the people.\"" } else { game.tomorrow = "A critic wrote: \"Nice comics. I waited a while.\"" }
        case .film: if n >= 6 { game.s.buzz += 0.2; game.tomorrow = "The film about your store has a million views."; game.capture("film", 3.8, pos, "Take one. Take two. Take a comic.", "ACTION!") } else { game.tomorrow = "The film about your store is mostly about the floor." }
        case .alien: game.capture("alien", 4.5, pos, "\"Nice costume,\" said John. It was not a costume.", "TAKE ME TO YOUR READER"); world.spark(V3(pos.x, pos.y, 40), 30, [0x7bcf63, 0x5fd8cc, 0xffffff], up: 120, out: 20)
        default: break
        }
    }
}
