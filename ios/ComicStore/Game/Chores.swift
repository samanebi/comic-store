import Foundation
import simd

/// Small jobs around the shelves, from the first days on. One tap, and John does the rest.
enum Chore: String, CaseIterable {
    case lying = "leave", find, back = "return"
    var level: Int { switch self { case .lying: 1; case .find: 2; case .back: 3 } }
    var name: String { switch self { case .lying: "Comic on the floor"; case .find: "Looks for a comic"; case .back: "Brings one back" } }
    /// Shown once, when it happens for the first time.
    var hello: String { switch self { case .lying: "Somebody left a comic on the floor. Tap it, and John puts it back."; case .find: "Somebody cannot find a comic. Tap them, and John gets it."; case .back: "Somebody brings a comic back. Tap them, and look at it closely." } }
}

/// A comic that somebody did not put back.
struct Stray { let id: Int, kind: Kind, thing: Thing }

/// What somebody waits for, besides an answer and the checkout.
enum Need: Equatable { case comic(Comic), back(Return) }

/// A comic that comes back. Good as new, or not: the player has to look.
struct Return: Equatable {
    enum Side: Int, CaseIterable { case front, inside, back; var name: String { ["Front", "Inside", "Back"][rawValue] } }
    enum Fault: Int, CaseIterable { case corner, coffee, tear, drawing
        var words: String { ["a bent corner", "a coffee stain", "a torn page", "somebody's drawing"][rawValue] }
        var sides: [Side] { switch self { case .corner: [.front, .back]; case .coffee, .tear: Side.allCases; case .drawing: [.inside, .back] } }
    }
    let who: Int, comic: Comic
    var fault: Fault?, side = Side.front
    var small = false, sticker = false             // later the damage is harder to see, and a price sticker is not damage
    var clean = Side.front                         // a side without damage, for the Spy specs
    var x = 0, y = 0                               // where the stain is
    var price: Int { comic.kind.price }
    var found: String { fault.map { "\($0.words) \(side == .inside ? "inside" : "on the \(side.name.lowercased())")" } ?? "nothing" }
    static func make(for id: Int, kinds: [Kind], level: Int) -> Return {
        var r = Return(who: id, comic: Comic.all.filter { kinds.contains($0.kind) }.randomElement()!)
        if Float.random(in: 0..<1) < 0.55 { let f = Fault.allCases.randomElement()!; r.fault = f; r.side = f.sides.randomElement()! }
        r.small = level >= 8 && Int.random(in: 0..<30) < level; r.sticker = level >= 6 && Bool.random()
        r.clean = Side.allCases.filter { r.fault == nil || $0 != r.side }.randomElement()!
        r.x = .random(in: 0..<10); r.y = .random(in: 0..<10)
        return r
    }
}

