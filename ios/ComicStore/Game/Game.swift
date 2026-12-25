import Foundation
import Observation
import simd

struct Save: Codable {
    var day = 1, level = 1, xp = 0, cash = 60
    var gadgets: [String: Int] = [:]               // how many steps of each John has
    var lesson = Lesson.shelf
    var inventory = [14, 14, 0, 0]                 // comics in the back room, by kind
    var shelves: [[Bool]] = (0..<4).map { b in (0..<16).map { k in b == 2 ? k % 8 == 5 : b == 3 ? k % 4 != 1 : false } }
    var order = [0, 0, 0, 0]
    var stars: [String: Int] = [:], off: Set<String> = []
    var worn = 0
    var hype: [Float] = [1, 1, 1, 1], news = ""
    var seasonIndex = 0, seasonDay = 1             // seasons since the start, day 1...7
    var dirt: [[Float]] = []
    var served = 0, best = 0, bestStreak = 0
    var sound = true
}
extension Save {
    private enum Old: String, CodingKey { case skills, points }
    /// Reads every saved game, also the ones from before the gadgets: skill points come back as money.
    init(from d: Decoder) throws {
        self.init()
        let c = try d.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ v: inout T) { if let q = try? c.decodeIfPresent(T.self, forKey: k) { v = q } }
        get(.day, &day); get(.level, &level); get(.xp, &xp); get(.cash, &cash); get(.gadgets, &gadgets)
        get(.inventory, &inventory); get(.shelves, &shelves); get(.order, &order); get(.stars, &stars); get(.off, &off); get(.worn, &worn); get(.hype, &hype); get(.news, &news)
        get(.seasonIndex, &seasonIndex); get(.seasonDay, &seasonDay); get(.dirt, &dirt); get(.served, &served); get(.best, &best); get(.bestStreak, &bestStreak); get(.sound, &sound)
        lesson = .done
        get(.lesson, &lesson)
        if let o = try? d.container(keyedBy: Old.self), let k = try? o.decode([Int].self, forKey: .skills) {
            cash += 60 * (k.reduce(0, +) + ((try? o.decode(Int.self, forKey: .points)) ?? 0))
            if level > 1 { gadgets[Gadget.shoes.rawValue] = 1 }
        }
    }
}

/// What a beginner does, one thing after the other, until the first level is done.
enum Lesson: Int, Codable, Comparable {
    case shelf, door, till, coin, question, level, shop, done
    static func < (a: Lesson, b: Lesson) -> Bool { a.rawValue < b.rawValue }
}

struct DayReport {
    var visitors = 0, buyers = 0, sales = 0, spent: Float = 0, xp = 0, ordered = 0, lost = 0, levels = 0, comics = 0, tips = 0
    var profit: Int { sales + tips - Int(spent.rounded()) }
    var mood: Float { visitors == 0 ? 0 : Float(xp) / Float(visitors) }
}

struct Moment: Identifiable { let id = UUID(); let time: Float, weight: Float, topic: String, photo: Bitmap, caption: String, shout: String? }

@Observable final class Game {
    enum Phase { case title, morning, open, closing, evening, night }
    enum Job: Equatable { case fetch(Int), shelf(Int), till, sweep(Int), answer(Int), confront(Int), door }
    enum Sheet: Equatable { case question(Question), rude(Int), chapter(Int), shop, gift(Gadget) }

    // what the screen shows
    private(set) var phase = Phase.title
    private(set) var s: Save
    private(set) var minutes = 9 * 60              // the clock on the wall
    private(set) var dayPart: Float = 0
    private(set) var report = DayReport()
    private(set) var moments: [Moment] = []
    private(set) var hint = ""
    private(set) var degrees = 20
    private(set) var streak = 0                    // happy customers in a row
    private(set) var rush = 0                      // seconds left of the busiest minute of the day
    var sheet: Sheet?
    var paused = false
    var fast = false
    private(set) var curtain: Float = 1            // 1 = the lights are out
    private(set) var toast: String?

    // what happens underneath
    @ObservationIgnored let world = World()
    @ObservationIgnored private(set) var john: Person!
    @ObservationIgnored private(set) var mia: Person?
    @ObservationIgnored var jobs: [Job] = []
    @ObservationIgnored private(set) var current: Job?
    @ObservationIgnored var line: [Customer] = []
    @ObservationIgnored var chairs: [Int?] = [nil, nil]
    @ObservationIgnored private var spots: [Int: Int] = [:]
    @ObservationIgnored private var box: (kind: Kind, n: Int)?
    @ObservationIgnored private var clock: Float = 0
    @ObservationIgnored private var nextGuest: Float = 2
    @ObservationIgnored private var purse: Float = 0
    @ObservationIgnored private var temp: Float = 20
    @ObservationIgnored private var celebrate = 0
    @ObservationIgnored private var curtainGoal: Float = 0
    @ObservationIgnored private var toastT: Float = 0
    @ObservationIgnored private var jobT: Float = 0
    @ObservationIgnored private var rushT: Float = 0
    @ObservationIgnored private var rushed = false
    @ObservationIgnored private var chain = 0                       // coins picked up one right after the other
    @ObservationIgnored private var lastCoin: Float = -9
    @ObservationIgnored private var starter: (bay: Int, crate: Thing)?                 // the box that already stands at the shelf on the first morning
    @ObservationIgnored private var robot: Thing?
    @ObservationIgnored private var robotWay: Track?
    @ObservationIgnored private var robotAt: Float = 0
    @ObservationIgnored private var robotGoal: Int?
    @ObservationIgnored private var robotT: Float = 0
    @ObservationIgnored private(set) var waking = false                  // John comes down the stairs, nobody sent him
    @ObservationIgnored var autopilot = false
    @ObservationIgnored var speedUp: Float = 1
    @ObservationIgnored var haptic: (Bool) -> Void = { _ in }
    @ObservationIgnored private let file: URL?

    static let readSpots: [V3] = [V3(112, 98, 90), V3(116, 130, 0), V3(112, 162, 0), V3(160, 62, 90), V3(160, 102, 90), V3(160, 142, 90), V3(84, 206, 45), V3(128, 218, 45)]
    static let queueSpots: [V2] = [V2(92, 266), V2(116, 266), V2(140, 266), V2(160, 246), V2(184, 246)]
    static let exits: [V2] = [V2(304, -76), V2(312, -76), V2(304, 284), V2(312, 284)]

    init(file: URL?) {
        self.file = file
        if let file, let d = try? Data(contentsOf: file), let q = try? JSONDecoder().decode(Save.self, from: d) { s = q } else { s = Save() }
        john = Person(world, look: Cast.john, at: V2(44, 258), yaw: 0, speed: 72)
        world.people.append(john)
        restore()
    }
    private func restore() {
        furnish()
        for b in 0..<4 { for k in 0..<16 { world.scene.setComic(b, k, s.shelves[b][k]) } }
        world.decals = s.dirt.map { Decal(id: world.nextID(), kind: Int($0[2]), p: V2($0[0], $0[1])) }
        gearUp()
        if owns(.cashier) { hireMia() }
        temp = Float(outside)
        degrees = Int(temp)
    }
    func save() {
        s.shelves = world.scene.comics
        s.dirt = world.decals.map { [$0.p.x, $0.p.y, Float($0.kind)] }
        guard let file else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let d = try? JSONEncoder().encode(s) { try? d.write(to: file, options: .atomic) }
    }
    var hasSave: Bool { file.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }
    func toggleSound() { s.sound.toggle() }
    func startOver() { let on = s.sound; s = Save(); s.sound = on; save() }

