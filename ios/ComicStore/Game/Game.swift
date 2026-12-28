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
    var layout = Layout()                          // where everything stands
    var figures = 0, shown = 0, figureOrder = 0    // action figures in the back room, on the shelf, on the truck
    var island: [Int] = []                         // the comics on the middle shelf, by kind
    var testing = false                            // changed with the tester menu
    var back: [Int] = [], caught = 0               // days when somebody comes back to say sorry
    var team: [String: Int] = [:], resting: Set<String> = []           // how many days everybody has worked here, and who has the day off
    var wear: [String: Float] = [:], broken: Set<String> = []          // how tired the robots are, and which ones wait for a repair
    var cat = false, can = 0                       // the store cat, and how full the hungry bin is
    var show: String?, nextShow = 0, shows = 0     // the theme day of tomorrow, and the first day for the next one
    var looks: [String] = [], look = Style.home.rawValue               // decorations that stayed, and what the store wears on a normal day
    var pages = 0, told: Set<String> = []          // pages of the torn comic, and cards that only come once
    var rare = 0, parcels = 0                      // first issues in the glass case, orders from the internet
    var buzz: Float = 0                            // how much people talk about the store. It fades a little every day
    var aim: Aim?, aims = 0                        // the small goal of the day, and how many in a row
    var events: [String] = []                      // what happened in the last days, so nothing comes twice
    var picks: [String] = []                       // what the shop offers. Empty: everything. Otherwise it begins with "-"
    var diary: [DayLog] = []                       // the last two weeks, for the director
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
        get(.layout, &layout); get(.figures, &figures); get(.shown, &shown); get(.figureOrder, &figureOrder); get(.island, &island); get(.testing, &testing); get(.back, &back); get(.caught, &caught)
        get(.team, &team); get(.resting, &resting); get(.wear, &wear); get(.broken, &broken); get(.cat, &cat); get(.can, &can); get(.nextShow, &nextShow); get(.shows, &shows); get(.looks, &looks); get(.look, &look)
        get(.pages, &pages); get(.told, &told); get(.rare, &rare); get(.parcels, &parcels); get(.buzz, &buzz); get(.aims, &aims); get(.events, &events); get(.picks, &picks); get(.diary, &diary)
        show = try? c.decodeIfPresent(String.self, forKey: .show); aim = try? c.decodeIfPresent(Aim.self, forKey: .aim)
        if stars["cashier"] != nil { stars["cashier"] = nil; team[Staff.mia.rawValue] = 0 }          // Mia was a piece of furniture once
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
    var visitors = 0, buyers = 0, sales = 0, spent: Float = 0, xp = 0, ordered = 0, lost = 0, levels = 0, comics = 0, tips = 0, stolen = 0, jams = 0, toys = 0
    var profit: Int { sales + tips - Int(spent.rounded()) }
    var mood: Float { visitors == 0 ? 0 : Float(xp) / Float(visitors) }
}

struct Moment: Identifiable { let id = UUID(); let time: Float, weight: Float, topic: String, photo: Bitmap, caption: String, shout: String? }

@Observable final class Game {
    enum Phase { case title, morning, open, closing, evening, night }
    enum Job: Equatable { case fetch(Int), shelf(Int), till, sweep(Int), answer(Int), confront(Int), door, figures, island, repair(Gadget), fix(Int), comfort(Int), pet, page(Int), use(Layout.Piece), tidy(Int), find(Int), check(Int) }
    enum Sheet: Equatable { case question(Question), rude(Int), watch(Int), chapter(Int), shop, gift(Gadget), card(Letter), check(Return) }

    // what the screen shows
    var phase = Phase.title
    var s: Save
    var minutes = 9 * 60              // the clock on the wall
    var dayPart: Float = 0
    var report = DayReport()
    var moments: [Moment] = []
    var hint = ""
    var degrees = 20
    var streak = 0                    // happy customers in a row
    var rush = 0                      // seconds left of the busiest minute of the day
    var sheet: Sheet?
    var paused = false
    var fast = false
    var curtain: Float = 1            // 1 = the lights are out
    var toast: String?

    // what happens underneath
    @ObservationIgnored let world = World()
    @ObservationIgnored var john: Person!
    @ObservationIgnored var team: [Staff: Worker] = [:]
    @ObservationIgnored var bots: [Gadget: Bot] = [:]
    @ObservationIgnored var kitty: Bot?
    @ObservationIgnored var trouble: [Trouble] = []                 // what broke, leaks or fell down
    @ObservationIgnored var plans: [Happening] = []                     // what else will happen today
    @ObservationIgnored var lastPlan: Float = -99
    @ObservationIgnored var mess: Float = 0
    @ObservationIgnored var strays: [Stray] = []                    // comics that customers did not put back
    @ObservationIgnored var carried: [Int: Kind] = [:]              // and those in the hands of John and his team
    @ObservationIgnored var lastReturn: Float = -99
    @ObservationIgnored var stockUsers: Set<Int> = []               // who is in the back room
    @ObservationIgnored var once: Set<String> = []                  // things that work once a day
    @ObservationIgnored var copies = 0
    @ObservationIgnored var tokens = 0
    @ObservationIgnored var stuckGame = false
    @ObservationIgnored var onStage: Float = 0
    @ObservationIgnored var boost: Float = 0
    @ObservationIgnored var crowded: Float = 0
    @ObservationIgnored var slow: Float = 0
    @ObservationIgnored var slowRest: Float = 0
    var slowLeft = 0                               // seconds, for the button
    var slowWait = 0
    var dark = false                               // the fuse is out
    @ObservationIgnored var tomorrow = ""           // what the newspaper will say
    @ObservationIgnored var jobs: [Job] = []
    @ObservationIgnored var current: Job?
    @ObservationIgnored var lines: [[Customer]] = [[], []]          // both checkouts
    var line: [Customer] { get { lines[0] } set { lines[0] = newValue } }
    @ObservationIgnored var chairs: [Int?] = [nil, nil]
    @ObservationIgnored var spots: [Int: Int] = [:]
    @ObservationIgnored var box: (kind: Kind, n: Int)?
    @ObservationIgnored var toyBox = 0
    @ObservationIgnored var mixed: [Int] = []               // comics for the middle shelf, on the way
    @ObservationIgnored var clock: Float = 0
    @ObservationIgnored var nextGuest: Float = 2
    @ObservationIgnored var purse: Float = 0
    @ObservationIgnored var temp: Float = 20
    @ObservationIgnored var celebrate = 0
    @ObservationIgnored var curtainGoal: Float = 0
    @ObservationIgnored var toastT: Float = 0
    @ObservationIgnored var jobT: Float = 0
    @ObservationIgnored var rushT: Float = 0
    @ObservationIgnored var rushed = false
    @ObservationIgnored var chain = 0                       // coins picked up one right after the other
    @ObservationIgnored var lastCoin: Float = -9
    @ObservationIgnored var starter: (bay: Int, crate: Thing)?                 // the box that already stands at the shelf on the first morning
    @ObservationIgnored var waking = false                  // John comes down the stairs, nobody sent him
    @ObservationIgnored var strolling = false                    // and has a look at his store
    @ObservationIgnored var autopilot = false
    #if DEBUG
    @ObservationIgnored var slowness: Float = 0          // test runs with a player who needs time to think
    @ObservationIgnored var lastThought: Float = 0
    @ObservationIgnored var frames: [[Float]] = [[], []]          // see timeFrame
    @ObservationIgnored var lastFrame = 0.0
    @ObservationIgnored var directCost: [Float] = []
    @ObservationIgnored var lateFrames: [[Double]] = []
    #endif
    @ObservationIgnored var speedUp: Float = 1
    @ObservationIgnored var haptic: (Bool) -> Void = { _ in }
    @ObservationIgnored let file: URL?

    // places in the store. They follow the floor plan.
    @ObservationIgnored var readSpots: [V3] = []
    @ObservationIgnored var queueSpots: [V2] = []
    @ObservationIgnored var queueSpots2: [V2] = []
    @ObservationIgnored var fronts: [Layout.Piece: V3] = [:]
    @ObservationIgnored var posts: [Staff: V3] = [:]
    @ObservationIgnored var figureFront = V3.zero
    var flow = Flow()
    var planning = false                        // the floor plan is open
    var tester = false                          // the tester menu is open
    var choosing = false                        // the director looks for something John could buy
    var directorSays = ""                       // only for the tester menu
    @ObservationIgnored let director = Director()
    @ObservationIgnored var habits = Habits()                     // what gets too little attention. See Habits.swift
    @ObservationIgnored var today = DayLog()
    @ObservationIgnored var pulse: [(t: Float, money: Int, xp: Int)] = []          // income and XP, every five seconds
    @ObservationIgnored var lostLately = 0
    @ObservationIgnored var lostBefore = 0
    @ObservationIgnored var lostNow = 0
    @ObservationIgnored var lastSecond = 0
    @ObservationIgnored var islandFronts: [V3] = []
    @ObservationIgnored var islandTurn = 0
    @ObservationIgnored var tableFront: V3?
    @ObservationIgnored var polish = 0                      // what the team got ready before the store opened
    @ObservationIgnored var toys: Thing?
    @ObservationIgnored var tableToys: Thing?
    @ObservationIgnored var covers: [Thing?] = [nil, nil, nil]
    /// Both ends of the street. The rooms in front of the store push one of them away.
    var exits: [V2] { let d = s.layout.deep; return [V2(304, -76), V2(312, -76), V2(304, 326 + d), V2(312, 326 + d)] }