extension Game {
    // ------------------------------------------------------------------ when they happen
    /// Never too many at the same time.
    func room(for c: Chore) -> Bool {
        guard phase == .open, s.lesson == .done, level >= c.level, trouble.isEmpty, load < 4, lines[0].count + lines[1].count < (clerk(0) == nil ? 3 : 6) else { return false }          // John needs time for them
        let people = world.people.lazy.compactMap { $0 as? Customer }
        switch c {
        case .lying: return strays.count + people.filter(\.careless).count < min(5, 2 + level / 10)
        case .find: return people.filter { $0.searching || $0.lookFor }.count < (level < 20 ? 1 : 2)
        case .back: return dayPart < 0.88 && clock - lastReturn > 35 && !people.contains { $0.role == .returner }
        }
    }
    /// Some of it happens by itself. The director makes it more likely, or less.
    func chance(_ c: Chore) -> Bool {
        guard room(for: c) else { return false }
        let base: Float = switch c { case .lying: 0.24; case .find: 0.12; case .back: 0.07 }
        return Float.random(in: 0..<1) < base * (!directed ? 1 : director.chore == c ? 1.8 : director.chore == nil ? 0.3 : 0.7)
    }
    /// The director wants John to have something to do.
    func chores(_ a: String) {
        director.chore = Chore(rawValue: a)
        director.choreWished = director.chore == nil ? 0 : director.choreWished + 1
        guard let kind = director.chore, director.choreWished > 1, clock - director.lastChore > 14, dayPart < 0.9 else { return }
        let wish = leastJob ?? kind          // the model says that it is time for something, and the diary knows what John has done least
        let last = director.did.suffix(2), others = Chore.allCases.filter { $0 != wish }.sorted { share($0) < share($1) }          // what John has done least comes first
        let order = last.count == 2 && last.allSatisfy { $0 == wish } ? others : [wish] + others          // not the same thing all the time
        for c in order where room(for: c) && begin(c) { director.lastChore = clock; director.choreWished = 0; director.did.append(c); return }
    }
    @discardableResult func begin(_ c: Chore) -> Bool {
        let people = world.people.compactMap { $0 as? Customer }
        switch c {
        case .lying: guard let p = people.filter(\.reads).randomElement() else { return false }; p.careless = true
        case .find: guard let p = people.filter(\.fresh).randomElement() else { return false }; p.lookFor = true
        case .back:
            lastReturn = clock
            let sort = [Customer.Sort.student, .collector, .skater, .office].randomElement()!
            guest(.returner, Cast.random(sort.look), sort)
        }
        return true
    }
    func hello(_ c: Chore) { if phase == .open, s.told.insert("chore-\(c.rawValue)").inserted { show(c.hello) } }

    // ------------------------------------------------------------------ comics that lie around
    /// Somebody puts a comic down where they stand. False when there is no place for it.
    @discardableResult func leaveLying(_ k: Kind, near p: V2, cover: UInt32? = nil) -> Bool {
        let busy = queueSpots + queueSpots2
        for _ in 0..<24 {
            let q = p + V2(.random(in: -20...20), .random(in: -20...20))
            guard world.scene.isFree(at: q), world.scene.isFree(at: q + V2(-14, 0)), world.scene.isFree(at: q + V2(12, 0)), q.x < world.scene.layout.edge - 8 || q.y > 214, !busy.contains(where: { simd_distance($0, q) < 16 }), !strays.contains(where: { simd_distance($0.thing.p, q) < 14 }) else { continue }
            let t = Thing(.comic(cover ?? k.color), q, yaw: .random(in: 0..<360))
            t.big = true; world.things.append(t); strays.append(Stray(id: world.nextID(), kind: k, thing: t))
            world.sound(.page); hello(.lying)
            return true
        }
        return false
    }
    /// John picks it up, walks to the shelf where it belongs and puts it in.
    func tidy(_ id: Int, by p: Person) {
        guard let x = strays.first(where: { $0.id == id }) else { return over(p) }
        let q = world.scene.open(near: x.thing.p + V2(13, 0)), quick = p === john ? hands * 1.2 : 1.2
        p.go(q.x, q.y); p.face(at: x.thing.p)
        p.play(.stockLow, on: [(0.42, { [unowned self] in
            guard let i = strays.firstIndex(where: { $0.id == id }) else { return }          // somebody was quicker
            let t = strays.remove(at: i).thing
            world.things.removeAll { $0 === t }
            if case .comic(let c) = t.kind { p.fig.look.cover = c }
            p.fig.held = .comic; carried[p.id] = x.kind; world.sound(.page)
        })], rate: quick)
        p.script.call { [unowned self] in
            guard carried[p.id] != nil else { return }
            p.stand = .comicIdle; p.set(.comicIdle)
            step(to: x.kind.bay, by: p)
            p.script.call { [unowned self] in
                let b = x.kind.bay, c = world.scene.bay(b), low = (world.scene.comics[b].firstIndex(of: false) ?? 0) >= 8
                p.stand = .idle
                p.play(low ? .stockLow : .stockHigh, on: [(0.86, { [unowned self] in
                    p.fig.held = .none
                    guard carried.removeValue(forKey: p.id) != nil else { return }
                    if let g = world.scene.comics[b].firstIndex(of: false) { world.scene.setComic(b, g, true); s.shelves[b][g] = true } else { returnToStock(x.kind, 1) }
                    world.sound(.stock); world.spark(V3(20 + c.x, c.y, low ? 30 : 62), 6, [0xffffff, 0xffe07a], up: 26, out: 14, size: 1.2)
                })], rate: quick)
                p.script.call { [unowned self] in p.say(.ok, 1.1); reward(p, xp: 2, at: p.pos); if p === john { progress(.tidy) } }
            }
        }
        over(p)
    }
    /// In front of a part of the shelf. Waits a moment when somebody stands there.
    private func step(to b: Int, by p: Person) {
        let c = world.scene.bay(b)
        if taken(b) {
            p.go(72 + c.x, c.y + 7, 180, drop: { [unowned self] in !taken(b) })
            var t: Float = 2.5
            p.script.add { [unowned self] dt in t -= dt; return t < 0 || !taken(b) }
        }
        p.go(37 + c.x, c.y - 1, 180); p.face(180)
    }
    /// The day is over, or somebody had to drop what they were doing: nothing gets lost.
    func collectStrays() {
        for x in strays { world.things.removeAll { $0 === x.thing }; returnToStock(x.kind, 1) }
        for k in carried.values { returnToStock(k, 1) }
        strays = []; carried = [:]
    }