    // ------------------------------------------------------------------ facts
    var level: Int { s.level }
    var chapter: Int { Plan.chapter(s.level) }
    var season: Season { Season(rawValue: s.seasonIndex % 4)! }
    func stars(_ f: Feature) -> Int { s.stars[f.rawValue] ?? 0 }
    func owns(_ f: Feature) -> Bool { stars(f) > 0 }
    func isOn(_ f: Feature) -> Bool { owns(f) && !s.off.contains(f.rawValue) }
    var openBays: [Int] { owns(.shelf2) ? [0, 1, 2, 3] : [2, 3] }
    var openKinds: [Kind] { openBays.map(Kind.at(bay:)).sorted { $0.rawValue < $1.rawValue } }
    func has(_ g: Gadget) -> Int { s.gadgets[g.rawValue] ?? 0 }
    var boxSize: Int { [8, 11, 14, 16][has(.strength)] }
    private var handful: Int { [4, 4, 6, 8][has(.strength)] }                       // comics John puts on the shelf at once
    private var hands: Float { [1, 1.3, 1.45, 1.6][has(.strength)] }
    /// Everything is a little quicker in the first levels.
    var tempo: Float { level < 6 ? 1.2 : 1 }
    var patienceFactor: Float { [1, 1.4, 1.8][has(.tie)] * (isOn(.music) ? 1.2 + 0.08 * Float(stars(.music)) : 1) }
    var costPerMinute: Float { Plan.rent + Feature.allCases.filter(isOn).reduce(0) { $0 + $1.cost(stars: stars($1)) } }
    var outside: Float { let (a, b) = season.temp; return a + (b - a) * sin(min(1, dayPart * 1.15) * .pi) }
    func comicsAt(_ b: Int) -> [Int] { world.scene.comics[b].indices.filter { world.scene.comics[b][$0] } }
    func onShelf(_ k: Kind) -> Int { comicsAt(k.bay).count }
    /// The part of the shelf John works at or is about to.
    var workBay: Int { if case .shelf(let b)? = current { return b }; if current == nil, case .shelf(let b)? = jobs.first { return b }; return -1 }
    var atTill: Bool { simd_distance(john.pos, V2(44, 258)) < 4 && !john.moving }
    /// The next thing to save for: the cheapest one in the shop, or the first one that comes.
    var goal: (gadget: Gadget, step: Gadget.Step)? {
        let all = Gadget.allCases.compactMap { g in g.next(after: has(g)).map { (gadget: g, step: $0) } }
        return all.filter { $0.step.level <= level }.min { $0.step.price < $1.step.price } ?? all.min { ($0.step.level, $0.step.price) < ($1.step.level, $1.step.price) }
    }
    func canBuy(_ g: Gadget) -> Bool { g.next(after: has(g)).map { $0.level <= level && s.cash - orderCost >= $0.price } ?? false }
    /// Puts on what John owns.
    private func gearUp() {
        let k = has(.shoes)
        john.topSpeed = 76 * [1, 1.28, 1.48, 1.78, 2.15][k]
        john.grip = [1, 1.2, 1.35, 1.6, 2][k]
        john.canFly = has(.cap) > 0
        john.fig.look.gear = Gear(shoes: k, strength: has(.strength), cap: has(.cap) > 0, tie: has(.tie), specs: has(.specs) > 0, arm: has(.arm) > 0, magnet: has(.magnet))
        if has(.robot) > 0 {
            if robot == nil { robot = Thing(.robot(1), V2(168, 26), yaw: 90) }
            robot!.kind = .robot(has(.robot))
            if !world.things.contains(where: { $0 === robot }) { world.things.append(robot!) }
        }
    }
    func buy(_ g: Gadget) {
        guard canBuy(g), let q = g.next(after: has(g)) else { haptic(false); return }
        s.cash -= q.price
        world.sound(.coin)
        putOn(g, q)
    }
    private func putOn(_ g: Gadget, _ q: Gadget.Step) {
        s.gadgets[g.rawValue] = has(g) + 1
        gearUp(); haptic(false); world.sound(.gift)
        let p = g == .robot ? robot!.p : john.pos
        world.ring(p, 42, V3(1, 0.93, 0.6))
        world.spark(V3(p.x + 6, p.y + 6, 40), 40, [0xffd84a, 0xffffff, 0x7ff0e4, 0xcf3f33], up: 80, out: 44, size: 2)
        world.float(V3(p.x, p.y, 84), q.name, 0xffffff, big: false)
        save()
    }
    func openShop() { sheet = .shop; world.sound(.page); haptic(true); if s.lesson == .shop { s.lesson = .done } }
    /// The parcel at level 2.
    func acceptGift() {
        guard case .gift(let g)? = sheet else { return }
        sheet = nil
        if let q = g.next(after: has(g)) { putOn(g, q) }
        if s.lesson == .level { s.lesson = .shop }
    }

    // ------------------------------------------------------------------ the beat
    func update(_ real: Float) {
        guard !paused else { return }
        var left = min(0.05, real) * (sheet == nil ? (fast && (phase == .open || phase == .closing) ? 2.2 : 1) : 0.06) * speedUp
        while left > 0.00001 { let d = min(left, 0.034); left -= d; step(d) }
        curtain += clamp(curtainGoal - curtain, -real * 1.5, real * 1.2)
        if toast != nil { toastT -= real; if toastT <= 0 { toast = nil } }
    }
    private func step(_ dt: Float) {
        world.update(dt)
        if phase == .open || phase == .closing { business(dt) }
        if john.script.isEmpty { think() } else { jobT += dt }
        if let mia, mia.script.isEmpty { miaThinks(mia) }
        gather(dt)
        roll(dt)
        climate(dt)
        world.showTips(balloons(), dt)
        world.marks = ([waking ? nil : current] + jobs).compactMap { $0 }.enumerated().compactMap { i, j in place(j).map { Mark(p: $0, first: i == 0) } }
        if case .question? = sheet { world.pointer = nil } else if case .rude? = sheet {} else { refreshHint() }
    }
    private func climate(_ dt: Float) {
        var goal = max(outside, season == .winter ? 9 : -99)
        if season == .winter || season == .autumn { goal += season == .autumn ? 5 : 0 }
        if isOn(.ac), goal > 22 { goal = max(21, goal - 9 - 3 * Float(stars(.ac))) }
        if isOn(.heater), goal < 21 { goal = min(22, goal + 10 + 3 * Float(stars(.heater))) }
        temp += (goal - temp) * min(1, dt * 0.05)
        let d = Int(temp.rounded())
        if d != degrees { degrees = d }
    }
    /// + 0.5 when it is nice, down to - 2.4
    private var comfort: Float { temp > 27 ? -min(2.4, (temp - 27) * 0.45) : temp < 16 ? -min(2.4, (16 - temp) * 0.4) : 0.4 }

    private func business(_ step: Float) {
        if phase == .open, s.lesson < .level { return }                // nobody else comes in before the beginner knows the way around
        if phase == .open {
            let dt = s.lesson < .shop ? 0 : step                           // the clock and the rent wait until level 2
            clock += dt
            dayPart = min(1, clock / Plan.dayLength(s.day))
            let m = 9 * 60 + Int(dayPart * 9 * 60)
            if m / 5 != minutes / 5 { minutes = m }
            // rent and power run while the store is open
            purse += costPerMinute / 60 * dt
            if purse >= 1 {
                let n = Int(purse); purse -= Float(n); report.spent += Float(n)
                s.cash -= n
                if s.cash < 0 { s.cash = 0; powerCut() }
            }
            nextGuest -= step
            if nextGuest <= 0 {
                let crowd: Float = rushT > 0 ? 2.3 : dayPart < 0.2 && s.day > 1 ? 0.85 : dayPart > 0.5 && dayPart < 0.85 ? 1.2 : 1, perMinute = (4.4 + 0.10 * Float(min(level, 45))) * crowd
                nextGuest = 60 / perMinute * Float.random(in: 0.6...1.4)
                if world.people.count < 11 { arrive() }
            }
            if !rushed, dayPart > 0.52, level > 1 { rushed = true; rushT = Plan.rushLength; nextGuest = 0.1; show("Rush hour! Every tip counts double."); world.sound(.rush); haptic(false) }
            if rushT > 0 { rushT -= dt }
            let left = max(0, Int(rushT.rounded(.up)))
            if left != rush { rush = left }
            if clock >= Plan.dayLength(s.day) { closeUp() }
        } else if !world.people.contains(where: { $0 is Customer }) { evening() }
    }
    private func powerCut() {
        guard let f = Feature.allCases.filter({ $0.hasSwitch && isOn($0) }).max(by: { $0.perMinute < $1.perMinute }) else { return }
        toggle(f)
        show("No money left. The \(f.name) switched itself off.")
    }
    func show(_ t: String) { toast = t; toastT = 3.6 }

