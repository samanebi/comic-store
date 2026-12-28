import Foundation
import simd

/// Decides every five seconds what the store needs: who comes in, what happens, what customers do next, and when the rush hour begins and ends.
/// The model decides, and the numbers here keep every decision fair: no answer of it can ruin a day.
final class Director {
    enum Pace: String { case stop, few, steady, more, crowd
        /// How many people come, compared with a normal minute.
        var flow: Float { switch self { case .stop: 0; case .few: 0.5; case .steady: 1; case .more: 1.7; case .crowd: 2.5 } }
    }
    enum Fate: String { case buy, leave, angry, ask }

    var pace = Pace.steady
    var guests: [String: Float] = [:]              // which kind of person fits right now
    var beat: Float = 0, thinking = false, day = 0
    var sent: Float = 0, expected: Float = 0       // guests so far, and how many a normal day would have had
    var left = 0                                   // surprises that may still happen today
    var lastEvent: Float = -99
    var wish = "", wished = 0                      // the same answer twice in a row counts, once is only a mood
    var rushWish = "", rushWished = 0
    var rushLeft: Float = 0, rushBegan: Float = -99
    var idleSince: Float?
    var chore: Chore?, choreWished = 0, lastChore: Float = -99, did: [Chore] = []          // the small jobs: what fits now, and what there was

    static let every: Float = 5
    static let rushMost: Float = 48, rushShort: Float = 12

    func begin(day d: Int, surprises: Int) {
        self.day = d; pace = .steady; guests = [:]; beat = 0; thinking = false; sent = 0; expected = 0; left = surprises
        lastEvent = -99; wish = ""; wished = 0; rushWish = ""; rushWished = 0; rushLeft = Self.rushMost; rushBegan = -99; idleSince = nil
        chore = nil; choreWished = 0; lastChore = -99; did = []
    }
    /// A quiet day still brings enough people to live from, and a wild one not more than John can enjoy.
    var flow: Float {
        if sent > expected * 1.4 + 3 { return min(1, pace.flow) }
        if sent < expected * 0.7 - 2, pace != .stop { return max(1.2, pace.flow) }
        return pace.flow
    }
    /// The model says who fits, but there is always a bit of chance.
    func draw(_ kinds: [Customer.Sort]) -> Customer.Sort? {
        guard !guests.isEmpty else { return nil }
        let odds = kinds.map { k in 0.12 + (guests["\(k)"] ?? 0) }
        var r = Float.random(in: 0..<odds.reduce(0, +))
        for (k, o) in zip(kinds, odds) { r -= o; if r < 0 { return k } }
        return kinds.last
    }
}

extension Game {
    /// The director works from level 2 on, when the first lesson is over. The title picture and the lesson have their own plan.
    var directed: Bool { Brain.shared.ready && phase == .open && s.lesson == .done && level > 1 && director.day == s.day }
    /// People a minute on a normal day, before the director has a say.
    var perMinute: Float {
        let crowd: Float = rushT > 0 ? 2.3 : dayPart < 0.2 && s.day > 1 ? 0.85 : dayPart > 0.5 && dayPart < 0.85 ? 1.2 : 1
        return Plan.perMinute(level) * crowd * (1 + 0.025 * Float(s.layout.wall + s.layout.back) + 0.04 * Float(stars(.figureRoom) + 2 * stars(.hall))) * talk * (crowded > 0 ? 1.8 : 1)          // a bigger store is easier to see
    }