    // ------------------------------------------------------------------ somebody cannot find a comic
    /// John asks which one, looks for it on the shelf and brings it to them.
    func find(_ id: Int, by p: Person) {
        guard let c = customer(id), case .comic(let x)? = c.need else { return over(p) }
        c.attended = true
        let b = x.kind.bay, at = world.scene.bay(b), quick = p === john ? hands : 1
        walk(to: c, by: p)
        p.script.call { c.look(at: p.pos); c.say(.comic, 1.4) }
        p.play(.talk, rate: 1.5)
        p.script.call { [unowned self] in step(to: b, by: p) }
        // from one end to the other, comic by comic
        let long = (p === john && has(.specs) > 0 ? 0.35 : 0.75) / quick
        var t: Float = 0
        for y: Float in [-9, 8] {
            p.steps(V2(37 + at.x, at.y + y)); p.face(180)
            p.script.call { p.set(.browse) }
            var left = long
            p.script.add { dt in left -= dt; t += dt; p.bar = min(1, t / (long * 2)); return left <= 0 }
        }
        p.script.call { [unowned self] in
            p.bar = -1; p.set(.idle)
            guard let k = comicsAt(b).randomElement() else { return }
            p.play(.take, on: [(0.44, { [unowned self] in guard world.scene.comics[b][k] else { return }; takeComic(b, k); p.fig.look.cover = x.kind.color; p.fig.held = .comic; carried[p.id] = x.kind; world.sound(.page) })], rate: 1.3)
            p.script.call { p.stand = .comicIdle; p.set(.comicIdle) }
        }
        p.script.call { [unowned self] in
            if carried[p.id] == nil { p.say(.none, 1.4, alert: true) }
            if !c.gone, !c.done { walk(to: c, by: p) }
        }
        p.script.call { [unowned self] in
            p.stand = .idle
            guard c.need == .comic(x), !c.gone, !c.done else {          // they are gone, so the comic goes back
                if let k = carried.removeValue(forKey: p.id) { returnToStock(k, 1) }
                p.fig.held = .none; p.set(.idle); return
            }
            guard carried[p.id] != nil else { c.soldOut(); p.play(.shrug); return }
            p.play(.give, on: [(0.38, { [unowned self] in
                p.fig.held = .none; carried[p.id] = nil
                c.received(x)
                reward(p, xp: 3, at: p.pos)
                if p === john { progress(.find) }
                capture("found", 3.1, (p.pos + c.pos) / 2, "\"\(x.title)\"? Third row, behind the one with the dog.", "FOUND IT!")
            })])
        }
        over(p)
    }