    /// The two people from the first lesson.
    private func arrive(part: Int) {
        let c = Customer(self, part == 1 ? .student : .office, at: part == 1 ? V2(300, 262) : V2(304, 276))
        c.part = part; c.topSpeed *= part == 1 ? 1.5 : 1.35; c.fade = 0
        world.people.append(c)
        report.visitors += 1
        if phase == .open { c.visit() }                                // before that they wait in front of the door
    }
    @discardableResult func arrive() -> Customer {
        var odds: [Customer.Sort] = [.student, .student, .collector, .skater, .office]
        if level >= 5 { odds.append(.parent) }
        let e = Self.exits.randomElement()!, c = Customer(self, odds.randomElement()!, at: e)
        c.fade = 0
        world.people.append(c)
        if c.sort == .parent {
            let k = Person(world, look: Cast.kid(), at: e, yaw: 180, speed: 46)
            k.leader = c; k.fade = 0; c.kid = k
            world.people.append(k)
        }
        report.visitors += 1
        c.visit()
        return c
    }

    // ------------------------------------------------------------------ what customers need from the store
    func takeComic(_ b: Int, _ k: Int) { world.scene.setComic(b, k, false); s.shelves[b][k] = false }
    func returnComic(_ b: Int, _ k: Int) { if world.scene.comics[b][k] { returnToStock(Kind.at(bay: b), 1) } else { world.scene.setComic(b, k, true); s.shelves[b][k] = true } }
    func returnToStock(_ k: Kind, _ n: Int) { s.inventory[k.rawValue] += n }
    /// One more for the pile: the same kind first.
    func takeAny(_ k: Kind) -> Kind? {
        for q in [k] + openKinds.shuffled() { let have = comicsAt(q.bay); if q.bay != workBay, let i = have.randomElement(), have.count > 2 { takeComic(q.bay, i); return q } }
        return nil
    }
    func wear(_ k: Kind) {
        let p: Float = (isOn(.reading) ? 0.16 : 0.08) * (has(.robot) > 1 ? 0.35 : 1)
        if Float.random(in: 0..<1) < p { s.worn = min(40, s.worn + 1) }
    }
    func sellWorn() { s.worn -= 1 }
    func freeChair() -> Int? { guard owns(.reading) else { return nil }; return chairs.indices.filter { chairs[$0] == nil }.randomElement() }
    func chairAt(_ i: Int) -> V2 { V2(76 + Float(i) * 27, 15) }
    func takeSpot(_ c: Customer) -> Int { let k = Self.readSpots.indices.filter { !spots.values.contains($0) }.randomElement() ?? Int.random(in: 0..<Self.readSpots.count); spots[c.id] = k; return k }
    func leaveSpot(_ c: Customer) { spots[c.id] = nil }
    func dropDirt(near p: V2) {
        guard world.decals.count < 7 else { return }
        for _ in 0..<20 { let q = V2(Float.random(in: 64...214), Float.random(in: 40...262)); if world.scene.isFree(at: q), world.scene.isFree(at: q + V2(-14, 0)), q.x < 172 || q.y > 214 { world.addDirt(at: q); return } }
    }
    func emptyShelf(_ c: Customer) { report.lost += 1; capture("empty", 2.2, c.pos, ["Nothing left on the shelf.", "An empty shelf. Again.", "\(c.sort.name) came for \(c.kind.name.lowercased()). There was none."].randomElement()!, "?!") }
    func gaveUp(_ c: Customer) { report.lost += 1; capture("gaveup", 4, c.pos, "\(c.sort.name) waited too long and left.", "FORGET IT!") }

    /// Every customer leaves with a satisfaction from 0 to 10, and that number is the XP.
    func scored(_ c: Customer) {
        let dirt = Float(world.decals.count)
        var v = c.score + (dirt == 0 ? 0.7 : -min(2.4, dirt * 0.55)) + comfort + (isOn(.music) ? 0.4 : 0)
        v = clamp(v.rounded(), 0, 10)
        let n = Int(v)
        report.xp += n; s.served += 1
        if n >= 7 { streak += 1; s.bestStreak = max(s.bestStreak, streak); if streak % 5 == 0 { world.float(V3(250, 250, 84), "\(streak) HAPPY IN A ROW", 0xffd84a); world.sound(.good) } } else if n < 5 { streak = 0 }
        if c.bought { report.buyers += 1 }
        world.float(V3(262, 250, 60), "+\(n)", n >= 7 ? 0x9be08a : n >= 4 ? 0xffe07a : 0xff9a8a)
        c.say(n >= 9 ? .love : n >= 6 ? .happy : n >= 4 ? .soso : .angry, 2, alert: n < 4)
        if n >= 9 { capture("happy", 3 + v * 0.1, c.pos, "\(c.sort.name) went home smiling.", "BEST STORE EVER") }
        gain(n)
    }
    private func gain(_ n: Int) {
        s.xp += n
        while s.xp >= Plan.need(s.level), s.level < 100 {
            s.xp -= Plan.need(s.level); s.level += 1; celebrate += 1; report.levels += 1
            let gift = Plan.bonus(s.level); s.cash += gift; report.tips += gift
        }
    }

    // ------------------------------------------------------------------ tips
    private func tip(from c: Customer) {
        guard c.score >= 5.2 || c.part > 0 else { return }
        let n = min(6, (c.part > 0 ? 2 : (c.score >= 7.5 ? 2 : 1) + (streak >= 5 ? 1 : 0) + (has(.magnet) > 1 ? 1 : 0)) * (rushT > 0 ? 2 : 1)), value = 1 + level / 12
        for _ in 0..<n { world.dropCoin(value, from: V3(88, 262, 26), toward: V2(1, -0.35)) }
        for c in world.coins.filter({ $0.taken < 0 }).dropLast(16) { collect(c.id, tapped: false) }
    }
    private func collect(_ id: Int, tapped: Bool) {
        guard let i = world.coins.firstIndex(where: { $0.id == id && $0.taken < 0 }) else { return }
        let c = world.coins[i]
        world.coins[i].taken = 0; world.coins[i].pull = !tapped
        s.cash += c.value; report.tips += c.value
        chain = world.time - lastCoin < 1.4 ? min(7, chain + 1) : 0; lastCoin = world.time
        world.sound(.chime(chain))
        if tapped { haptic(true) }
        world.float(c.p + V3(0, 0, 14), "+$\(c.value)", 0xffe07a)
        world.spark(c.p + V3(0, 0, 6), 5, [0xffd84a, 0xfff3c0], up: 40, out: 20, size: 1.3)
        if s.lesson == .coin { s.lesson = .question }
    }
    /// John picks up what he walks over. The magnet reaches further.
    private func gather(_ dt: Float) {
        guard !world.coins.isEmpty else { return }
        let far: Float = [15, 95, 2000][has(.magnet)], hand = V3(john.pos.x, john.pos.y, 28)
        for c in world.coins where c.taken < 0 && c.t > 0.45 {
            let d = hand - c.p, near = simd_length(V2(d.x, d.y))
            if !c.pull {
                if autopilot, c.t > 1.4 { collect(c.id, tapped: true); continue }
                guard near < far || phase == .evening, s.lesson != .coin, let i = world.coins.firstIndex(where: { $0.id == c.id }) else { continue }
                world.coins[i].pull = true; world.coins[i].v = .zero
            }
            guard let i = world.coins.firstIndex(where: { $0.id == c.id }) else { continue }
            let l = simd_length(d), v = min(420, simd_length(c.v) + 700 * dt)
            if l < v * dt + 6 { collect(c.id, tapped: false) } else { world.coins[i].v = d / l * v; world.coins[i].p += d / l * v * dt }
        }
    }