    init(file: URL?) {
        self.file = file
        if let file, let d = try? Data(contentsOf: file), let q = try? JSONDecoder().decode(Save.self, from: d) { s = q } else { s = Save() }
        john = Person(world, look: Cast.john, at: V2(44, 258), yaw: 0, speed: 72)
        world.people.append(john)
        restore()
        john.pos = tillStand
    }
    func restore() {
        s.layout.wall = min(s.layout.wall, wallMost); s.layout.back = min(s.layout.back, backMost)
        buildRooms()
        if problem(with: s.layout) != nil { tidyAll() }                // a plan that no longer fits
        furnish()
        world.decals = s.dirt.map { Decal(id: world.nextID(), kind: Int($0[2]), p: V2($0[0], $0[1])) }
        gearUp()
        muster()
        if s.cat { bringCat() }
        temp = Float(outside)
        degrees = Int(temp)
    }
    func save() {
        s.shelves = world.scene.comics
        s.dirt = world.decals.map { [$0.p.x, $0.p.y, Float($0.kind)] }
        let out = strays.map(\.kind) + carried.values          // in the saved game, what lies around is back in its box
        for k in out { s.inventory[k.rawValue] += 1 }
        write()
        for k in out { s.inventory[k.rawValue] -= 1 }
    }
    /// Writes the numbers as they are, without a look at the store on the screen.
    func write() {
        guard let file else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let d = try? JSONEncoder().encode(s) { try? d.write(to: file, options: .atomic) }
    }
    var hasSave: Bool { file.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }
    func toggleSound() { s.sound.toggle() }
    func startOver() {
        let on = s.sound
        s = Save(); s.sound = on
        #if DEBUG
        s.testing = parked                         // a new game during a test is still part of the test
        #endif
        write()                                    // the title picture has its own full shelves
    }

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
    var boxSize: Int { [8, 11, 14, 16, 16][has(.strength)] }
    var handful: Int { [4, 4, 6, 8, 8][has(.strength)] }                       // comics John puts on the shelf at once
    var hands: Float { [1, 1.3, 1.45, 1.6, 2.4][has(.strength)] }
    /// Everything is a little quicker in the first levels.
    var tempo: Float { level < 6 ? 1.2 : 1 }
    var patienceFactor: Float { [1, 1.4, 1.8, 2.4][has(.tie)] * (isOn(.music) ? 1.2 + 0.08 * Float(stars(.music)) : 1) }
    var costPerMinute: Float { Plan.rent + Feature.allCases.filter(isOn).reduce(0) { $0 + ($1 == .space ? Plan.spaceRent[s.layout.wall] : $1 == .space2 ? 2 * Float(s.layout.back) : $1.cost(stars: stars($1))) } + wages }
    var islandRoom: Int { Furniture.covers(max(1, stars(.island))).count * islands.count }
    /// How many figures fit on the shelf, and on the table in the figure room.
    var figureShelf: Int { owns(.figures) ? Furniture.places(stars(.figures)).count : 0 }
    var figureRoom: Int { figureShelf + (owns(.figures) && owns(.figureRoom) ? Furniture.table.count : 0) }
    var outside: Float { let (a, b) = season.temp; return a + (b - a) * sin(min(1, dayPart * 1.15) * .pi) }
    func comicsAt(_ b: Int) -> [Int] { world.scene.comics[b].indices.filter { world.scene.comics[b][$0] } }
    func onShelf(_ k: Kind) -> Int { comicsAt(k.bay).count + s.island.filter { $0 == k.rawValue }.count }
    /// The part of the shelf John works at or is about to.
    var workBay: Int { if case .shelf(let b)? = current { return b }; if current == nil, case .shelf(let b)? = jobs.first { return b }; return -1 }
    /// Somebody fills this part right now, or it fell down.
    func working(_ b: Int) -> Bool { b >= 0 && (b == workBay || team.values.contains { $0.job == .shelf(b) } || bots[.stacker]?.bay == b || trouble.contains { $0.bay == b }) }
    var atTill: Bool { simd_distance(john.pos, tillStand) < 4 && !john.moving }
    var atTill2: Bool { owns(.till2) && simd_distance(john.pos, counter(1).stand) < 4 && !john.moving }
    /// The next thing to save for: the cheapest one in the shop, or the first one that comes.
    var goal: (gadget: Gadget, step: Gadget.Step)? {
        let every = Gadget.allCases.compactMap { g in g.next(after: has(g)).map { (gadget: g, step: $0) } }, all = every.filter { $0.step.level > level || offered(.gadget($0.gadget)) }
        return all.filter { $0.step.level <= level }.min { $0.step.price < $1.step.price } ?? all.min { ($0.step.level, $0.step.price) < ($1.step.level, $1.step.price) }
    }
    func canBuy(_ g: Gadget) -> Bool { g.next(after: has(g)).map { $0.level <= level && s.cash - orderCost >= $0.price } ?? false }
    /// Puts on what John owns.
    func gearUp() {
        let k = has(.shoes)
        john.topSpeed = 76 * [1, 1.28, 1.48, 1.78, 2.15, 2.5][k] * (boost > 0 ? 1.3 : 1)
        john.grip = [1, 1.2, 1.35, 1.6, 2, 2.6][k]
        john.canFly = has(.cap) > 0
        var l = Cast.john
        if has(.suit) > 0 { l.top = .from(0x2a6cc0); l.legs = .from(0x30497d) }
        l.gear = Gear(shoes: k, strength: has(.strength), cap: has(.cap), tie: has(.tie), specs: has(.specs), arm: has(.arm), magnet: has(.magnet), tools: has(.tools), watch: has(.watch), suit: has(.suit))
        if l.gear != john.fig.look.gear { john.fig.look = l }
        parkBots()
    }
    func buy(_ g: Gadget) {
        guard canBuy(g), let q = g.next(after: has(g)) else { haptic(false); return }
        s.cash -= q.price; note(bought: q.name); s.picks.removeAll { $0 == Offer.gadget(g).key }
        world.sound(.coin)
        putOn(g, q)
    }
    func putOn(_ g: Gadget, _ q: Gadget.Step) {
        s.gadgets[g.rawValue] = has(g) + 1
        gearUp(); haptic(false); world.sound(.gift)
        let p = bots[g]?.body.p ?? john.pos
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
        guard !paused, !tester else { return }
        var left = min(0.05, real) * (sheet == nil ? (fast && (phase == .open || phase == .closing) ? 2.2 : 1) : 0.06) * speedUp
        while left > 0.00001 { let d = min(left, 0.034); left -= d; step(d) }
        curtain += clamp(curtainGoal - curtain, -real * 1.5, real * 1.2)
        if toast != nil { toastT -= real; if toastT <= 0 { toast = nil } }
    }
    func step(_ dt: Float) {
        let calm = slowly(dt)                                          // time as everybody else sees it
        world.update(dt)
        if phase == .open || phase == .closing { business(calm) }
        if john.script.isEmpty { think() } else { jobT += dt }
        for w in Staff.allCases { if let p = team[w], p.script.isEmpty { work(p, dt) } }
        gather(dt)
        for b in Gadget.allCases { if let r = bots[b] { run(r, dt) } }
        if let kitty { purr(kitty, dt) }
        if phase == .open || phase == .closing { happenings(calm) }
        direct(calm)
        mend(dt)
        climate(calm)
        world.showTips(balloons(), dt)
        world.marks = ([waking ? nil : current] + jobs).compactMap { $0 }.enumerated().compactMap { i, j in place(j).map { Mark(p: $0, first: i == 0) } }
        if case .question? = sheet { world.pointer = nil } else if case .rude? = sheet {} else if case .watch? = sheet {} else if case .card? = sheet { world.pointer = nil } else { refreshHint() }
    }
    func climate(_ dt: Float) {
        var goal = max(outside, season == .winter ? 9 : -99)
        if season == .winter || season == .autumn { goal += season == .autumn ? 5 : 0 }
        // both do what they are told, also when it makes no sense
        if isOn(.ac), !dark { goal = outside > 22 ? max(21, goal - 9 - 3 * Float(stars(.ac))) : goal - 7 }
        if isOn(.heater), !dark { goal = outside < 18 ? min(22, goal + 10 + 3 * Float(stars(.heater))) : goal + 7 }
        if owns(.thermo), phase == .open || phase == .morning {
            for (f, want) in [(Feature.ac, outside > 25), (.heater, outside < 15)] where owns(f) && isOn(f) != want && !(isOn(f) && f == .ac && outside > 24) && !(isOn(f) && f == .heater && outside < 16) { flip(f, want) }
        }
        temp += (goal - temp) * min(1, dt * 0.05)
        let d = Int(temp.rounded())
        if d != degrees { degrees = d }
    }
    /// + 0.5 when it is nice, down to - 2.4
    var comfort: Float { temp > 27 ? -min(2.4, (temp - 27) * 0.45) : temp < 16 ? -min(2.4, (16 - temp) * 0.4) : 0.4 }
    /// The AC in winter, or the heater in summer.
    var silly: Feature? { isOn(.ac) && outside < 21 && temp < 16 ? .ac : isOn(.heater) && outside > 18 && temp > 27 ? .heater : nil }
    func flip(_ f: Feature, _ on: Bool) { if on { s.off.remove(f.rawValue) } else { s.off.insert(f.rawValue) }; furnish() }