    // ------------------------------------------------------------------ a comic comes back
    /// John walks over and takes a close look at it.
    func check(_ id: Int) {
        guard let c = customer(id), case .back(let r)? = c.need else { return finish() }
        c.attended = true
        walk(to: c, by: john)
        john.script.call { [unowned self] in
            guard c.need == .back(r) else { return }
            c.look(at: john.pos); world.sound(.page)
            sheet = .check(r)
            john.script.until { [unowned self] in if case .check? = sheet { return false }; return true }
        }
        finish()
    }
    func decide(refund: Bool) {
        guard case .check(let r)? = sheet else { return }
        sheet = nil; haptic(true)
        guard let c = customer(r.who), !c.done else { return }
        let good = r.fault == nil, middle = (john.pos + c.pos) / 2, over = V3(john.pos.x, john.pos.y, 84)
        john.play(refund ? .give : .talk)
        if refund {
            s.cash = max(0, s.cash - r.price); report.spent += Float(r.price)
            world.float(over, "-$\(r.price)", 0xff9a8a); world.sound(.coin)
        }
        switch (good, refund) {
        case (true, true):
            returnToStock(r.comic.kind, 1); show("Good as new. It goes back into the back room.")
            capture("return", 3, middle, "\"I have it already,\" they said. \"Twice.\"", "NO PROBLEM!")
        case (false, true): s.worn = min(40, s.worn + 1); today.count("fooled"); world.sound(.bad); show("John did not see it: \(r.found). $\(r.price) is gone.")
        case (false, false): world.sound(.good); show("Good eye! There was \(r.found)."); capture("return", 3.7, middle, "\"It was like that when I bought it.\" It was not.", "HMM...")
        case (true, false): today.count("unfair"); world.sound(.angry); show("The comic was as good as new. That was not fair.")
        }
        if good == refund { reward(john, xp: 4, at: john.pos); progress(.check) }
        c.returned(r, refund: refund)
    }
    /// Is John, or somebody else, really on the way to them?
    func helps(_ id: Int) -> Bool { current == .find(id) || current == .check(id) || team.values.contains { $0.job == .find(id) } }
}

extension DayLog {
    /// Counted since the small jobs exist. Older days do not have it.
    mutating func count(_ k: String) { more = (more ?? [:]).merging([k: 1], uniquingKeysWith: +) }
    func counted(_ k: String) -> Int { more?[k] ?? 0 }
}

// ------------------------------------------------------------------ the same from the other side
extension Customer {
    var searching: Bool { if case .comic? = need { return true }; return false }
    var returning: Bool { if case .back? = need { return true }; return false }
    /// Somebody the director could ask for something.
    private var plain: Bool { part == 0 && role == .guest && !thief && !nervous && !regrets && !done && !bought && !halted && rude == nil && asking == nil && need == nil && wish == nil && since == nil && toy == nil }
    var fresh: Bool { plain && count == 0 && helped == nil && !lookFor && (pos.x > 200 || bay >= 0) }
    var reads: Bool { plain && count == 1 && !careless && (fig.held == .book || bay >= 0) }
    /// What a tap on them means.
    var wants: Game.Job? {
        if asking != nil { return .answer(id) }
        switch need { case .comic?: return .find(id); case .back?: return .check(id); case nil: break }
        return rude != nil || suspicious ? .confront(id) : nil
    }
}