    // ------------------------------------------------------------------ the robot broom
    private func roll(_ dt: Float) {
        guard let r = robot, has(.robot) > 0, phase != .title || autopilot else { return }
        let quick: Float = has(.robot) > 1 ? 1.5 : 1
        func drive(to p: V2) {
            robotAt = 0
            robotWay = world.router.route(from: r.p, to: p, heading: nil, end: nil, avoid: []).map { w in Track([r.p] + w.dropFirst(), radius: 12, free: { [unowned self] in world.scene.isFree(at: $0) }) }
        }
        if let w = robotWay {
            let ahead = w.direction(robotAt + 6), turn = Person.diff(atan2(ahead.y, ahead.x), rad(r.yaw)), slow = max(0.15, 1 - abs(turn)) * min(1, (w.length - robotAt + 3) / 14)
            let blocked = world.people.contains { simd_distance($0.pos, r.p + ahead * 12) < 9 }
            r.yaw += turn * min(1, dt * 7) * 180 / .pi
            robotAt += (blocked ? 0 : 52 * quick * slow) * dt; r.spin += dt * 6
            r.p = w.point(robotAt)
            if w.length - robotAt < 1 { robotWay = nil; robotT = 0 }
        } else if let id = robotGoal {
            guard let i = world.decals.firstIndex(where: { $0.id == id }) else { robotGoal = nil; return }
            if robotT == 0 { world.sound(.sweep) }
            robotT += dt * quick; r.spin += dt * 15; r.yaw += dt * 150
            world.decals[i].alpha = clamp(1.1 - robotT / 1.5)
            if Int(robotT * 5) != Int((robotT - dt * quick) * 5) { world.spark(V3(r.p.x, r.p.y, 1), 2, [0xefe6d6, 0xd8cbb8], up: 16, out: 20, size: 1.2) }
            if robotT > 1.6 { let p = world.decals[i].p; world.decals.remove(at: i); jobs.removeAll { $0 == .sweep(id) }; robotGoal = nil; world.spark(V3(p.x, p.y, 4), 6, [0xffffff, 0xffe07a], up: 40, out: 14, size: 1.3) }
        } else if let d = world.decals.first(where: { $0.alpha >= 1 && current != .sweep($0.id) }) { robotGoal = d.id; drive(to: d.p) }
        else if has(.robot) > 1, let c = world.coins.first(where: { $0.taken < 0 && !$0.pull && $0.t > 1 }) {
            if simd_distance(V2(c.p.x, c.p.y), r.p) < 22 { if let i = world.coins.firstIndex(where: { $0.id == c.id }) { world.coins[i].pull = true; world.coins[i].v = .zero } } else { drive(to: V2(c.p.x, c.p.y)) }
        } else if simd_distance(r.p, V2(168, 26)) > 6 { drive(to: V2(168, 26)) }
    }

    // ------------------------------------------------------------------ pictures for the comic page
    func capture(_ topic: String, _ weight: Float, _ p: V2, _ caption: String, _ shout: String? = nil) {
        guard phase == .open || phase == .closing else { return }
        if let i = moments.firstIndex(where: { $0.topic == topic }) { if moments[i].weight >= weight && Float.random(in: 0..<1) < 0.7 { return }; moments.remove(at: i) }
        moments.append(Moment(time: clock + (phase == .closing ? 999 : 0), weight: weight, topic: topic, photo: world.photo(center: p), caption: caption, shout: shout))
    }
    /// The four strongest moments, in the order they happened.
    var page: [Moment] { Array(moments.sorted { $0.weight > $1.weight }.prefix(4)).sorted { $0.time < $1.time } }

    // ------------------------------------------------------------------ John
    private func place(_ j: Job) -> V2? {
        switch j {
        case .fetch: return V2(136, 18)
        case .shelf(let b): let q = Spot.bay(b).stand; return V2(q.x, q.y)
        case .till: return V2(44, 258)
        case .door: return V2(228, 250)
        case .sweep(let i): return world.decals.first { $0.id == i }?.p
        case .answer, .confront: return nil
        }
    }
    func add(_ j: Job) {
        haptic(true); world.sound(.tap)
        if s.lesson == .shelf, j == .door { return show("First some comics on the shelf.") }
        if autopilot { autopilot = false }
        if current == j || jobs.contains(j) { jobs.removeAll { $0 == j }; return }        // tapping again takes it back
        if jobs.count >= 4 { return }
        jobs.append(j)
    }
    private func finish(_ then: (() -> Void)? = nil) { john.script.call { [unowned self] in current = nil; then?() } }

    private func think() {
        guard phase != .title || autopilot else { return }
        if celebrate > 0, phase == .open || phase == .closing || phase == .morning { return levelUp() }
        if !jobs.isEmpty { current = jobs.removeFirst(); jobT = 0; return start(current!) }
        if atTill, mia == nil, let c = line.first, c.ready, c.served == 0 { return serve(john, c) }
        if autopilot { autoThink() }
    }
    private func start(_ j: Job) {
        switch j {
        case .shelf(let b): fill(b)
        case .fetch(let k): fetch(Kind(rawValue: k)!, boxSize); finish()
        case .till:
            john.go(44, 258, 0); john.face(0)
            john.script.call { [unowned self] in if line.isEmpty, phase == .open, mia == nil { john.play(.wave) } }
            finish()
        case .sweep(let i): sweep(i)
        case .answer(let i): answer(i)
        case .confront(let i): confront(i)
        case .door:
            john.go(228, 250, 0); john.face(0)
            john.script.call { [unowned self] in john.set(.tinker) }
            john.script.wait(0.9)
            john.script.call { [unowned self] in john.set(.idle); phase == .morning ? openUp() : closeUp() }
            john.play(.wave)
            finish()
        }
    }

    private func fetch(_ k: Kind, _ want: Int) {
        john.go(136, 18, 270); john.face(270)
        john.script.call { [unowned self] in world.scene.wanted[.inventory] = true; world.sound(.open) }
        john.script.wait(0.22)
        john.steps(V2(136, -26))
        john.script.call { [unowned self] in world.stockBar = 0 }
        john.script.add { [unowned self] dt in world.stockBar += dt / 0.75; return world.stockBar >= 1 }
        john.script.call { [unowned self] in
            world.stockBar = -1
            let n = min(want, s.inventory[k.rawValue])
            if n > 0 { s.inventory[k.rawValue] -= n; box = (k, n); john.fig.held = .box(n); john.stand = .carryIdle; john.set(.carryIdle); world.sound(.box) }
        }
        john.steps(V2(136, 18))
        john.script.call { [unowned self] in world.scene.wanted[.inventory] = false; world.sound(.close) }
    }

    /// The long arm brings the box while John stays at the shelf.
    private func grabFromAfar(_ k: Kind, _ want: Int, _ b: Int) {
        let y = Spot.bayY[b] + 7, to = V3(136, -12, 30)
        if taken(b) { john.go(76, y, 180, drop: { [unowned self] in !taken(b) }); var t: Float = 3; john.script.add { [unowned self] dt in t -= dt; return t < 0 || !taken(b) } }
        john.go(46, y); john.face(at: V2(to.x, to.y))
        var from = V3.zero, crate: Thing?
        john.script.call { [unowned self] in
            let d = simd_normalize(V2(to.x, to.y) - john.pos)
            from = V3(john.pos.x + d.x * 11, john.pos.y + d.y * 11, 39)
            john.set(.aim); world.scene.wanted[.inventory] = true; world.sound(.zip)
        }
        john.script.wait(0.13)
        john.script.add { [unowned self] dt in
            let k = min(1, (world.reach?.k ?? 0) + dt / 0.30)
            world.reach = Reach(from: from, to: to, k: k)
            return k >= 1
        }
        john.script.wait(0.12)
        john.script.call { [unowned self] in
            let n = min(want, s.inventory[k.rawValue])
            guard n > 0 else { return }
            s.inventory[k.rawValue] -= n; box = (k, n)
            crate = Thing(.crate(n), V2(to.x, to.y), z: 22, yaw: 180); world.things.append(crate!); world.sound(.box)
        }
        john.script.add { [unowned self] dt in
            let k = max(0, (world.reach?.k ?? 0) - dt / 0.42), tip = from + (to - from) * k
            world.reach = Reach(from: from, to: to, k: k)
            if let crate { crate.p = V2(tip.x, tip.y); crate.z = tip.z - 13 }
            return k <= 0
        }
        john.script.call { [unowned self] in
            world.reach = nil; world.things.removeAll { $0 === crate }; world.scene.wanted[.inventory] = false
            if let box { john.fig.held = .box(box.n); john.stand = .carryIdle; john.set(.carryIdle) } else { john.set(.idle) }
        }
    }