    // ------------------------------------------------------------------ every five seconds
    func direct(_ dt: Float) {
        guard phase == .open, s.lesson == .done else { return }
        watchJohn(dt); lookAround()
        director.beat += dt
        guard director.beat >= Director.every else { return }
        director.beat = 0
        weigh()
        let gone = report.lost - today.empty; lostLately = max(0, gone - lostBefore); lostBefore = lostNow; lostNow = gone          // in the last ten seconds
        guard directed, !director.thinking, sheet == nil else { return }
        #if DEBUG
        let began = Date(); defer { if Self.tracing { directCost.append(Float(Date().timeIntervalSince(began) * 1000)) } }
        #endif
        let now = moment(log: 0), log = moment(), rare = customersHardly, people = world.people.compactMap { $0 as? Customer }.filter(undecided)
        let surprises = pool, today = s.day, asker = leastDoing == .ask && load < 3 ? people.first(where: \.fresh) : nil          // one at a time
        let stories = people.map { $0.story() + ($0 === asker ? " Customers hardly ask for advice." : "") }
        director.thinking = true
        Brain.shared.ask([
            .init(texts: [now], log: [log], lesson: .pace), .init(texts: [now + rare], log: [log + rare], lesson: .guest),
            .init(texts: [now], log: [log], lesson: .event), .init(texts: [now], log: [log], lesson: .rush),
            .init(texts: [moment(log: 0, brief: true)], lesson: .chore),
            .init(texts: stories, lesson: .fate),
            .init(texts: [now], options: Dictionary(uniqueKeysWithValues: surprises.map { ($0.rawValue, Prompts.surprise($0)) }))
        ]) { [weak self] r in
            guard let self else { return }
            director.thinking = false
            guard let r, r.count == 7, s.day == today, phase == .open, let pace = r[0].first, let who = r[1].first, let event = r[2].first, let rush = r[3].first, let chore = r[4].first else { return }
            director.pace = .init(rawValue: pace.best) ?? .steady
            director.guests = who.odds
            for (c, a) in zip(people, r[5]) where !c.done { c.fate = fair(.init(rawValue: a.best) ?? .buy, for: c) }
            rushHour(rush.best)
            surprise(event.best, r[6].first?.odds ?? [:], surprises)
            chores(chore.best)
            trace(log, short: now, pace: pace, who: who, event: event, rush: rush, chore: chore, people: people, stories: stories)
        }
    }
    private func undecided(_ c: Customer) -> Bool { c.part == 0 && c.role == .guest && !c.thief && !c.nervous && !c.regrets && !c.done && !c.bought && c.served == 0 && c.rude == nil && c.wish == nil && c.need == nil && c.inside }
    /// Nobody gets angry without a reason, and nobody leaves John after a perfect answer.
    private func fair(_ f: Director.Fate, for c: Customer) -> Director.Fate {
        switch f {
        case .angry: c.mood != .angry && c.mood != .unhappy ? .buy : world.people.contains { ($0 as? Customer)?.rude != nil } ? .leave : .angry          // one loud person at a time
        case .leave: c.helped == 2 || c.mood == .happy ? .buy : .leave
        case .ask: c.asking == nil && c.helped == nil && c.count == 0 ? .ask : .buy
        case .buy: .buy
        }
    }
    private func watchJohn(_ dt: Float) {
        today.open += secondsPassed(dt)
        let busy = current != nil || !jobs.isEmpty || !john.script.isEmpty
        if busy { director.idleSince = nil } else if let t = director.idleSince {
            if clock - t > 10 { note("waited with nothing to do", atTill ? "at the checkout" : "in the store"); today.idle += 10; director.idleSince = clock }
        } else { director.idleSince = clock }
        if director.beat + dt >= Director.every, load > 5 { today.packed += Int(Director.every) }
    }
    private func secondsPassed(_ dt: Float) -> Int { let a = Int(clock); defer { lastSecond = a }; return max(0, min(2, a - lastSecond)) }

    // ------------------------------------------------------------------ the rush hour
    func startRush(_ length: Float = Plan.rushLength) {
        rushed = true; rushT = length; nextGuest = 0.1; director.rushBegan = clock; today.rushes += 1
        show("Rush hour! Every tip counts double."); world.sound(.rush); haptic(false)
    }
    private func rushHour(_ a: String) {
        director.rushWished = a == director.rushWish ? director.rushWished + 1 : 1; director.rushWish = a
        if rushT > 0 {
            guard a == "end", clock - director.rushBegan > Director.rushShort else { return }
            rushT = 0; show("The rush is over. Well done!"); world.sound(.good)
        } else if a == "start", director.rushWished > 1 || (today.rushes == 0 && dayPart > 0.5), director.rushLeft >= Director.rushShort, dayPart > 0.15, dayPart < 0.9, clock - director.rushBegan > 70, trouble.isEmpty, onStage <= 0 {
            startRush(min(Plan.rushLength + 6, director.rushLeft))
        }
    }