extension Bitmap {
    /// One side of a comic that came back, with everything that happened to it.
    static func returned(_ r: Return, _ side: Return.Side) -> Bitmap {
        var b: Bitmap
        let w = 30, h = 42, ink: UInt32 = 0x23262e
        switch side {
        case .front: b = .cover(r.comic)
        case .inside:
            b = Bitmap(w, h, ax: 0, ay: 0)
            b.fill(0, 0, w, h, ink); b.fill(1, 1, w - 2, h - 2, 0xfffdf6)
            for (k, (x, y, ww, hh)) in [(3, 3, 24, 11), (3, 16, 11, 11), (16, 16, 11, 11), (3, 29, 24, 10)].enumerated() {
                b.fill(x, y, ww, hh, ink); b.fill(x + 1, y + 1, ww - 2, hh - 2, [0xcfe6f2, 0xffe9b8, 0xd9efcf, 0xf6d5dc][(k + r.x) % 4])
                b.fill(x + 3 + (r.y + k * 3) % max(1, ww - 8), y + hh - 6, 4, 5, r.comic.kind.color); b.fill(x + 4 + (r.y + k * 3) % max(1, ww - 8), y + hh - 8, 2, 2, 0xf7c9a0)
                b.fill(x + ww - 7, y + 2, 5, 3, 0xffffff)
            }
        case .back:
            b = Bitmap(w, h, ax: 0, ay: 0)
            b.fill(0, 0, w, h, ink); b.fill(1, 1, w - 2, h - 2, r.comic.kind.color)
            b.fill(4, 5, 22, 15, 0xfffdf6); for y in 0..<4 { b.fill(6, 8 + y * 3, 18 - (y * 5 + r.x) % 9, 1, 0x86827b) }
            b.fill(15, 30, 12, 9, 0xfffdf6); for x in 0..<5 { b.fill(16 + x * 2, 31, x % 3 == 0 ? 2 : 1, 6, ink) }
        }
        if side == .front, r.sticker { b.fill(3, 31, 8, 7, 0xffd257); b.fill(4, 30, 6, 9, 0xffd257); b.fill(5, 33, 1, 3, ink); b.fill(7, 33, 2, 3, ink) }
        guard let f = r.fault, side == r.side else { return b }
        func clear(_ x: Int, _ y: Int) { if x >= 0, y >= 0, x < w, y < h { b.px[y * w + x] = 0 } }
        switch f {
        case .corner:                                                  // the upper corner folds down
            let n = r.small ? 6 : 10
            for y in 0..<n { for x in 0..<n { if x + y < n - 1 { clear(w - 1 - x, y) } else if x < n, y < n { b.fill(w - 1 - x, y, 1, 1, x + y == n - 1 || x == n - 1 || y == n - 1 ? ink : 0xe4ddcf) } } }
        case .coffee:
            let q: Float = r.small ? 4 : 6.5, cx = 9 + r.x, cy = 14 + r.y
            for y in -8...8 { for x in -8...8 { let d = Float(x * x + y * y).squareRoot(); if abs(d - q) < 1.1, (x * 7 + y * 3) % 11 != 0 { b.fill(cx + x, cy + y, 1, 1, 0x7a4a22) } else if d < q, (x + y * 2) % 5 == 0 { b.fill(cx + x, cy + y, 1, 1, 0xa8744c) } } }
        case .tear:                                                    // from the right edge, with a white border
            let n = r.small ? 8 : 14, y0 = 14 + r.y
            for x in 0..<n { let y = y0 + [0, 1, 0, -1, 0, 1, 2, 1][x % 8], t = max(1, (n - x) / 4); for k in -t - 1...t + 1 { if abs(k) == t + 1 { b.fill(w - 1 - x, y + k, 1, 1, 0xffffff) } else { clear(w - 1 - x, y + k) } } }
        case .drawing:                                                 // a face with a moustache, in red pen
            let x = 5 + r.x, y = 6 + r.y / 2, art = r.small ? [".r...r.", ".......", "r.....r", ".rrrrr."] : ["..rrrrr..", ".r.....r.", "r.r...r.r", "r.......r", "r.rr.rr.r", "r...r...r", ".r.....r.", "..rrrrr.."]
            b.art(art, x, y, ["r": 0xe0203a])
        }
        return b
    }
}