    private func fill(_ b: Int) {
        let k = Kind.at(bay: b), y = Spot.bayY[b]
        guard openBays.contains(b) else { john.say(.no); show("The second shelf opens at level \(Feature.shelf2.level)."); return finish() }
        if comicsAt(b).count >= 16 { john.say(.ok); return finish() }
        john.script.call { [unowned self] in
            let here = starter?.bay == b ? starter?.crate : nil
            if here != nil { box = (k, 12); starter = nil } else if box == nil {
                guard s.inventory[k.rawValue] > 0 else { john.say(.none, alert: true); show("No \(k.name.lowercased()) comics in the back room. Order more tonight."); return }
                let want = min(boxSize, 16 - comicsAt(b).count)
                if has(.arm) > 0 { grabFromAfar(k, want, b) } else { fetch(k, want) }
            }
            john.script.call { [unowned self] in
                guard box != nil else { return }
                if taken(b) {                                          // someone is still there: wait a step away
                    john.go(76, y + 7, 180, drop: { [unowned self] in !taken(b) })
                    var t: Float = 3
                    john.script.add { [unowned self] dt in t -= dt; return t < 0 || !taken(b) }
                }
                john.go(40, y + 7, 180); john.face(180)
                var crate: Thing!
                if let here { crate = here } else {
                    john.play(.putDown, rate: hands)
                    john.script.call { [unowned self] in
                        crate = Thing(.crate(box!.n), john.pos + V2(-14, 0)); world.things.append(crate)
                        john.fig.held = .none; john.stand = .idle; john.set(.idle); world.sound(.box)
                        world.spark(V3(crate.p.x + 6, crate.p.y, 1), 5, [0xefe6d6, 0xd8cbb8], up: 14, out: 20)
                    }
                }
                john.steps(V2(40, y - 5), V2(36, y - 5)); john.face(180)
                let begin = Float(comicsAt(b).count), goal = min(16, begin + Float(box!.n))
                func put(_ gaps: [Int]) {
                    for g in gaps { world.scene.setComic(b, g, true); s.shelves[b][g] = true }
                    john.bar = (Float(comicsAt(b).count) - begin) / max(1, goal - begin)
                    world.spark(V3(20, y, gaps[0] < 8 ? 62 : 30), 5, [0xffffff, 0xffe07a], up: 26, out: 14, size: 1.2)
                }
                func gaps(_ n: Int) -> [Int] { Array(world.scene.comics[b].indices.filter { !world.scene.comics[b][$0] }.prefix(min(n, box?.n ?? 0))) }
                func done() {
                    john.bar = -1; crate.folding = true
                    if let left = box, left.n > 0 { returnToStock(left.kind, left.n) }
                    box = nil
                    john.say(.ok, 1.1)
                }
                if has(.strength) > 2 {                                // the steel arms do it, one comic after the other
                    john.script.call { [unowned self] in john.set(.sort) }
                    john.script.wait(0.22)
                    var t: Float = 0, n = 0
                    john.script.add { [unowned self] dt in
                        t -= dt
                        guard t <= 0 else { return false }
                        let g = gaps(1)
                        if g.isEmpty { return true }
                        t = 0.085; n += 1; box!.n -= 1; crate.kind = .crate(box!.n); put(g)
                        if n % 2 == 0 { world.sound(.stock) }
                        return false
                    }
                    john.script.call { [unowned self] in john.set(.idle); done() }
                    return
                }
                func round() {
                    john.script.call { [unowned self] in
                        let g = gaps(handful)
                        guard !g.isEmpty else { return done() }
                        john.play(g[0] < 8 ? .stockHigh : .stockLow, on: [
                            (0.26, { [unowned self] in john.fig.held = .stack; box!.n -= g.count; crate.kind = .crate(box!.n) }),
                            (0.86, { [unowned self] in john.fig.held = .none; world.sound(.stock); put(g) })], rate: hands)
                        round()
                    }
                }
                round()
            }
        }
        finish()
    }
    private func taken(_ b: Int) -> Bool { world.people.contains { ($0 as? Customer)?.bay == b && $0.pos.x < 56 && abs($0.pos.y - Spot.bayY[b]) < 26 } }

    private func sweep(_ id: Int) {
        guard let d = world.decals.first(where: { $0.id == id }) else { return finish() }
        john.script.call { [unowned self] in if john.fig.held == .none { john.fig.held = .broom } }
        john.go(d.p.x - 15, d.p.y, 0); john.face(at: d.p)
        john.script.call { [unowned self] in john.set(.sweep); world.sound(.sweep) }
        var t: Float = 0, puff: Float = 0
        john.script.add { [unowned self] dt in
            t += dt; puff -= dt
            if puff < 0 { puff = 0.45; world.spark(V3(d.p.x, d.p.y, 1), 4, [0xefe6d6, 0xd8cbb8, 0xb9a88f], up: 18, out: 22, size: 1.3); if t > 0.8 { world.sound(.sweep) } }
            if let i = world.decals.firstIndex(where: { $0.id == id }) { world.decals[i].alpha = clamp(1.15 - t / 1.8) }
            return t > 1.9
        }
        john.script.call { [unowned self] in
            world.decals.removeAll { $0.id == id }
            john.fig.held = .none; john.set(.idle)
            world.spark(V3(d.p.x, d.p.y, 4), 6, [0xffffff, 0xffe07a], up: 40, out: 14, size: 1.3)
        }
        finish()
    }

    /// Walks up to somebody, from whichever side is free and close.
    private func walk(to c: Customer) {
        let sides: [V2] = [V2(26, 0), V2(0, 26), V2(0, -26), V2(-26, 0)]
        let best = sides.map { c.pos + $0 }.filter { world.scene.isFree(at: $0) }.min { simd_distance($0, john.pos) < simd_distance($1, john.pos) } ?? c.pos + V2(24, 0)
        john.go(best.x, best.y); john.face(at: c.pos)
    }
    private func answer(_ id: Int) {
        guard let c = customer(id), c.question != nil else { return finish() }
        c.attended = true
        walk(to: c)
        john.script.call { [unowned self] in
            guard let q = c.question else { return }
            c.look(at: john.pos)
            world.sound(.page)
            sheet = .question(q)
            john.script.until { [unowned self] in if case .question? = sheet { return false }; return true }
        }
        finish()
    }
    func recommend(_ comic: Comic) {
        guard case .question(let q)? = sheet, let c = customer(q.who) else { sheet = nil; return }
        let g = q.grade(comic)
        john.fig.held = .none
        john.play(.talk)
        c.answered(comic, g)
        if g == 2 { capture("answer", 3.6, (john.pos + c.pos) / 2, "\"\(q.text)\" John knew just the one.", "PERFECT!") }
        else if g == 0 { capture("answer", 2.6, (john.pos + c.pos) / 2, "\"\(q.text)\" John got it wrong.", "HMM...") }
        sheet = nil
    }
    private func confront(_ id: Int) {
        guard let c = customer(id), c.rude != nil else { return finish() }
        c.confronted = true
        walk(to: c)
        john.script.call { [unowned self] in
            guard c.rude != nil else { return }
            c.look(at: john.pos)
            sheet = .rude(id)
            john.script.until { [unowned self] in if case .rude? = sheet { return false }; return true }
        }
        finish()
    }
    func deal(throwOut: Bool) {
        guard case .rude(let id)? = sheet, let c = customer(id) else { sheet = nil; return }
        if throwOut {
            john.play(.point)
            capture("door", 4.5, (john.pos + c.pos) / 2, "Some people have to go.", "OUT!")
            for q in world.people { if let o = q as? Customer, o !== c, simd_distance(o.pos, c.pos) < 120 { o.score += 0.8; o.say(.happy, 1.6) } }
            c.thrownOut()
        } else {
            john.play(.talk)
            let calm = c.warned()
            world.sound(calm ? .good : .bad)
            if calm { c.score += 0.5 }
        }
        sheet = nil
    }
    func customer(_ id: Int) -> Customer? { world.people.first { $0.id == id } as? Customer }