    // ------------------------------------------------------------------ surprises
    /// How many surprises a day may have, at most.
    var surprisesToday: Int { level < 2 || s.day < 2 || s.lesson != .done ? 0 : level < 4 ? 1 : level < 30 ? 2 : 3 }
    /// What may happen now. Never two accidents on one day, and nothing twice within a few days.
    private var pool: [Special] {
        guard director.left > 0 else { return [] }
        let accident = today.events.contains { Special(rawValue: $0)?.accident == true }
        return Special.allCases.filter { fresh($0) && !($0.accident && accident) }
    }
    private func surprise(_ a: String, _ odds: [String: Float], _ pool: [Special]) {
        director.wished = a == director.wish ? director.wished + 1 : 1; director.wish = a
        let due = today.events.isEmpty && dayPart > 0.5 && load < 4          // no day without anything special
        guard due || (a != "none" && director.wished > 1), director.left > 0, dayPart > 0.1, dayPart < 0.86, rushT <= 0, trouble.isEmpty, clock - director.lastEvent > 45, !bots.values.contains(where: { $0.wild > 0 }) else { return }
        let mood = pool.filter { $0.nice == (a == "good") }, fit = mood.isEmpty ? pool : mood          // in the first levels there is not much to choose from
        // what has never happened comes first
        guard let x = fit.filter({ !s.told.contains("new-\($0.rawValue)") }).min(by: { $0.level < $1.level }) ?? fit.max(by: { (odds[$0.rawValue] ?? 0) + .random(in: 0...0.15) < (odds[$1.rawValue] ?? 0) + .random(in: 0...0.15) }) else { return }
        director.left -= 1; director.lastEvent = clock; director.wished = 0
        s.events = Array((s.events + [x.rawValue]).suffix(4)); today.events.append(x.rawValue)
        happen(x)
    }

    // ------------------------------------------------------------------ in the evening: what John can choose from
    enum Offer: Equatable {
        case gadget(Gadget), feature(Feature), staff(Staff)
        var key: String { switch self { case .gadget(let g): "g.\(g.rawValue)"; case .feature(let f): "f.\(f.rawValue)"; case .staff(let w): "s.\(w.rawValue)" } }
        var need: String { switch self { case .gadget(let g): Prompts.need(g); case .feature(let f): Prompts.need(f); case .staff(let w): Prompts.need(w) } }
    }
    func price(_ o: Offer) -> Int { switch o { case .gadget(let g): g.next(after: has(g))?.price ?? 0; case .feature(let f): f.price(star: stars(f) + 1); case .staff(let w): w.fee } }
    func affordable(_ o: Offer) -> Bool { switch o { case .gadget(let g): canBuy(g); case .feature(let f): s.cash - orderCost >= f.price(star: stars(f) + 1); case .staff(let w): canHire(w) } }
    /// Everything the shop could show at this level.
    var allOffers: [Offer] {
        Gadget.allCases.filter { ($0.next(after: has($0))?.level ?? 999) <= level }.map(Offer.gadget)
            + Feature.allCases.filter { stars($0) < $0.most && $0.level <= level && locked($0) == nil }.map(Offer.feature)
            + Staff.allCases.filter { !hired($0) && $0.level <= level && !($0 == .theo && !owns(.till2)) }.map(Offer.staff)
    }
    /// The things on offer. Without the director, or with only a few of them, that is everything.
    var picks: [Offer] { let all = allOffers; return s.picks.isEmpty ? all : all.filter { s.picks.contains($0.key) } }
    func offered(_ o: Offer) -> Bool { s.picks.isEmpty || s.picks.contains(o.key) }