    func business(_ step: Float) {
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
            nextGuest -= step * (directed ? director.flow : 1)
            if directed { director.expected += step / 60 * perMinute }
            if nextGuest <= 0 {
                nextGuest = 60 / perMinute * Float.random(in: 0.6...1.4)
                if world.people.lazy.filter({ $0 is Customer || $0.leader is Customer }).count < Plan.guests(level) - 1 + (s.layout.wall + 1) / 2 + s.layout.back / 3 + s.layout.built.count { arrive() }
            }
            if dayPart > 0.3, let i = s.back.firstIndex(where: { $0 <= s.day }) { s.back.remove(at: i); let c = arrive(sorry: true); show("\(c.sort.name) from the other day is back.") }
            if !directed, !rushed, dayPart > 0.52, level > 1 { startRush() }
            if rushT > 0 { rushT -= dt; director.rushLeft -= dt }
            let left = max(0, Int(rushT.rounded(.up)))
            if left != rush { rush = left }
            if clock >= Plan.dayLength(s.day) { closeUp() }
        } else if !world.people.contains(where: { $0 is Customer || $0 is Pupil }) { evening() }
    }
    func powerCut() {
        guard let f = Feature.allCases.filter({ $0.hasSwitch && isOn($0) }).max(by: { $0.perMinute < $1.perMinute }) else { return }
        toggle(f)
        show("No money left. The \(f.name) switched itself off.")
    }
    func show(_ t: String) { toast = t; toastT = 3.6 }

    /// The two people from the first lesson.
    func arrive(part: Int) {
        let c = Customer(self, part == 1 ? .student : .office, at: part == 1 ? V2(300, 262) : V2(304, 276))
        c.part = part; c.topSpeed *= part == 1 ? 1.5 : 1.35; c.fade = 0
        world.people.append(c)
        report.visitors += 1
        if phase == .open { c.visit() }                                // before that they wait in front of the door
    }
    @discardableResult func arrive(sorry: Bool = false, alone: Bool = false) -> Customer {
        var odds: [Customer.Sort] = [.student, .student, .collector, .skater, .office]
        if level >= 5, !sorry, !alone { odds.append(.parent) }
        let e = exits.randomElement()!, c = Customer(self, (directed && !sorry ? director.draw(Customer.Sort.allCases.filter(odds.contains)) : nil) ?? odds.randomElement()!, at: e)
        c.fade = 0
        if let day = showToday, Float.random(in: 0..<1) < 0.62 { c.fig.look = Cast.costume(c.fig.look, day) }
        world.people.append(c)
        if c.sort == .parent {
            let k = Person(world, look: Cast.kid(), at: e, yaw: 180, speed: 46)
            k.leader = c; k.fade = 0; c.kid = k
            world.people.append(k)
        }
        report.visitors += 1
        if sorry { c.regrets = true }
        c.score += min(0.8, 0.08 * Float(polish)) * max(0, 1 - dayPart * 2)          // a store that is ready makes a good first impression
        if !sorry, level >= Feature.space.level, c.sort != .parent, !alone, phase != .title {
            // one of them has a plan, and somebody else only looks as if
            let busy = world.people.contains { ($0 as? Customer).map { $0 !== c && ($0.thief || $0.nervous) } ?? false }
            let r = Float.random(in: 0..<1)
            if !busy { if r < 0.075 { c.thief = true } else if r < 0.145 { c.nervous = true } }
        }
        if comfort < -0.8, Float.random(in: 0..<1) < 0.4 { c.feels = temp > 20 ? .hot : .cold }
        note(visit: c); director.sent += 1
        c.visit()
        return c
    }

    // ------------------------------------------------------------------ what customers need from the store
    func takeComic(_ b: Int, _ k: Int) { world.scene.setComic(b, k, false); s.shelves[b][k] = false }
    func returnComic(_ b: Int, _ k: Int) { if world.scene.comics[b][k] { returnToStock(Kind.at(bay: b), 1) } else { world.scene.setComic(b, k, true); s.shelves[b][k] = true } }
    func returnToStock(_ k: Kind, _ n: Int) { s.inventory[k.rawValue] += n }
    /// One more for the pile: the same kind first.
    func takeAny(_ k: Kind) -> Kind? {
        for q in [k] + openKinds.shuffled() { let have = comicsAt(q.bay); if !working(q.bay), let i = have.randomElement(), have.count > 2 { takeComic(q.bay, i); return q } }
        return nil
    }
    func wear(_ k: Kind) {
        let p: Float = (isOn(.reading) ? 0.16 : 0.08) * (has(.robot) > 1 && !s.broken.contains(Gadget.robot.rawValue) ? 0.35 : 1)
        if Float.random(in: 0..<1) < p { s.worn = min(40, s.worn + 1) }
    }
    func sellWorn() { s.worn -= 1 }
    func freeChair() -> Int? { guard owns(.reading) else { return nil }; return chairs.indices.filter { chairs[$0] == nil }.randomElement() }
    func chairAt(_ i: Int) -> V2 { V2(76 + Float(i) * 27, 15) + world.scene.layout[.chairs] }
    func takeSpot(_ c: Customer) -> Int { let k = readSpots.indices.filter { !spots.values.contains($0) }.randomElement() ?? Int.random(in: 0..<readSpots.count); spots[c.id] = k; return k }
    func leaveSpot(_ c: Customer) { spots[c.id] = nil }
    func dropDirt(near p: V2, _ kind: Int? = nil, most: Int = 7) {
        guard world.decals.count < most else { return }
        // the hungry bin gets some of it
        if owns(.can), s.can < canRoom, Float.random(in: 0..<1) < 0.3 + 0.12 * Float(stars(.can)) { return feedCan() }
        if kind != nil { let q = p + V2(Float.random(in: -14...14), Float.random(in: -14...14)); if world.scene.isFree(at: q), world.scene.isFree(at: q + V2(-14, 0)) { world.addDirt(at: q, kind); return } }
        let far = Bool.random() ? call().flatMap(room(at:)) : nil          // where John has not been
        for i in 0..<20 { let e = world.scene.layout.edge, q = i < 8 && far != nil ? far! + V2(.random(in: -20...20), .random(in: -20...20)) : V2(Float.random(in: 64...max(214, e - 10)), Float.random(in: 40...262)); if world.scene.isFree(at: q), world.scene.isFree(at: q + V2(-14, 0)), q.x < e - 8 || q.y > 214 { world.addDirt(at: q, kind); return } }
    }
    func emptyShelf(_ c: Customer) { report.lost += 1; today.empty += 1; c.missed = true; capture("empty", 2.2, c.pos, ["Nothing left on the shelf.", "An empty shelf. Again.", "\(c.sort.name) came for \(c.kind.name.lowercased()). There was none."].randomElement()!, "?!") }
    // ------------------------------------------------------------------ action figures
    func takeFigure() -> Bool { guard s.shown > 0 else { return false }; s.shown -= 1; showFigures(); return true }
    func returnFigure() { if s.shown < figureRoom { s.shown += 1; showFigures() } else { s.figures += 1 } }
    /// The things on the two new shelves are drawn on top of them, so they can come and go.
    func showFigures() {
        func show(_ t: inout Thing?, _ on: Bool, _ k: Thing.Kind, _ p: V2, _ yaw: Float) {
            guard on else { if let old = t { world.things.removeAll { $0 === old }; t = nil }; return }
            if t == nil { t = Thing(k, p, yaw: yaw) }
            t!.kind = k; t!.p = p
            if !world.things.contains(where: { $0 === t }) { world.things.append(t!) }
        }
        // the shelf and the table empty and fill together
        let onTable = figureRoom > figureShelf ? min(figureRoom - figureShelf, s.shown * (figureRoom - figureShelf) / max(1, figureRoom)) : 0, l = world.scene.layout
        show(&toys, owns(.figures), .figures(min(figureShelf, s.shown - onTable), stars(.figures)), world.scene.showcase, 90)
        show(&tableToys, figureRoom > figureShelf, .table(onTable + max(0, s.shown - onTable - figureShelf)), l.area(.table).center, 90)
        let n = islands.count
        for (k, q) in Layout.Piece.islands.enumerated() { show(&covers[k], k < n, .covers(k < n ? s.island.enumerated().filter { $0.offset % n == k }.map(\.element) : [], stars(.island)), l.area(q).center, 0) }
    }
    /// One more comic from the middle shelf.
    func takeFromIsland() -> Kind? { guard let k = s.island.popLast() else { return nil }; showFigures(); return Kind(rawValue: k) }
    /// Where somebody can stand to look at the middle shelf.
    func besideIsland() -> V3 {
        guard let q = islands.randomElement() else { return .zero }
        let c = world.scene.layout.area(q).center
        return Self.aroundIsland.shuffled().map { V3(c.x + $0.x, c.y + $0.y, $0.z) }.first { q in world.scene.isFree(at: V2(q.x, q.y)) && !world.people.contains { !$0.moving && simd_distance($0.pos, V2(q.x, q.y)) < 14 } } ?? islandFronts[0]
    }
    /// The boxes go to one shelf after the other.
    func nextIsland() -> V3 { islandTurn += 1; return islandFronts.isEmpty ? .zero : islandFronts[islandTurn % islandFronts.count] }
    /// Where somebody looks at figures: at the shelf, or at the table.
    func figurePlace() -> V3 { if let t = tableFront, Bool.random() { return t }; return figureFront }
    /// Somebody went out with things in the bag.
    func robbed(_ c: Customer) {
        report.stolen += c.lootWorth
        world.float(V3(262, 250, 60), "-$\(c.lootWorth)", 0xff9a8a); world.sound(.alarm); haptic(false)
        capture("thief", 4.4, c.pos, "\(c.sort.name) left with $\(c.lootWorth) in the bag. Nobody paid.", "HEY!")
        show("Somebody left without paying. $\(c.lootWorth) is gone.")
    }
    func jammed(_ c: Customer) {
        report.jams += 1
        capture("jam", 3 + Float(min(6, report.jams)) * 0.2, c.pos, "Nobody gets through here.", "AFTER YOU. NO, YOU.")
    }
    func gaveUp(_ c: Customer) { report.lost += 1; today.waits.append(Int(world.time - (c.since ?? world.time))); capture("gaveup", 4, c.pos, "\(c.sort.name) waited too long and left.", "FORGET IT!") }

    /// Every customer leaves with a satisfaction from 0 to 10, and that number is the XP.
    func scored(_ c: Customer) {
        let dirt = Float(world.decals.count)
        var v = c.score + (dirt == 0 ? 0.7 : -min(2.4, dirt * 0.55)) + comfort + (isOn(.music) ? 0.4 : 0) + (s.cat ? 0.3 : 0) + (has(.suit) > 0 ? 0.3 : 0) + (dark ? -1 : 0) - min(0.8, Float(strays.count) * 0.25)
        v = clamp(v.rounded(), 0, 10)
        let n = Int(v)
        report.xp += n; s.served += 1
        if n >= 7 { streak += 1; s.bestStreak = max(s.bestStreak, streak); if streak % 5 == 0 { world.float(V3(250, 250, 84), "\(streak) HAPPY IN A ROW", 0xffd84a); world.sound(.good) } } else if n < 5 { streak = 0 }
        if c.bought { report.buyers += 1 }
        world.float(V3(262, 250, 60), "+\(n)", n >= 7 ? 0x9be08a : n >= 4 ? 0xffe07a : 0xff9a8a)
        c.say(n >= 9 ? .love : n >= 6 ? .happy : n >= 4 ? .soso : .angry, 2, alert: n < 4)
        progress(.happy, n >= 8 ? 1 : 0); progress(.row, streak, total: true)
        if n >= 9 { capture("happy", 3 + v * 0.1, c.pos, "\(c.sort.name) went home smiling.", "BEST STORE EVER") }
        gain(n)
        c.farewell(n)
    }
    func gain(_ n: Int) {
        s.xp += n
        while s.xp >= Plan.need(s.level), s.level < 100 {
            s.xp -= Plan.need(s.level); s.level += 1; celebrate += 1; report.levels += 1
            let gift = Plan.bonus(s.level); s.cash += gift; report.tips += gift
        }
        // after the last level every full bar still brings something
        if s.level >= 100, s.xp >= Plan.need(100) { s.xp -= Plan.need(100); s.cash += 1000; report.tips += 1000; world.sound(.level); confetti(john.pos); show("Another full bar! Fans from everywhere send $1000.") }
    }

    // ------------------------------------------------------------------ tips
    func tip(from c: Customer) {
        guard c.score >= 5.2 || c.part > 0 else { return }
        let n = min(6, (c.part > 0 ? 2 : (c.score >= 7.5 ? 2 : 1) + (streak >= 5 ? 1 : 0) + (has(.magnet) > 1 ? 1 : 0) + (has(.barista) > 1 && c.tea ? 1 : 0)) * (rushT > 0 ? 2 : 1)), o = counter(c.desk)
        for _ in 0..<(c.role == .rich || c.role == .alien ? 9 : n) { world.dropCoin(coinValue * (c.role == .rich ? 2 : 1), from: V3(o.coin.x, o.coin.y, 26), toward: o.out) }
        for c in world.coins.filter({ $0.taken < 0 }).dropLast(16) { collect(c.id, tapped: false) }
    }
    func collect(_ id: Int, tapped: Bool) {
        guard let i = world.coins.firstIndex(where: { $0.id == id && $0.taken < 0 }) else { return }
        let c = world.coins[i]
        world.coins[i].taken = 0; world.coins[i].pull = !tapped
        s.cash += c.value; report.tips += c.value; progress(.tips, c.value); today.coins += 1
        chain = world.time - lastCoin < 1.4 ? min(7, chain + 1) : 0; lastCoin = world.time
        world.sound(.chime(chain))
        if tapped { haptic(true) }
        world.float(c.p + V3(0, 0, 14), "+$\(c.value)", 0xffe07a)
        world.spark(c.p + V3(0, 0, 6), 5, [0xffd84a, 0xfff3c0], up: 40, out: 20, size: 1.3)
        if s.lesson == .coin { s.lesson = .question }
    }
    /// John picks up what he walks over. The magnet reaches further.
    func gather(_ dt: Float) {
        guard !world.coins.isEmpty else { return }
        let far: Float = [15, 95, 2000, 2000][has(.magnet)], hand = V3(john.pos.x, john.pos.y, 28)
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

    // ------------------------------------------------------------------ pictures for the comic page
    func capture(_ topic: String, _ weight: Float, _ p: V2, _ caption: String, _ shout: String? = nil) {
        guard phase == .open || phase == .closing else { return }
        if let i = moments.firstIndex(where: { $0.topic == topic }) { if moments[i].weight >= weight && Float.random(in: 0..<1) < 0.7 { return }; moments.remove(at: i) }
        moments.append(Moment(time: clock + (phase == .closing ? 999 : 0), weight: weight, topic: topic, photo: world.photo(center: p), caption: caption, shout: shout))
    }
    /// The four strongest moments, in the order they happened.
    var page: [Moment] { Array(moments.sorted { $0.weight > $1.weight }.prefix(4)).sorted { $0.time < $1.time } }

    // ------------------------------------------------------------------ John
    func place(_ j: Job) -> V2? {
        switch j {
        case .fetch: return V2(136, 18)
        case .shelf(let b): return world.scene.bay(b) + V2(40, 7)
        case .till: return tillStand
        case .figures: return V2(figureFront.x, figureFront.y)
        case .island: return islandFronts.first.map { V2($0.x, $0.y) }
        case .door: return V2(228, 250)
        case .sweep(let i): return world.decals.first { $0.id == i }?.p
        case .repair(let g): return bots[g]?.body.p
        case .fix(let i): return trouble.first { $0.id == i }?.p
        case .page(let i): return world.things.first { $0.tag == i }?.p
        case .use(let p): return p == .till2 ? counter(1).stand : fronts[p].map { V2($0.x, $0.y) }
        case .tidy(let i): return strays.first { $0.id == i }?.thing.p
        case .answer, .confront, .comfort, .pet, .find, .check: return nil
        }
    }
    func add(_ j: Job) {
        haptic(true); world.sound(.tap)
        if s.lesson == .shelf, j == .door { return show("First some comics on the shelf.") }
        if autopilot { autopilot = false }
        if (current == j && !waking) || jobs.contains(j) { jobs.removeAll { $0 == j }; return }          // tapping again takes it back (while John comes down the stairs he only looks busy)
        if let w = team.values.first(where: { $0.job == j }) { w.say(.ok, 1.2); return show("\(w.who.name) is on it.") }
        if jobs.count >= 4 { return }
        jobs.append(j)
        if strolling { strolling = false; john.dropEverything() }
    }
    func finish(_ then: (() -> Void)? = nil) { john.script.call { [unowned self] in current = nil; then?() } }

    func think() {
        guard phase != .title || autopilot else { return }
        if celebrate > 0, phase == .open || phase == .closing || phase == .morning { return levelUp() }
        if !jobs.isEmpty { current = jobs.removeFirst(); jobT = 0; return start(current!) }
        if atTill, clerk(0) == nil, let c = lines[0].first, c.ready, c.served == 0 { return serve(john, c) }
        if atTill2, clerk(1) == nil, let c = lines[1].first, c.ready, c.served == 0 { return serve(john, c) }
        if autopilot { autoThink() }
    }
    func start(_ j: Job) {
        note(j)
        switch j {
        case .shelf(let b): fill(b)
        case .fetch(let k): fetch(Kind(rawValue: k)!, boxSize); finish()
        case .till:
            john.go(tillStand.x, tillStand.y, 0); john.face(0)
            john.script.call { [unowned self] in if line.isEmpty, phase == .open, clerk(0) == nil { john.play(.wave) } }
            finish()
        case .sweep(let i): has(.arm) > 1 ? sweepFromAfar(i) : sweep(i, by: john)
        case .repair(let g): repair(g, by: john)
        case .fix(let i): fix(i, by: john)
        case .comfort(let i): comfort(i)
        case .pet: petCat()
        case .page(let i): pickPage(i)
        case .use(let p): use(p, by: john)
        case .answer(let i): answer(i)
        case .confront(let i): confront(i)
        case .tidy(let i): tidy(i, by: john)
        case .find(let i): find(i, by: john)
        case .check(let i): check(i)
        case .figures: fillFigures()
        case .island: fillIsland()
        case .door:
            john.go(228, 250, 0); john.face(0)
            john.script.call { [unowned self] in john.set(.tinker) }
            john.script.wait(0.9)
            john.script.call { [unowned self] in john.set(.idle); phase == .morning ? openUp() : closeUp() }
            john.play(.wave)
            finish()
        }
    }

    func fetch(_ k: Kind, _ want: Int) {
        fetch { [unowned self] in
            let n = min(want, s.inventory[k.rawValue])
            if n > 0 { s.inventory[k.rawValue] -= n; box = (k, n) }
            return n
        }
    }
    func fetch(_ take: @escaping () -> Int) {
        john.go(136, 18, 270); john.face(270)
        john.script.call { [unowned self] in stock(john, true); world.sound(.open) }
        john.script.wait(0.22)
        john.steps(V2(136, -26))
        john.script.call { [unowned self] in world.stockBar = 0 }
        john.script.add { [unowned self] dt in world.stockBar += dt / 0.75; return world.stockBar >= 1 }
        john.script.call { [unowned self] in
            world.stockBar = -1
            let n = take()
            if n > 0 { john.fig.held = .box(n); john.stand = .carryIdle; john.set(.carryIdle); world.sound(.box) }
        }
        john.steps(V2(136, 18))
        john.script.call { [unowned self] in stock(john, false); world.sound(.close) }
    }

    /// A box of figures, and one after the other finds its place.
    func fillFigures() {
        guard owns(.figures) else { return finish() }
        if s.shown >= figureRoom { john.say(.ok); return finish() }
        guard s.figures > 0 else { john.say(.none, alert: true); show("No figures in the back room. Order more tonight."); return finish() }
        fetch { [unowned self] in let n = min(s.figures, figureRoom - s.shown); s.figures -= n; toyBox = n; return n }
        unpack(at: figureFront, high: 40, held: { [unowned self] in .toy(s.shown) }, left: { [unowned self] in min(toyBox, figureRoom - s.shown) }) { [unowned self] in
            let n = min(2, toyBox, figureRoom - s.shown); toyBox -= n; s.shown += n
            return world.scene.showcase
        } rest: { [unowned self] in s.figures += toyBox; toyBox = 0 }
    }
    /// Comics of every kind for the middle shelf, most of them from the fullest boxes.
    func fillIsland() {
        guard owns(.island) else { return finish() }
        if s.island.count >= islandRoom { john.say(.ok); return finish() }
        guard openKinds.contains(where: { s.inventory[$0.rawValue] > 0 }) else { john.say(.none, alert: true); show("The back room is empty."); return finish() }
        fetch { [unowned self] in
            for _ in 0..<min(max(12, boxSize), islandRoom - s.island.count) {
                guard let k = openKinds.filter({ s.inventory[$0.rawValue] > 0 }).max(by: { Float(s.inventory[$0.rawValue]) * Float.random(in: 0.6...1) < Float(s.inventory[$1.rawValue]) * Float.random(in: 0.6...1) }) else { break }
                s.inventory[k.rawValue] -= 1; mixed.append(k.rawValue)
            }
            return mixed.count
        }
        let front = nextIsland()
        unpack(at: front, high: 24, held: { .comic }, left: { [unowned self] in min(mixed.count, islandRoom - s.island.count) }) { [unowned self] in
            for _ in 0..<min(3, mixed.count, islandRoom - s.island.count) { s.island.append(mixed.removeLast()) }
            return V2(front.x, front.y) + V2(cos(rad(front.z)), sin(rad(front.z))) * 20
        } rest: { [unowned self] in for k in mixed { s.inventory[k] += 1 }; mixed = [] }
    }
    /// John puts the box down in front of a shelf and empties it, a few things at a time.
    func unpack(at f: V3, high: Float, held: @escaping () -> Held, left: @escaping () -> Int, put: @escaping () -> V2, rest: @escaping () -> Void) {
        john.script.call { [unowned self] in
            guard left() > 0 else { return rest() }
            john.go(f.x, f.y, f.z); john.face(f.z)
            john.play(.putDown, rate: hands)
            var crate: Thing!
            john.script.call { [unowned self] in
                let d = V2(cos(rad(f.z + 90)), sin(rad(f.z + 90)))
                crate = Thing(.crate(3), john.pos + d * 15); world.things.append(crate)
                john.fig.held = .none; john.stand = .idle; john.set(.idle); world.sound(.box)
            }
            func round() {
                john.script.call { [unowned self] in
                    guard left() > 0 else { rest(); crate.folding = true; john.say(.ok, 1.1); return }
                    john.play(.stockHigh, on: [
                        (0.26, { [unowned self] in john.fig.held = held() }),
                        (0.86, { [unowned self] in
                            john.fig.held = .none
                            let c = put(); showFigures(); world.sound(.stock)
                            world.spark(V3(c.x, c.y, high), 5, [0xffffff, 0xffe07a], up: 26, out: 14, size: 1.2)
                        })], rate: hands * 1.15)
                    round()
                }
            }
            round()
        }
        finish()
    }

    /// The long arm brings the box while John stays at the shelf.
    func grabFromAfar(_ k: Kind, _ want: Int, _ b: Int) {
        let y = world.scene.bay(b).y + 7, x = world.scene.bay(b).x, to = V3(136, -12, 30)
        if taken(b) { john.go(76 + x, y, 180, drop: { [unowned self] in !taken(b) }); var t: Float = 3; john.script.add { [unowned self] dt in t -= dt; return t < 0 || !taken(b) } }
        john.go(46 + x, y); john.face(at: V2(to.x, to.y))
        var from = V3.zero, crate: Thing?
        john.script.call { [unowned self] in
            let d = simd_normalize(V2(to.x, to.y) - john.pos)
            from = V3(john.pos.x + d.x * 11, john.pos.y + d.y * 11, 39)
            john.set(.aim); stock(john, true); world.sound(.zip)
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

    func fill(_ b: Int) {
        let k = Kind.at(bay: b), y = world.scene.bay(b).y, x = world.scene.bay(b).x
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
                    john.go(76 + x, y + 7, 180, drop: { [unowned self] in !taken(b) })
                    var t: Float = 3
                    john.script.add { [unowned self] dt in t -= dt; return t < 0 || !taken(b) }
                }
                john.go(40 + x, y + 7, 180); john.face(180)
                var crate: Thing!
                if let here { crate = here } else {
                    john.play(.putDown, rate: hands)
                    john.script.call { [unowned self] in
                        crate = Thing(.crate(box!.n), john.pos + V2(-14, 0)); world.things.append(crate)
                        john.fig.held = .none; john.stand = .idle; john.set(.idle); world.sound(.box)
                        world.spark(V3(crate.p.x + 6, crate.p.y, 1), 5, [0xefe6d6, 0xd8cbb8], up: 14, out: 20)
                    }
                }
                john.steps(V2(40 + x, y - 5), V2(36 + x, y - 5)); john.face(180)
                let begin = Float(comicsAt(b).count), goal = min(16, begin + Float(box!.n))
                func put(_ gaps: [Int]) {
                    for g in gaps { world.scene.setComic(b, g, true); s.shelves[b][g] = true }
                    john.bar = (Float(comicsAt(b).count) - begin) / max(1, goal - begin)
                    world.spark(V3(20 + x, y, gaps[0] < 8 ? 62 : 30), 5, [0xffffff, 0xffe07a], up: 26, out: 14, size: 1.2)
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
    func taken(_ b: Int) -> Bool { world.people.contains { ($0 as? Customer)?.bay == b && $0.pos.x < 56 + world.scene.bay(b).x && abs($0.pos.y - world.scene.bay(b).y) < 26 } }

    func sweep(_ id: Int, by p: Person) {
        guard let d = world.decals.first(where: { $0.id == id }) else { return over(p) }
        p.script.call { if p.fig.held == .none { p.fig.held = .broom } }
        p.go(d.p.x - 15, d.p.y, 0); p.face(at: d.p)
        p.script.call { [unowned self] in p.set(.sweep); world.sound(.sweep) }
        var t: Float = 0, puff: Float = 0
        p.script.add { [unowned self] dt in
            t += dt; puff -= dt
            if puff < 0 { puff = 0.45; world.spark(V3(d.p.x, d.p.y, 1), 4, [0xefe6d6, 0xd8cbb8, 0xb9a88f], up: 18, out: 22, size: 1.3); if t > 0.8 { world.sound(.sweep) } }
            if let i = world.decals.firstIndex(where: { $0.id == id }) { world.decals[i].alpha = clamp(1.15 - t / 1.8) }
            return t > 1.9
        }
        p.script.call { [unowned self] in
            p.fig.held = .none; p.set(.idle)
            cleaned(id, by: p)
        }
        over(p)
    }

    /// Walks up to somebody, from whichever side is free and close.
    func walk(to c: Person, by john: Person) {
        let sides: [V2] = [V2(26, 0), V2(0, 26), V2(0, -26), V2(-26, 0)]
        let best = sides.map { c.pos + $0 }.filter { world.scene.isFree(at: $0) }.min { simd_distance($0, john.pos) < simd_distance($1, john.pos) } ?? c.pos + V2(24, 0)
        john.go(best.x, best.y); john.face(at: c.pos)
    }
    func answer(_ id: Int) {
        guard let c = customer(id), c.question != nil else { return finish() }
        c.attended = true
        walk(to: c, by: john)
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
        c.answered(comic, g); c.helped = g
        if g == 2 { today.right += 1 } else if g == 0 { today.wrong += 1 }
        if g == 2 { progress(.answer) }
        if g == 2 { capture("answer", 3.6, (john.pos + c.pos) / 2, "\"\(q.text)\" John knew just the one.", "PERFECT!") }
        else if g == 0 { capture("answer", 2.6, (john.pos + c.pos) / 2, "\"\(q.text)\" John got it wrong.", "HMM...") }
        sheet = nil
    }
    func confront(_ id: Int) {
        guard let c = customer(id), !c.done else { return finish() }
        if c.rude == nil { return c.suspicious ? question(c) : finish() }
        c.confronted = true
        walk(to: c, by: john)
        john.script.call { [unowned self] in
            guard c.rude != nil else { return }
            c.look(at: john.pos)
            sheet = .rude(id)
            john.script.until { [unowned self] in if case .rude? = sheet { return false }; return true }
        }
        finish()
    }
    /// Somebody looks suspicious. They stop where they are, John walks over, and then he has to decide.
    func question(_ c: Customer) {
        c.halted = true
        john.say(.eyes, 1.2, alert: true); world.sound(.pop)
        walk(to: c, by: john)
        john.script.call { [unowned self] in
            guard !c.gone, !c.done, !c.settled else { c.halted = false; return }          // somebody else was quicker
            c.look(at: john.pos)
            sheet = .watch(c.id)
            world.sound(.page)
            john.script.until { [unowned self] in if case .watch? = sheet { return false }; return true }
        }
        finish()
    }
    enum Verdict { case letBe, ask, out }
    func judge(_ v: Verdict) {
        guard case .watch(let id)? = sheet, let c = customer(id) else { sheet = nil; return }
        let middle = (john.pos + c.pos) / 2, took = c.lootWorth
        john.play(v == .out ? .point : .talk)
        switch c.judged(v) {
        case .goesOn: world.sound(.pop); if v == .ask { show("Nothing in the bag. That was embarrassing.") }
        case .sorry:
            world.sound(.good)
            if took > 0 { s.caught += 1; world.float(V3(john.pos.x, john.pos.y, 84), "$\(took) SAVED", 0x9be08a); capture("caught", 4.3, middle, "John asked to see the bag. It got very quiet in there.", "OOPS.") }
            show(took > 0 ? "They gave everything back." : "They put it back and left.")
            if Float.random(in: 0..<1) < 0.5 { s.back.append(s.day + Int.random(in: 2...4)) }
        case .runs: world.sound(.angry); show("They run for it!")
        case .thrown:
            s.caught += 1; world.sound(.good)
            world.float(V3(john.pos.x, john.pos.y, 84), "$\(took) SAVED", 0x9be08a)
            capture("door", 4.5, middle, "The bag was full. The way out was short.", "OUT!")
            for q in world.people { if let o = q as? Customer, o !== c, simd_distance(o.pos, c.pos) < 120 { o.score += 0.8; o.say(.happy, 1.6) } }
            if Float.random(in: 0..<1) < 0.3 { s.back.append(s.day + Int.random(in: 3...5)) }
        case .wrong:
            // everybody saw it, and nobody says a word
            streak = 0; world.sound(.hush)
            for q in world.people { if let o = q as? Customer, o !== c, o.pos.x < 262, o.part == 0 { o.score -= 2; o.say(.hush, 2.6); if !o.moving, !o.seated, o.act == o.stand { o.look(at: john.pos) } } }
            capture("wrong", 4.6, middle, "The bag was empty. The whole store went quiet.", "OH NO.")
            show("They did nothing wrong. The whole store goes quiet.")
        }
        sheet = nil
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

    func serve(_ p: Person, _ c: Customer) {
        let o = counter(c.desk)
        p.turn(o.yaw)
        c.ready = false; c.served = 1
        today.waits.append(Int(world.time - (c.since ?? world.time)))
        if p === john { note("served a customer", "at the checkout") }
        p.script.until { c.served == 2 }
        p.script.call { p.bar = 0 }
        let rate: Float = [1, 1.8, 2.5, 3.6][has(.scanner)], gun = has(.scanner) > 0
        p.play(.serve, on: [
            (0.28, { [unowned self] in world.things.removeAll { $0 === c.item }; p.fig.held = c.toy.map { .toy($0) } ?? .comic; p.fig.look.cover = c.fig.look.cover }),
            (0.56, { [unowned self] in
                p.bar = 0.4; world.sound(gun ? .beep : .pop)
                if gun { p.fig.held = .scanner; world.spark(V3(o.item.x - 4, o.item.y - 4, 32), 7, [0xff4a3a, 0xff8a70], up: 14, out: 26, size: 1.5) }
            }), (0.86, { p.fig.held = .none; p.bar = 0.7 }), (1.2, { p.bar = 1 })], rate: rate)
        p.script.call { p.bar = -1; p.fig.held = .bag }
        p.play(.give, on: [(0.38, { [unowned self] in
            c.served = 3; p.fig.held = .none
            s.cash += c.bill; report.sales += c.bill; report.comics += c.toy == nil ? c.count : 0; report.toys += c.toy == nil ? 0 : 1
            progress(.sell, c.toy == nil ? c.count : 0); progress(.figures, c.toy == nil ? 0 : 1)
            world.float(V3(o.item.x + 2, o.item.y - 8, 56), "+$\(c.bill)")
            world.spark(V3(o.item.x + 6, o.item.y - 8, 36), 8, [0xffd84a, 0xf0b02e, 0xfff3c0], up: 46, out: 16)
            world.sound(.coin); haptic(false)
            tip(from: c)
            if s.lesson == .till { s.lesson = .coin }
            if c.bill > s.best { s.best = c.bill; capture("sale", 3.2, o.item + V2(0, -12), "\(c.toy != nil ? "A figure" : "\(c.count) comics") for $\(c.bill). A new record.", "KA-CHING!") }
            else { capture("sale", 1 + min(2, Float(c.bill) * 0.02), o.item + V2(0, -12), ["Another one goes home in a paper bag.", "The till sang all day.", "$\(c.bill), and a thank you."].randomElement()!, nil) }
        })], rate: gun ? 1.5 : 1)
    }

    func levelUp() {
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
                for p in world.people where p !== john && !(p is Pupil) && !p.moving && !p.seated && p.act == p.stand { p.set(.cheer) }          // nobody who is busy, or their work would never end
                sheet = .chapter(Plan.chapter(L))
                if L >= 11, s.seasonIndex == 0 { s.seasonDay = 7 }  // summer begins tomorrow
            }
            if L == 100 { lastPage() }
        }
    }

    // ------------------------------------------------------------------ morning, evening, night
    func clearPeople() {
        for p in world.people where p is Customer || p is Pupil { p.gone = true; (p as? Customer)?.kid?.gone = true }
        lines = [[], []]; chairs = [nil, nil]; spots = [:]
    }
    func begin() {                                              // from the title
        autopilot = false
        jobs = []
        clearPeople()
        dismissTeam(); trouble = []; plans = []; kitty = nil; bots = [:]; once = []; sheet = nil; boost = 0; slow = 0; slowRest = 0; dark = false
        world.things = []; world.coins = []; box = nil; celebrate = 0; streak = 0; toys = nil; tableToys = nil; covers = [nil, nil, nil]
        putAway()
        for q in StoreScene.Door.allCases { world.scene.wanted[q] = false }
        if let file, let d = try? Data(contentsOf: file), let q = try? JSONDecoder().decode(Save.self, from: d) { s = q } else { s = Save() }
        restore()
        morning()
    }
    /// Whatever John was doing, his hands are empty now.
    func putAway() {
        if let left = box { returnToStock(left.kind, left.n) }
        collectStrays()
        s.figures += toyBox; toyBox = 0
        for k in mixed { s.inventory[k] += 1 }; mixed = []
        box = nil; current = nil; starter = nil
        world.reach = nil; world.stockBar = -1; world.pointer = nil
        world.things.removeAll { if case .crate = $0.kind { return true }; return false }
        stockUsers = []; world.scene.wanted[.inventory] = false
        john.fig.held = .none; john.stand = .idle; john.bar = -1
    }
    func morning() {
        phase = .morning
        clock = 0; dayPart = 0; minutes = 9 * 60 - 30; nextGuest = 0.6; rushT = 0; rush = 0; rushed = false; report = DayReport(); moments = []; purse = 0; fast = false
        temp = outside; degrees = Int(temp)
        // the truck was here
        for k in Kind.allCases { s.inventory[k.rawValue] += s.order[k.rawValue] }
        s.order = [0, 0, 0, 0]
        s.figures += s.figureOrder; s.figureOrder = 0
        curtainGoal = 0
        dayBegins()
        place()
        john.dropEverything(); putAway(); john.set(.idle)
        john.pos = V2(44, -26); john.fig.yaw = rad(90); john.turn(90)
        arriveForWork()
        current = .door; waking = true; strolling = false; jobs = []
        john.script.wait(0.5)
        john.script.call { [unowned self] in world.scene.wanted[.stairs] = true; world.sound(.open) }
        john.script.wait(0.25)
        john.steps(V2(44, 20))
        john.script.call { [unowned self] in world.scene.wanted[.stairs] = false; current = nil; waking = false; stroll() }
        if s.lesson < .level {                                         // the first morning, or the lesson was not finished
            s.lesson = comicsAt(Kind.hero.bay).count < 12 ? .shelf : .door
            if s.lesson == .shelf { let c = Thing(.crate(12), world.scene.bay(2) + V2(26, 7)); world.things.append(c); starter = (2, c) }
        }
        save()
        if !s.news.isEmpty { show(s.news) }
    }
    /// A look at the store, but only while there is nothing to do.
    func stroll() {
        guard jobs.isEmpty else { return }
        strolling = true
        john.go(58, 148, 45); john.face(45)
        if s.lesson >= .level { john.play(.lookAround) }
        john.script.call { [unowned self] in strolling = false }
    }
    func openUp() {
        phase = .open; world.sound(.bell)
        let early = world.people.compactMap { $0 as? Customer }
        if showToday != nil { cheerForShow() }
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
    func evening() {
        phase = .evening
        jobs = []; rush = 0; rushT = 0
        if s.lesson < .level || s.lesson == .shop { s.lesson = .done }
        dayEnds()
        collectStrays()
        goHome()
        if moments.count < 4 { let q = report; phase = .closing; capture("quiet", 0.5, john.pos, "John counted the money. $\(q.sales) today.", nil); phase = .evening }
        s.order = suggestedOrder(); s.figureOrder = suggestedFigures()
        chooseOffers()
        save()
        eveningCard()
    }
    func suggestedOrder() -> [Int] {
        var left = s.cash
        var o = [0, 0, 0, 0]
        for k in openKinds.sorted(by: { s.inventory[$0.rawValue] + onShelf($0) < s.inventory[$1.rawValue] + onShelf($1) }) {
            let want = Int(Float(26 + min(14, level) + max(0, level - 40) / 3) * (showToday?.offer?.kinds.contains(k) == true ? max(1.6, s.hype[k.rawValue]) : s.hype[k.rawValue]) * (s.show == nil ? 1 : 1.25)) - s.inventory[k.rawValue] - onShelf(k), packs = max(0, Int((Float(want) / 4).rounded(.up)))
            let n = min(packs, left / (4 * k.cost)); o[k.rawValue] = n * 4; left -= n * 4 * k.cost
        }
        return o
    }
    func suggestedFigures() -> Int { owns(.figures) ? max(0, min(figureRoom + 3 - s.figures - s.shown, (s.cash - orderCost) / Plan.figureCost)) : 0 }
    var orderCost: Int { Kind.allCases.reduce(0) { $0 + s.order[$1.rawValue] * $1.cost } + s.figureOrder * Plan.figureCost }
    func changeFigures(_ by: Int) {
        if by > 0, orderCost + by * Plan.figureCost > s.cash { haptic(false); return }
        s.figureOrder = min(24, max(0, s.figureOrder + by)); haptic(true)
    }
    func changeOrder(_ k: Kind, _ by: Int) {
        let v = max(0, s.order[k.rawValue] + by)
        if by > 0, orderCost + by * k.cost > s.cash { haptic(false); return }
        s.order[k.rawValue] = min(120, v); haptic(true)
    }
    func buy(_ f: Feature) {
        let next = stars(f) + 1
        guard locked(f) == nil else { return }
        guard next <= f.most, level >= f.level, s.cash - orderCost >= f.price(star: next) else { return }
        let before = s.layout
        s.cash -= f.price(star: next); s.stars[f.rawValue] = next
        let offers = s.picks; s.picks.removeAll { $0 == Offer.feature(f).key }
        if f == .space { s.layout.wall = wallMost }                    // John pushes it all the way. The plan can take it back
        if f == .space2 { let l = s.layout.pulled(to: backMost); if problem(with: l) == nil { s.layout = l } }
        if f.room != nil, next == 1 {
            buildRooms()
            if problem(with: s.layout) != nil { tidyAll() }
            if problem(with: s.layout) != nil {
                s.cash += f.price(star: next); s.stars[f.rawValue] = nil; s.layout = before; s.picks = offers; haptic(false); world.sound(.bad)
                return show("No way in for that room. Move the checkout or the bin first.")
            }
        }
        if f == .figureRoom, next == 2, !findPlace(for: .giant) { tidyAll() }
        if let p = f.piece, next == 1, f.level >= Feature.space.level || f == .can || problem(with: s.layout) != nil, !findPlace(for: p), !refit(p) {
            // nothing fits any more: the money comes back
            s.cash += f.price(star: next); s.stars[f.rawValue] = nil; s.layout = before; s.picks = offers
            haptic(false); world.sound(.bad)
            return show("No room for that. Move something, or make the store bigger.")
        }
        note(bought: f.name)
        if f == .figures, next == 1 { s.figures += 4 }                 // the first ones come with the shelf
        world.sound(.coin); haptic(false)
        furnish()
        muster()
        if phase == .evening, (next == 1 && f.piece != nil && f.level >= Feature.space.level) || f == .space || f == .space2 || (f.room != nil && next == 1) { startPlanning() }          // look at it, and find a good place
        s.figureOrder = max(s.figureOrder, f == .figures ? suggestedFigures() : 0)
        save()
    }
    func toggle(_ f: Feature) {
        if s.off.contains(f.rawValue) { s.off.remove(f.rawValue) } else { s.off.insert(f.rawValue) }
        world.sound(.tap); haptic(true)
        furnish()
    }
    func furnish() {
        var have: [Layout.Piece: Int] = [:]
        for f in Feature.allCases { if let p = f.piece, owns(f) { have[p] = stars(f) } }
        for p in pieces where have[p] == nil { have[p] = 1 }
        world.furnish(furniture(s.layout), s.layout, have: have, rooms: Dictionary(uniqueKeysWithValues: s.layout.built.map { ($0, stars($0.feature)) }), style: style)
        for b in 0..<4 { for k in 0..<16 { world.scene.setComic(b, k, s.shelves[b][k]) } }
        showFigures()
        place()
        for (d, w) in [clerk(0), clerk(1)].enumerated() { if let w, !w.moving, phase != .open, phase != .morning { let c = counter(d); if simd_distance(w.pos, c.stand) > 60 { w.pos = c.stand } else if simd_distance(w.pos, c.stand) > 0.5 { w.go(c.stand.x, c.stand.y, c.yaw) } } }
    }
    /// Only when something really moved: it means looking at every way through the store.
    func place() {
        let key = "\(s.layout) \(pieces) \(level >= Feature.space.level)"
        if key != placed { placed = key; settle() }
    }
    @ObservationIgnored var placed = ""
    @ObservationIgnored var hidden: Set<Layout.Piece> = []
    /// What stands in the store with this plan.
    func furniture(_ l: Layout) -> [Furniture] {
        var f: [Furniture] = []
        func here(_ p: Layout.Piece) -> Bool { !hidden.contains(p) }          // what still looks for a place does not stand in the way
        if !owns(.shelf2) { f.append(.sheet().moved(l[.shelf])) }
        if owns(.bin), here(.bin) { f.append(.bin(stars(.bin)).moved(l[.bin])) }
        if owns(.reading), here(.chairs) { let set: [Furniture] = [.chair(0, stars(.reading)), .chair(1, stars(.reading)), .lamp(on: true)]; f += set.map { $0.moved(l[.chairs]) } }
        if owns(.ac) { f.append(.ac(on: isOn(.ac), stars(.ac)).moved(V2(-l.pull, 0))) }
        if owns(.heater), here(.heater) { f.append(.heater(on: isOn(.heater), stars(.heater)).moved(l[.heater])) }
        if owns(.music), here(.jukebox) { f.append(.jukebox(on: isOn(.music), stars(.music)).moved(l[.jukebox])) }
        if owns(.figures), here(.figures) { f.append(.showcase(stars(.figures), at: l.area(.figures).center)) }
        for q in islands where here(q) { f.append(.island(stars(.island), q, at: l.area(q).center)) }
        for d in l.openDoors { f.append(.doorway(d)) }
        for q in l.exhibits(stars(.hall)) { f.append(.exhibit(q.kind, at: q.area.center)) }
        if pieces.contains(.table), here(.table) { f.append(.table(at: l.area(.table).center, stars(.figureRoom))) }
        if pieces.contains(.giant), here(.giant) { f.append(.giant(at: l.area(.giant).center, gold: stars(.figureRoom) > 2)) }
        for q in Feature.allCases where owns(q) { if let p = q.piece, p.station, here(p), let t = Furniture.station(p, stars(q), l, on: !dark, extra: q == .parcels ? min(3, s.parcels) : 0) { f.append(t) } }
        if style != .home, showToday != nil { f.append(.roofSign(style)); if let p = mascotPlace(l) { f.append(.mascot(style, at: p)) } }
        return f
    }
    /// Somebody big stands where nothing else is, best of all in the event hall.
    private func mascotPlace(_ l: Layout) -> V2? {
        let hall = l.space(.hall), all = (l.has(.hall) ? [V2(hall.lo.x + 118, hall.lo.y + 96), V2(hall.lo.x + 122, hall.lo.y + 130)] : []) + [V2(118, 282), V2(96, 282), V2(190, 282), V2(150, 282)]
        let taken = pieces.filter { !hidden.contains($0) }.map { l.area($0) } + l.openDoors.map(\.clear)
        return all.first { p in !taken.contains { $0.touches(Layout.Area(p - V2(9, 9), p + V2(9, 9))) } }
    }
    /// A new shelf looks for a free place by itself, also when everything was moved before.
    @discardableResult func findPlace(for p: Layout.Piece) -> Bool {
        var l = s.layout
        let (x0, y0) = l.fresh.squares(p), room = p.room.flatMap { l.has($0) ? l.space($0) : nil }          // the place it would like best
        let rest = pieces.filter { $0 != p && !hidden.contains($0) }.map { l.area($0) } + l.exhibits(stars(.hall)).map(\.area)
        // an aisle is wide, or it is none at all: things stand close together, or two people can pass
        func narrow(_ q: Layout.Area) -> Float {
            var n: Float = 0
            func gap(_ g: Float, _ long: Float) { if g > 5, g < 31, long > 0 { n += min(30, long) / 10 * (g < 15 ? 0.6 : 1) } }
            for r in rest {
                gap(max(r.lo.x - q.hi.x, q.lo.x - r.hi.x), min(r.hi.y, q.hi.y) - max(r.lo.y, q.lo.y))
                gap(max(r.lo.y - q.hi.y, q.lo.y - r.hi.y), min(r.hi.x, q.hi.x) - max(r.lo.x, q.lo.x))
            }
            if let r = room ?? (l.has(.hall) && l.space(.hall).has(q.center) ? l.space(.hall) : nil) {
                gap(q.lo.x - r.lo.x, q.hi.y - q.lo.y); gap(r.hi.x - q.hi.x, q.hi.y - q.lo.y); gap(q.lo.y - r.lo.y, q.hi.x - q.lo.x)
                return n
            }
            gap(q.lo.x + l.pull, q.hi.y - q.lo.y); gap(q.lo.y, q.hi.x - q.lo.x)
            if q.lo.y < 204 { gap(l.edge - q.hi.x, q.hi.y - q.lo.y) }
            return n
        }
        let zones = l.openDoors.map(\.clear) + Self.doors
        var all: [(Float, Int, Int)] = []
        for a in (x0 - 26)...(x0 + 26) { for b in (y0 - 26)...(y0 + 26) {
            l.put(p, a, b)
            let q = l.area(p)
            guard l.holds(q, p), !rest.contains(where: { q.touches($0) }), !zones.contains(where: { $0.touches(q) }) else { continue }
            all.append((narrow(q) * 3 + Float(max(abs(a - x0), abs(b - y0))) + (a == x0 && b == y0 ? 0 : 1), a, b))
        } }
        for (_, a, b) in all.sorted(by: { $0.0 < $1.0 }) { l.put(p, a, b); if problem(with: l) == nil { s.layout = l; return true } }
        return false
    }
    /// Up the stairs. We never see his room, only the light under the door.
    func sleep() {
        planning = false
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
    func nextDay() {
        s.day += 1; s.seasonDay += 1; s.news = ""
        overnight()
        if s.seasonDay > 7 {
            // the first summer waits for level 11, the first winter for level 21
            let next = Season(rawValue: (s.seasonIndex + 1) % 4)!
            let ready = !(s.seasonIndex == 0 && s.level < 11) && !(s.seasonIndex == 2 && s.level < 21)
            if ready { s.seasonIndex += 1; s.seasonDay = 1; s.news = "\(next.name) begins." } else { s.seasonDay = 7 }
        }
        for k in Kind.allCases { s.hype[k.rawValue] = clamp(s.hype[k.rawValue] + (1 - s.hype[k.rawValue]) * 0.4 + Float.random(in: -0.12...0.12), 0.5, 1.9) }
        if s.news.isEmpty, Int.random(in: 0..<3) == 0, let k = openKinds.randomElement() { s.hype[k.rawValue] = 1.75; s.news = k.hypeNews + ". Everybody wants \(k.name.lowercased())." }
        world.decals.removeAll { $0.kind == 6 }
        if world.decals.count < 3, Bool.random(), !here(.gus) { dropDirt(near: .zero) }
        if s.news.isEmpty, let n = nightNews() { s.news = n }
        // nobody gets stuck with an empty store
        if openKinds.reduce(0, { $0 + s.inventory[$1.rawValue] + onShelf($1) + s.order[$1.rawValue] }) < 16 { for k in openKinds { s.inventory[k.rawValue] += 8 }; s.news = "A publisher sent you a free box of comics." }
    }

    // ------------------------------------------------------------------ what needs attention
    func balloons() -> [Tip] {
        var t: [Tip] = []
        guard phase == .open || phase == .morning || phase == .closing else { return t }
        for b in openBays {
            let n = comicsAt(b).count
            if n < (phase == .morning ? 14 : 6), s.inventory[Kind.at(bay: b).rawValue] > 0, !working(b), !jobs.contains(.shelf(b)) { t.append(Tip(icon: .comic, p: world.scene.tip(.bay(b)), alert: n < 2)) }
        }
        if owns(.figures), s.figures > 0, s.shown < (phase == .morning ? figureRoom : 3), !claimed(.figures) { t.append(Tip(icon: .figure, p: world.scene.tip(.figures), alert: s.shown == 0)) }
        if owns(.island), s.island.count < (phase == .morning ? islandRoom - 2 : 4), openKinds.contains(where: { s.inventory[$0.rawValue] > 0 }), !claimed(.island) { t.append(Tip(icon: .comic, p: world.scene.tip(.island), alert: s.island.isEmpty)) }
        if clerk(0) == nil, line.contains(where: { $0.ready && $0.served == 0 }), !atTill, current != .till, !jobs.contains(.till) { t.append(Tip(icon: .buy, p: world.scene.tip(.till))) }
        if owns(.till2), clerk(1) == nil, lines[1].contains(where: { $0.ready && $0.served == 0 }), !atTill2, !claimed(.use(.till2)) { t.append(Tip(icon: .buy, p: world.scene.tip(.till2))) }
        t += moreBalloons()
        for d in world.decals where d.alpha >= 1 && d.kind != 6 && !claimed(.sweep(d.id)) { t.append(Tip(icon: .dirt, p: V3(d.p.x, d.p.y, 6))) }
        return t
    }
    /// One thing at a time, with a hand that shows where.
    func teach() -> String {
        world.pointer = nil
        let free = current == nil && jobs.isEmpty && !waking
        if s.level > 1, has(.shoes) > 0, s.lesson < .shop { s.lesson = .shop }          // level 2 ends the lesson, however the player got there
        switch s.lesson {
        case .shelf:
            if comicsAt(2).count >= 12 { s.lesson = .door; return hint }
            guard free else { return waking ? "Good morning, John." : "John fills the shelf." }
            world.pointer = V3(16 + world.scene.bay(2).x, world.scene.bay(2).y, 34)
            return "Tap the empty shelf."
        case .door:
            if !world.people.contains(where: { $0 is Customer }), !waking { arrive(part: 1) }
            guard free || !jobs.contains(.door) && current != .door else { return "Here we go." }
            world.pointer = V3(258, 250, 36)
            return "Somebody is waiting outside. Tap the door!"
        case .till:
            if !atTill, current != .till, !jobs.contains(.till) { world.pointer = V3(66 + world.scene.till.x, 252 + world.scene.till.y, 30); return "Somebody comes in! Tap the checkout." }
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
            if line.contains(where: { $0.ready && $0.served == 0 }), !atTill, current != .till, !jobs.contains(.till) { world.pointer = V3(66 + world.scene.till.x, 252 + world.scene.till.y, 30); return "They want to pay. Tap the checkout." }
            if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.asking != nil && !$0.attended && !jobs.contains(.answer($0.id)) && current != .answer($0.id) }) { world.pointer = V3(c.pos.x, c.pos.y, 34); return "They have a question. Tap them." }
            if let c = world.coins.first(where: { $0.taken < 0 && $0.t > 0.8 }) { world.pointer = c.p; return "More tips. Tap the coins!" }
            return "Happy customers fill the bar. Level 2 is close!"
        case .shop: return "Tap the gadgets to see what John can buy."
        case .done: return ""
        }
    }
    /// What the hint is about. A tap on the hint sends John there, wherever it is.
    var urgent: Job? {
        guard phase == .open || phase == .closing, s.lesson == .done else { return nil }
        let guests = world.people.lazy.compactMap { $0 as? Customer }
        var j: Job?
        if let c = guests.first(where: { $0.rude != nil }) { j = .confront(c.id) }
        else if let c = suspect { j = .confront(c.id) }
        else if let c = guests.first(where: { $0.asking != nil && !$0.attended }) { j = .answer(c.id) }
        else if let c = guests.first(where: { $0.need != nil && !$0.attended && !claimed($0.wants!) }) { j = c.wants }
        else if let q = trouble.first(where: { $0.kind == .fuse }) ?? trouble.first(where: { $0.kind == .pile && !claimed(.fix($0.id)) }) { j = .fix(q.id) }
        else if let k = world.people.lazy.compactMap({ $0 as? Pupil }).first(where: { $0.lost && !$0.found && !claimed(.comfort($0.id)) }) { j = .comfort(k.id) }
        else if silly == nil, let g = Gadget.allCases.first(where: { s.broken.contains($0.rawValue) && !claimed(.repair($0)) }) { j = .repair(g) }
        else if silly == nil, let q = trouble.first(where: { !claimed(.fix($0.id)) }) { j = .fix(q.id) }
        else if silly == nil, seller != nil { j = .use(.desk) }
        else if silly == nil, clerk(0) == nil, !atTill, line.contains(where: { $0.ready && $0.served == 0 }) { j = .till }
        else if silly == nil, strays.count > 2 || (current == nil && jobs.isEmpty), let x = strays.first(where: { !claimed(.tidy($0.id)) }) { j = .tidy(x.id) }
        return j.flatMap { claimed($0) ? nil : $0 }
    }
    func followHint() { if let j = urgent { add(j) } }
    var suspect: Customer? { level < Feature.space.level ? nil : world.people.lazy.compactMap { $0 as? Customer }.first { $0.suspicious } }
    func refreshHint() {
        if s.lesson < .done, phase == .morning || phase == .open || phase == .closing { let l = teach(); if l != hint { hint = l }; return }
        world.pointer = nil
        let h: String
        switch phase {
        case .title, .evening, .night: h = ""
        case .morning:
            let low = openBays.contains { comicsAt($0).count < 12 && s.inventory[Kind.at(bay: $0).rawValue] > 0 }
            h = !world.decals.isEmpty && s.day < 4 ? "Tap the dirt to sweep it up." : preparing ? "The team gets the store ready. Open when you like." : low ? "The shelves have gaps." : "Everything is ready."
        case .closing: h = lines.allSatisfy(\.isEmpty) ? "The last customers are leaving." : "Someone is still waiting at the checkout."
        case .open:
            if world.people.contains(where: { ($0 as? Customer)?.rude != nil }) { h = "Someone is being rude. Tap them." }
            else if let c = suspect { h = c.signs.contains(.door) ? "They go to the door. Stop them?" : c.signs.contains(.stash) || c.signs.contains(.phone) ? "Something went into a bag. Did you see what?" : "Someone looks around a lot. Watch what they do." }
            else if world.people.contains(where: { let c = $0 as? Customer; return c?.asking != nil && c?.attended == false }) { h = "Someone has a question. Tap them." }
            else if let c = world.people.lazy.compactMap({ $0 as? Customer }).first(where: { $0.need != nil && !$0.attended }) { h = c.returning ? "Somebody brings a comic back. Tap them." : "Somebody cannot find a comic. Tap them." }
            else if let more = moreHints() { h = more }
            else if clerk(0) == nil, line.contains(where: { $0.ready && $0.served == 0 }), !atTill { h = "Someone wants to pay. Tap the checkout." }
            else if openBays.contains(where: { comicsAt($0).count < 4 }) { h = openBays.contains(where: { comicsAt($0).count < 4 && s.inventory[Kind.at(bay: $0).rawValue] > 0 }) ? "A shelf is almost empty. Tap it." : "Sold out. Order more tonight." }
            else if temp > 27.5, level >= Feature.ac.level { h = owns(.ac) ? isOn(.ac) ? "It is hot today." : "It is too hot. Switch on the AC." : "It is too hot in here. An AC would help." }
            else if temp < 15.5, level >= Feature.heater.level { h = owns(.heater) ? isOn(.heater) ? "It is cold today." : "It is too cold. Switch on the heater." : "It is cold in here. A heater would help." }
            else if strays.count > 2 || (!strays.isEmpty && current == nil && jobs.isEmpty) { h = strays.count > 1 ? "Comics lie on the floor. Tap one." : "A comic lies on the floor. Tap it." }
            else if report.jams > 2 { h = "People get stuck. Move something tonight." }
            else { h = "" }
        }
        if h != hint { hint = h }
    }

    /// A tap in the store. p: store pixels.
    /// `reach` is how much of the store a fingertip covers. It grows when the store is far away.
    func tap(col: Float, row: Float, reach: Float = 17) {
        guard sheet == nil, phase == .morning || phase == .open || phase == .closing else { return }
        let sc = world.scene
        // tips first: they are small, so the finger may miss a little
        if let c = world.coins.filter({ $0.taken < 0 }).map({ c in (c, simd_length(V2(col - sc.col(c.p.x, c.p.y), row + 6 - sc.row(c.p.x, c.p.y, c.p.z)))) }).filter({ $0.1 < max(18, reach * 0.8) }).min(by: { $0.1 < $1.1 }) { return collect(c.0.id, tapped: true) }
        var best: (Float, Job)?, near: (Float, Job)?                    // right on somebody, or only close to them
        for p in world.people {
            guard let c = p as? Customer, let j = c.wants else { continue }
            let dx = abs(col - sc.col(c.pos.x, c.pos.y)), dy = sc.row(c.pos.x, c.pos.y, 0) - row, far = simd_length(V2(dx, max(0, abs(dy - 37) - 37)))
            if far < reach, near == nil || far < near!.0 { near = (far, j) }
            if dx < max(17, reach * 0.62), dy > -8, dy < 82 { if best == nil || dx < best!.0 { best = (dx, j) } }
        }
        if best == nil, let j = hit(col, row, reach) { return add(j) }
        if best == nil {
            for d in world.decals where d.kind != 6 {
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
            case .figures: add(.figures)
            case .island: add(.island)
            case .door: if phase == .morning { add(.door) } else { ripple(col, row) }
            case .can, .coffee, .mirror, .desk, .till2, .glass, .stage, .arcade, .print, .parcels: touch(spot.piece!)
            default: if let q = trouble.first(where: { $0.bay == spot.bay }) { add(.fix(q.id)) } else { add(.shelf(spot.bay!)) }
            }
            return
        }
        if let near { return add(near.1) }
        ripple(col, row)
    }
    func ripple(_ c: Float, _ r: Float) { let p = world.scene.ground(col: c, row: r); world.rings.append(Ring(p: p, radius: 12, color: V3(0.6, 0.64, 0.7))) }

    // ------------------------------------------------------------------ the store runs by itself (title picture, and long test runs)
    func demo() {
        phase = .open; autopilot = true; curtain = 1; curtainGoal = 0
        for k in Kind.allCases { s.inventory[k.rawValue] = 40 }
        s.gadgets = ["shoes": 3, "strength": 1, "magnet": 1, "robot": 1, "tie": 1]; gearUp()          // the title picture shows what is to come
        clock = 40; nextGuest = 0.2
        john.pos = tillStand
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
        case .watch(let id)?: judge(customer(id)?.guilty == true ? .out : .letBe)
        case .chapter?, .shop?: sheet = nil
        case .card(let c)?: choose(c.best)
        case .gift?: acceptGift()
        case .check(let r)?: decide(refund: r.fault == nil)
        case nil:
            if let o = picks.first(where: affordable) { switch o { case .gadget(let g): buy(g); case .feature(let f): buy(f); case .staff(let w): hire(w) } }
            if phase == .evening, sheet == nil { sleep() }
        }
    }
    @ObservationIgnored var cardT: Float = 0
    #endif
    func autoThink() {
        #if DEBUG
        if slowness > 0 { if world.time - lastThought < slowness, phase != .morning { return }; lastThought = world.time }
        #endif
        if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.rude != nil && !$0.confronted }) { return jobs.append(.confront(c.id)) }
        if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.suspicious && $0.signs.contains(.stash) }) { return jobs.append(.confront(c.id)) }
        if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.asking != nil && !$0.attended }) { return jobs.append(.answer(c.id)) }
        if let c = world.people.compactMap({ $0 as? Customer }).first(where: { $0.need != nil && !$0.attended && !claimed($0.wants!) }) { return jobs.append(c.wants!) }
        if clerk(0) == nil, line.contains(where: { $0.ready }), !atTill { return jobs.append(.till) }
        if let j = autoMore() { return jobs.append(j) }
        let low = openBays.filter { !working($0) && comicsAt($0).count < 9 && s.inventory[Kind.at(bay: $0).rawValue] > 0 }.min { comicsAt($0).count < comicsAt($1).count }
        if let low, line.isEmpty || comicsAt(low).count < 3 { return jobs.append(.shelf(low)) }
        if owns(.figures), s.figures > 0, s.shown < figureRoom - 2, line.isEmpty, !claimed(.figures) { return jobs.append(.figures) }
        if owns(.island), s.island.count < islandRoom - 5, line.isEmpty, !claimed(.island), openKinds.reduce(0, { $0 + s.inventory[$1.rawValue] }) > 14 { return jobs.append(.island) }
        if let x = strays.first(where: { !claimed(.tidy($0.id)) }) { return jobs.append(.tidy(x.id)) }
        if let d = world.decals.first(where: { $0.kind != 6 && !claimed(.sweep($0.id)) }) { return jobs.append(.sweep(d.id)) }
        if !atTill, clerk(0) == nil { return jobs.append(.till) }
        if phase == .morning { return jobs.append(.door) }
    }
}