    private func serve(_ p: Person, _ c: Customer) {
        p.turn(0)
        c.ready = false; c.served = 1
        p.script.until { c.served == 2 }
        p.script.call { p.bar = 0 }
        let rate: Float = [1, 1.8, 2.5][has(.scanner)], gun = has(.scanner) > 0
        p.play(.serve, on: [
            (0.28, { [unowned self] in world.things.removeAll { $0 === c.item }; p.fig.held = .comic; p.fig.look.cover = c.fig.look.cover }),
            (0.56, { [unowned self] in
                p.bar = 0.4; world.sound(gun ? .beep : .pop)
                if gun { p.fig.held = .scanner; world.spark(V3(66, 262, 32), 7, [0xff4a3a, 0xff8a70], up: 14, out: 26, size: 1.5) }
            }), (0.86, { p.fig.held = .none; p.bar = 0.7 }), (1.2, { p.bar = 1 })], rate: rate)
        p.script.call { p.bar = -1; p.fig.held = .bag }
        p.play(.give, on: [(0.38, { [unowned self] in
            c.served = 3; p.fig.held = .none
            s.cash += c.bill; report.sales += c.bill; report.comics += c.count
            world.float(V3(72, 262, 56), "+$\(c.bill)")
            world.spark(V3(76, 262, 36), 8, [0xffd84a, 0xf0b02e, 0xfff3c0], up: 46, out: 16)
            world.sound(.coin); haptic(false)
            tip(from: c)
            if s.lesson == .till { s.lesson = .coin }
            if c.bill > s.best { s.best = c.bill; capture("sale", 3.2, V2(70, 258), "\(c.count) comics at once: $\(c.bill). A new record.", "KA-CHING!") }
            else { capture("sale", 1 + Float(c.bill) * 0.02, V2(70, 258), ["Another one goes home in a paper bag.", "The till sang all day.", "$\(c.bill), and a thank you."].randomElement()!, nil) }
        })], rate: gun ? 1.5 : 1)
    }

    private func levelUp() {
        john.bubble = nil
        let L = s.level, was = L - celebrate, wasChapter = Plan.chapter(was)
        celebrate = 0
        let held = john.fig.held
        john.face(45)
        john.script.call { [unowned self] in john.fig.held = .none }
        john.play(.levelUp, on: [
            (0.30, { [unowned self] in world.ring(john.pos, 46, V3(1, 0.93, 0.6)); world.spark(V3(john.pos.x, john.pos.y, 2), 7, [0xefe6d6, 0xd8cbb8], up: 14, out: 28); world.sound(.level); haptic(false) }),
            (0.52, { [unowned self] in
                world.float(V3(john.pos.x, john.pos.y, 88), "LEVEL \(L)", 0xffffff, big: true)
                world.spark(V3(john.pos.x + 12, john.pos.y + 12, 66), 60, [0xcf3f33, 0xeab32f, 0x2468b4, 0x1f9c93, 0xffffff], up: 95, out: 54, paper: true)
                capture("level", 5, john.pos, "John reached level \(L).", "YES!")
            }),
            (0.86, { [unowned self] in world.shake = 0.14; world.ring(john.pos, 30, V3(1, 1, 1)); world.spark(V3(john.pos.x, john.pos.y, 1), 9, [0xefe6d6, 0xd8cbb8], up: 16, out: 36) })])
        john.script.call { [unowned self] in
            john.fig.held = held
            world.float(V3(john.pos.x, john.pos.y, 74), "+$\(Plan.bonus(L))")
            if let q = Gadget.allCases.compactMap({ g in g.next(after: has(g)).flatMap { $0.level > was && $0.level <= L ? $0 : nil } }).min(by: { $0.price < $1.price }), L > 2 { show("New in the shop: \(q.name).") }
            if was == 1, has(.shoes) == 0 { sheet = .gift(.shoes); world.sound(.gift) }
            if Plan.chapter(L) > wasChapter {                       // a new chapter: everybody cheers
                for p in world.people where p !== john && !p.moving && !p.seated && p.act == p.stand { p.set(.cheer) }          // nobody who is busy, or their work would never end
                sheet = .chapter(Plan.chapter(L))
                if L >= 11, s.seasonIndex == 0 { s.seasonDay = 7 }  // summer begins tomorrow
            }
        }
    }

    // ------------------------------------------------------------------ Mia at the checkout
    private func hireMia() {
        guard mia == nil else { return }
        let m = Person(world, look: Cast.mia, at: V2(44, 258), yaw: 0, speed: 58)
        world.people.append(m)
        mia = m
    }
    private func miaThinks(_ m: Person) {
        if let c = line.first, c.ready, c.served == 0 { serve(m, c) } else if Float.random(in: 0..<1) < 0.0015 { m.play(.lookAround) }
    }