    static let choices = 4
    /// Once a day, after closing. Reads the last two weeks and picks what helps this player most.
    func chooseOffers() {
        let all = allOffers
        guard Brain.shared.ready, s.lesson == .done, all.count > Self.choices else { s.picks = []; return }
        let dream = s.picks.last(where: { k in all.contains { $0.key == k && !affordable($0) } })          // what John is saving for stays
        let text = week(), today = s.day
        choosing = true
        Brain.shared.ask([.init(texts: [text], options: Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0.need) }))]) { [weak self] r in
            guard let self else { return }
            choosing = false
            guard let odds = r?.first?.first?.odds, s.day == today, phase == .evening else { s.picks = []; return }
            let best = all.sorted { (odds[$0.key] ?? 0) > (odds[$1.key] ?? 0) }
            var out: [Offer] = best.first(where: affordable).map { [$0] } ?? []          // there is always something to buy tonight, if the money is enough for anything
            func add(_ o: Offer?) { if let o, out.count < Self.choices, !out.contains(o) { out.append(o) } }
            add(best.first)
            add(all.first { $0.key == dream })
            func gadget(_ o: Offer) -> Bool { if case .gadget = o { return true }; return false }
            for kind in [true, false] where !out.contains(where: { gadget($0) == kind }) { add(best.first { gadget($0) == kind }) }          // always one gadget, because the shop during the day has only those, and one thing for the store
            for o in best { add(o) }
            s.picks = ["-"] + out.map(\.key)
            save()
            #if DEBUG
            log(["evening": s.day, "text": text, "picks": s.picks, "odds": odds.mapValues(Double.init)])
            #endif
        }
    }

    // ------------------------------------------------------------------ for test builds
    private func trace(_ text: String, short: String, pace: Brain.Answer, who: Brain.Answer, event: Brain.Answer, rush: Brain.Answer, chore: Brain.Answer, people: [Customer], stories: [String]) {
        #if DEBUG
        directorSays = "Guests: \(pace.best), best: \(who.best)\nEvent: \(event.best)\(director.left > 0 ? "" : " (no more today)")\nRush: \(rush.best)\nSmall jobs: \(chore.best)\nCustomers: \(people.compactMap { c in c.fate.map { "\(c.kindOfPerson.split(separator: " ").last ?? "") \($0.rawValue)" } }.joined(separator: ", "))\n\n\((johnHardly + [customersHardly]).joined(separator: " "))\n\n\(text)"
        log(["ms": Brain.shared.took, "t": Int(clock), "day": s.day, "level": level, "load": load, "text": text, "short": short, "pace": pace.best, "who": who.best, "event": event.best, "rush": rush.best, "chore": chore.best, "did": director.did.map(\.rawValue), "in rush": rushT > 0, "people": zip(people, stories).map { ["text": $1, "fate": $0.fate?.rawValue ?? "", "score": Double($0.score)] as [String: Any] }, "john hardly": johnHardly.joined(separator: " "), "customers hardly": customersHardly])
        #endif
    }
    #if DEBUG
    /// With `-trace`: how smooth the picture is, while the model works and while it rests.
    func timeFrame(at t: Double) {
        guard Self.tracing else { return }
        defer { lastFrame = t }
        guard lastFrame > 0, phase == .open, t - lastFrame < 2 else { return }
        frames[director.thinking ? 1 : 0].append(Float(t - lastFrame) * 1000)
        if t - lastFrame > 0.025 { lateFrames.append([Double(clock), Double(director.beat), (t - lastFrame) * 1000]) }          // when, seconds after the last question, how long
        guard frames[0].count + frames[1].count >= 1200 else { return }
        func sum(_ f: [Float]) -> [String: Any] { let o = f.sorted(); return ["n": o.count, "middle": o.isEmpty ? 0 : Double(o[o.count / 2]), "worst": Double(o.last ?? 0), "late": o.filter { $0 > 25 }.count] }
        log(["frames resting": sum(frames[0]), "frames thinking": sum(frames[1]), "main ms": directCost.map(Double.init), "late": lateFrames])
        frames = [[], []]; directCost = []; lateFrames = []
    }
    static let tracing = ProcessInfo.processInfo.arguments.contains("-trace")
    /// With `-trace`, every decision goes into a file that can be read on the Mac.
    func log(_ x: [String: Any]) {
        guard Self.tracing, let d = try? JSONSerialization.data(withJSONObject: x) else { return }
        let f = URL.applicationSupportDirectory.appending(path: "director.jsonl")
        if !FileManager.default.fileExists(atPath: f.path) { FileManager.default.createFile(atPath: f.path, contents: nil) }
        guard let h = try? FileHandle(forWritingTo: f) else { return }
        h.seekToEndOfFile(); h.write(d + Data("\n".utf8)); try? h.close()
    }
    #endif
}