    // ------------------------------------------------------------------ morning, evening, night
    func begin() {                                              // from the title
        autopilot = false
        jobs = []
        for p in world.people where p is Customer { p.gone = true; (p as! Customer).kid?.gone = true }
        line = []; chairs = [nil, nil]; spots = [:]; world.things = []; world.coins = []; box = nil; celebrate = 0; streak = 0; robot = nil; robotWay = nil; robotGoal = nil
        putAway()
        for q in StoreScene.Door.allCases { world.scene.wanted[q] = false }
        if let file, let d = try? Data(contentsOf: file), let q = try? JSONDecoder().decode(Save.self, from: d) { s = q } else { s = Save() }
        restore()
        morning()
    }
    /// Whatever John was doing, his hands are empty now.
    private func putAway() {
        if let left = box { returnToStock(left.kind, left.n) }
        box = nil; current = nil; starter = nil
        world.reach = nil; world.stockBar = -1; world.pointer = nil
        world.things.removeAll { if case .crate = $0.kind { return true }; return false }
        world.scene.wanted[.inventory] = false
        john.fig.held = .none; john.stand = .idle; john.bar = -1
    }
    private func morning() {
        phase = .morning
        clock = 0; dayPart = 0; minutes = 9 * 60 - 30; nextGuest = 0.6; rushT = 0; rush = 0; rushed = false; report = DayReport(); moments = []; purse = 0; fast = false
        temp = outside; degrees = Int(temp)
        // the truck was here
        for k in Kind.allCases { s.inventory[k.rawValue] += s.order[k.rawValue] }
        s.order = [0, 0, 0, 0]
        curtainGoal = 0
        john.dropEverything(); putAway(); john.set(.idle)
        john.pos = V2(44, -26); john.fig.yaw = rad(90); john.turn(90)
        current = .door; waking = true; jobs = []
        john.script.wait(0.5)
        john.script.call { [unowned self] in world.scene.wanted[.stairs] = true; world.sound(.open) }
        john.script.wait(0.25)
        john.steps(V2(44, 20))
        john.script.call { [unowned self] in world.scene.wanted[.stairs] = false; current = nil; waking = false }
        john.go(58, 148, 45); john.face(45)
        if s.lesson < .level {                                         // the first morning, or the lesson was not finished
            s.lesson = onShelf(.hero) < 12 ? .shelf : .door
            if s.lesson == .shelf { let c = Thing(.crate(12), V2(26, Spot.bayY[2] + 7)); world.things.append(c); starter = (2, c) }
        } else { john.play(.lookAround) }
        save()
        if !s.news.isEmpty { show(s.news) }
    }
    func openUp() {
        phase = .open; world.sound(.bell)
        let early = world.people.compactMap { $0 as? Customer }
        for c in early { c.visit() }                                   // whoever waits outside comes in, also when the lesson was skipped
        if s.lesson < .till { s.lesson = .till; if early.isEmpty { arrive(part: 1) } }
    }
    func skipLesson() { s.lesson = .done; world.pointer = nil; haptic(true) }
    func closeUp() {
        guard phase == .open else { return }
        phase = .closing
        minutes = 18 * 60
        show("Closed. The last customers finish up.")
    }
    private func evening() {
        phase = .evening
        jobs = []; rush = 0; rushT = 0
        if s.lesson < .level || s.lesson == .shop { s.lesson = .done }
        john.go(44, 238, 0); john.face(0)
        if moments.count < 4 { let q = report; phase = .closing; capture("quiet", 0.5, john.pos, "John counted the money. $\(q.sales) today.", nil); phase = .evening }
        s.order = suggestedOrder()
        save()
    }
    func suggestedOrder() -> [Int] {
        var left = s.cash
        var o = [0, 0, 0, 0]
        for k in openKinds.sorted(by: { s.inventory[$0.rawValue] + onShelf($0) < s.inventory[$1.rawValue] + onShelf($1) }) {
            let want = Int(Float(26 + min(14, level)) * s.hype[k.rawValue]) - s.inventory[k.rawValue] - onShelf(k), packs = max(0, Int((Float(want) / 4).rounded(.up)))
            let n = min(packs, left / (4 * k.cost)); o[k.rawValue] = n * 4; left -= n * 4 * k.cost
        }
        return o
    }
    var orderCost: Int { Kind.allCases.reduce(0) { $0 + s.order[$1.rawValue] * $1.cost } }
    func changeOrder(_ k: Kind, _ by: Int) {
        let v = max(0, s.order[k.rawValue] + by)
        if by > 0, orderCost + by * k.cost > s.cash { haptic(false); return }
        s.order[k.rawValue] = min(80, v); haptic(true)
    }
    func buy(_ f: Feature) {
        let next = stars(f) + 1
        guard next <= (f == .cashier || f == .shelf2 ? 1 : 3), level >= f.level, s.cash - orderCost >= f.price(star: next) else { return }
        s.cash -= f.price(star: next); s.stars[f.rawValue] = next
        world.sound(.coin); haptic(false)
        furnish()
        if f == .cashier { hireMia() }
        save()
    }
    func toggle(_ f: Feature) {
        if s.off.contains(f.rawValue) { s.off.remove(f.rawValue) } else { s.off.insert(f.rawValue) }
        world.sound(.tap); haptic(true)
        furnish()
    }
    private func furnish() {
        var f: [Furniture] = []
        if !owns(.shelf2) { f.append(.sheet()) }
        if owns(.bin) { f.append(.bin(stars(.bin))) }
        if owns(.reading) { f += [.chair(0, stars(.reading)), .chair(1, stars(.reading)), .lamp(on: true)] }
        if owns(.ac) { f.append(.ac(on: isOn(.ac), stars(.ac))) }
        if owns(.heater) { f.append(.heater(on: isOn(.heater), stars(.heater))) }
        if owns(.music) { f.append(.jukebox(on: isOn(.music), stars(.music))) }
        world.furnish(f)
    }
    /// Up the stairs. We never see his room, only the light under the door.
    func sleep() {
        guard phase == .evening else { return }
        phase = .night
        s.cash -= orderCost; report.ordered = orderCost
        john.dropEverything(); putAway(); john.set(.idle)
        for c in world.coins { collect(c.id, tapped: false) }
        john.script.until { [unowned self] in !john.moving }
        john.go(44, 20, 270); john.face(270)
        john.script.call { [unowned self] in world.scene.wanted[.stairs] = true; world.sound(.open) }
        john.script.wait(0.22)
        john.steps(V2(44, -26))
        john.script.call { [unowned self] in world.scene.wanted[.stairs] = false; world.sound(.close); curtainGoal = 1 }
        john.script.until { [unowned self] in curtain >= 0.999 }
        john.script.call { [unowned self] in nextDay(); morning() }
    }
    private func nextDay() {
        s.day += 1; s.seasonDay += 1; s.news = ""
        if s.seasonDay > 7 {
            // the first summer waits for level 11, the first winter for level 21
            let next = Season(rawValue: (s.seasonIndex + 1) % 4)!
            let ready = !(s.seasonIndex == 0 && s.level < 11) && !(s.seasonIndex == 2 && s.level < 21)
            if ready { s.seasonIndex += 1; s.seasonDay = 1; s.news = "\(next.name) begins." } else { s.seasonDay = 7 }
        }
        for k in Kind.allCases { s.hype[k.rawValue] = clamp(s.hype[k.rawValue] + (1 - s.hype[k.rawValue]) * 0.4 + Float.random(in: -0.12...0.12), 0.5, 1.9) }
        if s.news.isEmpty, Int.random(in: 0..<3) == 0, let k = openKinds.randomElement() { s.hype[k.rawValue] = 1.75; s.news = k.hypeNews + ". Everybody wants \(k.name.lowercased())." }
        if world.decals.count < 3, Bool.random() { dropDirt(near: .zero) }
        // nobody gets stuck with an empty store
        if openKinds.reduce(0, { $0 + s.inventory[$1.rawValue] + onShelf($1) + s.order[$1.rawValue] }) < 16 { for k in openKinds { s.inventory[k.rawValue] += 8 }; s.news = "A publisher sent you a free box of comics." }
    }

    // ------------------------------------------------------------------ what needs attention
    private func balloons() -> [Tip] {
        var t: [Tip] = []
        guard phase == .open || phase == .morning || phase == .closing else { return t }
        for b in openBays {
            let n = comicsAt(b).count
            if n < (phase == .morning ? 14 : 6), s.inventory[Kind.at(bay: b).rawValue] > 0, current != .shelf(b), !jobs.contains(.shelf(b)) { t.append(Tip(icon: .comic, p: Spot.bay(b).tip, alert: n < 2)) }
        }
        if mia == nil, line.contains(where: { $0.ready && $0.served == 0 }), !atTill, current != .till, !jobs.contains(.till) { t.append(Tip(icon: .buy, p: Spot.till.tip)) }
        for d in world.decals where d.alpha >= 1 && current != .sweep(d.id) && !jobs.contains(.sweep(d.id)) { t.append(Tip(icon: .dirt, p: V3(d.p.x, d.p.y, 6))) }
        return t
    }
    /// One thing at a time, with a hand that shows where.
    private func teach() -> String {
        world.pointer = nil
        let free = current == nil && jobs.isEmpty && !waking
        if s.level > 1, has(.shoes) > 0, s.lesson < .shop { s.lesson = .shop }          // level 2 ends the lesson, however the player got there
        switch s.lesson {
        case .shelf:
            if comicsAt(2).count >= 12 { s.lesson = .door; return hint }
            guard free else { return waking ? "Good morning, John." : "John fills the shelf." }
            world.pointer = V3(16, Spot.bayY[2], 34)
            return "Tap the empty shelf."
        case .door:
            if !world.people.contains(where: { $0 is Customer }), !waking { arrive(part: 1) }
            guard free || !jobs.contains(.door) && current != .door else { return "Here we go." }
            world.pointer = V3(258, 250, 36)
            return "Somebody is waiting outside. Tap the door!"
        case .till:
            if !atTill, current != .till, !jobs.contains(.till) { world.pointer = V3(66, 252, 30); return "Somebody comes in! Tap the checkout." }
            if !world.people.contains(where: { ($0 as? Customer)?.part == 1 }) { arrive(part: 1) }
            // something to do while the first customer chooses
            if let c = world.coins.first(where: { $0.taken < 0 }) { if c.t > 0.5 { world.pointer = c.p }; return "Coins on the floor! Tap them." }
            if report.tips == 0 { for x: Float in [96, 128, 160] { world.dropCoin(1, from: V3(x, 150, 34), toward: V2(0, -1)) }; world.sound(.chime(2)) }
            return world.people.contains { ($0 as? Customer)?.served ?? 0 > 0 } || line.contains { $0.ready } ? "John takes the money." : "They want a comic from your shelf."
        case .coin:
            guard let c = world.coins.first(where: { $0.taken < 0 }) else { s.lesson = .question; return hint }
            if !world.people.contains(where: { ($0 as? Customer)?.part == 2 }) { arrive(part: 2) }
            if c.t > 0.5 { world.pointer = c.p }
            return "They left a tip. Tap the coins!"
        case .question:
            guard let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.part == 2 }) else { arrive(part: 2); return hint }
            if c.asking != nil, !c.attended { world.pointer = V3(c.pos.x, c.pos.y, 30); return "They have a question. Tap them." }
            if c.asking == nil, c.lastBay == 2, c.count > 0 || c.score > 6 { s.lesson = .level; nextGuest = 0.5 }
            return c.asking != nil ? "John is on his way." : "Another customer."
        case .level:
            if line.contains(where: { $0.ready && $0.served == 0 }), !atTill, current != .till, !jobs.contains(.till) { world.pointer = V3(66, 252, 30); return "They want to pay. Tap the checkout." }
            if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.asking != nil && !$0.attended && !jobs.contains(.answer($0.id)) && current != .answer($0.id) }) { world.pointer = V3(c.pos.x, c.pos.y, 34); return "They have a question. Tap them." }
            if let c = world.coins.first(where: { $0.taken < 0 && $0.t > 0.8 }) { world.pointer = c.p; return "More tips. Tap the coins!" }
            return "Happy customers fill the bar. Level 2 is close!"
        case .shop: return "Tap the gadgets to see what John can buy."
        case .done: return ""
        }
    }
    private func refreshHint() {
        if s.lesson < .done, phase == .morning || phase == .open || phase == .closing { let l = teach(); if l != hint { hint = l }; return }
        world.pointer = nil
        let h: String
        switch phase {
        case .title, .evening, .night: h = ""
        case .morning:
            let low = openBays.contains { comicsAt($0).count < 12 && s.inventory[Kind.at(bay: $0).rawValue] > 0 }
            h = !world.decals.isEmpty && s.day < 4 ? "Tap the dirt to sweep it up." : low ? "The shelves have gaps." : "Everything is ready."
        case .closing: h = line.isEmpty ? "The last customers are leaving." : "Someone is still waiting at the checkout."
        case .open:
            if world.people.contains(where: { ($0 as? Customer)?.rude != nil }) { h = "Someone is being rude. Tap them." }
            else if world.people.contains(where: { let c = $0 as? Customer; return c?.asking != nil && c?.attended == false }) { h = "Someone has a question. Tap them." }
            else if mia == nil, line.contains(where: { $0.ready && $0.served == 0 }), !atTill { h = "Someone wants to pay. Tap the checkout." }
            else if openBays.contains(where: { comicsAt($0).count < 4 }) { h = openBays.contains(where: { comicsAt($0).count < 4 && s.inventory[Kind.at(bay: $0).rawValue] > 0 }) ? "A shelf is almost empty. Tap it." : "Sold out. Order more tonight." }
            else if temp > 27.5, level >= Feature.ac.level { h = owns(.ac) ? isOn(.ac) ? "It is hot today." : "It is too hot. Switch on the AC." : "It is too hot in here. An AC would help." }
            else if temp < 15.5, level >= Feature.heater.level { h = owns(.heater) ? isOn(.heater) ? "It is cold today." : "It is too cold. Switch on the heater." : "It is cold in here. A heater would help." }
            else { h = "" }
        }
        if h != hint { hint = h }
    }

    /// A tap in the store. p: store pixels.
    func tap(col: Float, row: Float) {
        guard sheet == nil, phase == .morning || phase == .open || phase == .closing else { return }
        let sc = world.scene
        // tips first: they are small, so the finger may miss a little
        if let c = world.coins.filter({ $0.taken < 0 }).map({ c in (c, simd_length(V2(col - sc.col(c.p.x, c.p.y), row + 6 - sc.row(c.p.x, c.p.y, c.p.z)))) }).filter({ $0.1 < 18 }).min(by: { $0.1 < $1.1 }) { return collect(c.0.id, tapped: true) }
        var best: (Float, Job)?
        for p in world.people {
            guard let c = p as? Customer, c.asking != nil || c.rude != nil else { continue }
            let dx = abs(col - sc.col(c.pos.x, c.pos.y)), dy = sc.row(c.pos.x, c.pos.y, 0) - row
            if dx < 17, dy > -8, dy < 82 { let j: Job = c.rude != nil ? .confront(c.id) : .answer(c.id); if best == nil || dx < best!.0 { best = (dx, j) } }
        }
        if best == nil {
            for d in world.decals {
                let q = simd_length(V2(col - sc.col(d.p.x, d.p.y), (row + 8 - sc.row(d.p.x, d.p.y, 0)) * 0.8))
                if q < 17, best == nil || q < best!.0 { best = (q, .sweep(d.id)) }
            }
        }
        if let best { return add(best.1) }
        if phase == .morning {                                          // the door is mostly glass, so the whole opening counts
            let y = 256 - (col + Float(sc.d.c0 - sc.d.ox + sc.d.oy)), z = (256 + y + Float(sc.d.ox + sc.d.oy)) / 2 - row - Float(sc.d.g + sc.d.r0)
            if y > 210, y < 292, z > -4, z < 86 { return add(.door) }
        }
        for (dx, dy) in [(0, 0), (4, 0), (-4, 0), (0, 4), (0, -4), (8, 0), (-8, 0), (0, 8), (0, -8)] {
            let x = Int(col) + dx, y = Int(row) + dy
            guard x >= 0, y >= 0, x < sc.W, y < sc.H, sc.zone[y * sc.W + x] > 0, let spot = Spot(rawValue: Int(sc.zone[y * sc.W + x]) - 1) else { continue }
            switch spot {
            case .inventory:
                let k = openKinds.filter { s.inventory[$0.rawValue] > 0 }.min { onShelf($0) < onShelf($1) }
                if let k { add(.shelf(k.bay)) } else { show("The back room is empty.") }
            case .till: add(.till)
            case .door: if phase == .morning { add(.door) } else { ripple(col, row) }
            default: add(.shelf(spot.bay!))
            }
            return
        }
        ripple(col, row)
    }
    private func ripple(_ c: Float, _ r: Float) { let p = world.scene.ground(col: c, row: r); world.rings.append(Ring(p: p, radius: 12, color: V3(0.6, 0.64, 0.7))) }

    // ------------------------------------------------------------------ the store runs by itself (title picture, and long test runs)
    func demo() {
        phase = .open; autopilot = true; curtain = 1; curtainGoal = 0
        for k in Kind.allCases { s.inventory[k.rawValue] = 40 }
        s.gadgets = ["shoes": 3, "strength": 1, "magnet": 1, "robot": 1, "tie": 1]; gearUp()          // the title picture shows what is to come
        clock = 40; nextGuest = 0.2
        john.pos = V2(44, 258)
        for _ in 0..<3 { arrive() }
        phase = .title
    }
    /// Keeps the title picture going without touching the saved game.
    func demoBeat(_ dt: Float) { guard phase == .title, autopilot else { return }; nextGuest -= dt; if nextGuest < 0 { nextGuest = Float.random(in: 6...11); if world.people.count < 8 { arrive() } } }
    #if DEBUG
    /// Test runs answer cards and end the evening by themselves.
    func autoCards(_ dt: Float) {
        guard autopilot, phase != .title, sheet != nil || phase == .evening else { cardT = 0; return }
        cardT += dt
        guard cardT > 4 else { return }
        cardT = 0
        switch sheet {
        case .question(let q)?: recommend(q.answer)
        case .rude?: deal(throwOut: true)
        case .chapter?, .shop?: sheet = nil
        case .gift?: acceptGift()
        case nil: sleep()
        }
    }
    @ObservationIgnored private var cardT: Float = 0
    #endif
    private func autoThink() {
        if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.rude != nil && !$0.confronted }) { return jobs.append(.confront(c.id)) }
        if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.asking != nil && !$0.attended }) { return jobs.append(.answer(c.id)) }
        if mia == nil, line.contains(where: { $0.ready }), !atTill { return jobs.append(.till) }
        let low = openBays.filter { comicsAt($0).count < 9 && s.inventory[Kind.at(bay: $0).rawValue] > 0 }.min { comicsAt($0).count < comicsAt($1).count }
        if let low, line.isEmpty || comicsAt(low).count < 3 { return jobs.append(.shelf(low)) }
        if let d = world.decals.first { return jobs.append(.sweep(d.id)) }
        if !atTill, mia == nil { return jobs.append(.till) }
        if phase == .morning { return jobs.append(.door) }
    }
}
