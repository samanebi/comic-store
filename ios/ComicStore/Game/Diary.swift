import Foundation
import simd

/// Everything the directors know about one day. The last two weeks stay in the saved game, and nothing leaves the phone.
struct DayLog: Codable {
    /// t: seconds since the store opened
    struct Act: Codable { var t: Int, what: String, at: String }
    struct Visit: Codable { var t: Int, who: String, trait: String }
    var day = 1, level = 1
    var acts: [Act] = []                           // where John went and what he did there
    var visits: [Visit] = []                       // who came in, and what they are like
    var money: [Int] = [], xp: [Int] = []          // earned in every minute of the day
    var events: [String] = [], rushes = 0
    var bought: [String] = []                      // in the evening, or in the shop during the day
    var cash = 0
    // how it went
    var buyers = 0, gaveUp = 0, empty = 0, right = 0, wrong = 0, ignored = 0, dirt = 0, stolen = 0, jams = 0, coins = 0
    var waits: [Int] = []                          // seconds in the line, for everybody who paid or gave up
    var more: [String: Int]?                       // the small jobs that went wrong. See Chores.swift
    var idle = 0, packed = 0, open = 0             // seconds with nothing to do, with too much to do, and all of them

    var income: Int { money.reduce(0, +) }
    var experience: Int { xp.reduce(0, +) }
    var minutes: Float { max(0.5, Float(open) / 60) }
    var wait: Float { waits.isEmpty ? 0 : Float(waits.reduce(0, +)) / Float(waits.count) }
    func times(_ what: String) -> Int { acts.lazy.filter { $0.what == what }.count }
}

extension Game {
    // ------------------------------------------------------------------ writing it down
    /// John goes somewhere and does something.
    func note(_ what: String, _ at: String) {
        guard phase == .open || phase == .closing || phase == .morning else { return }
        today.acts.append(.init(t: Int(clock), what: what, at: at))
    }
    func note(_ j: Job) {
        switch j {
        case .shelf(let b): note("filled the shelf", "at \(Kind.at(bay: b).name.lowercased())")
        case .fetch: note("fetched a box", "in the back room")
        case .till: note("stood", "at the checkout")
        case .sweep: note("swept the floor", "in the store")
        case .answer: note("answered a question", "in the store")
        case .confront: note("talked to a difficult customer", "in the store")
        case .door: note(phase == .morning ? "opened the store" : "closed the store", "at the door")
        case .figures: note("filled the figure shelf", "at the figures")
        case .island: note("filled the middle shelf", "in the middle of the store")
        case .repair: note("repaired a robot", "in the store")
        case .fix: note("fixed something broken", "in the store")
        case .comfort: note("helped a lost child", "in the store")
        case .pet: note("petted the cat", "in the store")
        case .tidy: note("put a comic back", "on the shelf")
        case .find: note("found a comic for a customer", "at the shelf")
        case .check: note("checked a returned comic", "in the store")
        case .page: note("picked up a torn page", "in the store")
        case .use(let p):
            switch p {
            case .can: note("emptied the trash", "at the bin")
            case .desk: note("looked at an old comic", "at the desk")
            case .arcade: note("took care of the games", "at the arcade")
            case .stage: note("started a show", "on the stage")
            case .print: note("printed a comic", "at the printer")
            case .parcels: note("packed a parcel", "at the packing table")
            case .till2: note("stood", "at the second checkout")
            case .mirror: note("looked into the mirror", "at the mirror")
            default: note("used something", "in the store")
            }
        }
    }
    func note(visit c: Customer) { today.visits.append(.init(t: Int(clock), who: c.kindOfPerson, trait: c.trait)) }
    /// Bought in the evening, when the page of the day is already in the diary, or during the day.
    func note(bought x: String) { if phase == .evening, let i = s.diary.indices.last, s.diary[i].day == s.day { s.diary[i].bought.append(x) } else { today.bought.append(x) } }
    func closeDiary() {
        today.cash = s.cash; today.stolen = report.stolen; today.jams = report.jams; today.buyers = report.buyers; today.gaveUp = report.lost - today.empty
        s.diary = Array((s.diary.filter { $0.day != s.day } + [today]).suffix(14))
        #if DEBUG
        let d = today
        log(["day over": d.day, "level": d.level, "guests": d.visits.count, "buyers": d.buyers, "income": d.income, "xp": d.experience, "gave up": d.gaveUp, "empty": d.empty, "answers": [d.right, d.wrong, d.ignored], "rushes": d.rushes, "events": d.events, "idle": d.idle, "packed": d.packed, "seconds": d.open, "wait": Int(d.wait), "lost": report.lost, "jobs": Dictionary(d.acts.map { ($0.what, 1) }, uniquingKeysWith: +), "more": d.more ?? [:], "without John": Dictionary(uniqueKeysWithValues: habits.longest.map { ($0.key.rawValue, Int($0.value)) }), "mood": Double(report.mood)])
        #endif
    }
    /// Adds what came in since the last look. Called every five seconds.
    func weigh() {
        let m = report.sales + report.tips, x = report.xp, i = Int(clock / 60)
        while today.money.count <= i { today.money.append(0); today.xp.append(0) }
        today.money[i] += m - (pulse.last?.money ?? 0); today.xp[i] += x - (pulse.last?.xp ?? 0)
        pulse.append((clock, m, x))
        if pulse.count > 13 { pulse.removeFirst(pulse.count - 13) }
    }
    /// Per minute, measured over the last minute.
    var rate: (money: Float, xp: Float) {
        guard let a = pulse.first, let b = pulse.last, b.t - a.t > 1 else { return (0, 0) }
        return (Float(b.money - a.money) / (b.t - a.t) * 60, Float(b.xp - a.xp) / (b.t - a.t) * 60)
    }
    /// What a minute usually brings: yesterday, or a guess for this level.
    var usual: (money: Float, xp: Float) {
        if let d = s.diary.last, d.open > 60 { return (Float(d.income) / d.minutes, Float(d.experience) / d.minutes) }
        let n = Plan.perMinute(level); return (n * 9, n * 6)
    }

    // ------------------------------------------------------------------ the same in words, because the model reads words much better than numbers
    static func times(_ t: Int, length: Float) -> String { let m = 9 * 60 + Int(min(1, Float(t) / length) * 540); return String(format: "%02d:%02d", m / 60, m % 60) }
    /// How much there is to do right now.
    var load: Int { balloons().filter { $0.icon != .page }.count + jobs.count + (current == nil ? 0 : 1) + world.people.lazy.filter { let c = $0 as? Customer; return c?.rude != nil || ((c?.asking != nil || c?.need != nil) && c?.attended == false) }.count }
    private static func number(_ n: Int) -> String { n < 13 ? ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve"][n] : "\(n)" }

    /// This moment, the most important things first. `brief`: only what matters for the small jobs, because the rest drowns it.
    func moment(log: Int = 6, brief: Bool = false) -> String {
        let inside = world.people.compactMap { $0 as? Customer }.filter { !$0.done && $0.inside }, n = inside.count, room = Float(n) / Float(max(1, Plan.guests(level)))
        let queue = lines.flatMap { $0 }, worst = queue.map(\.waited).max() ?? 0, need = load
        var t: [String] = []
        t.append(n == 0 ? "The store is empty." : n == 1 ? "Only one customer is in the store." : "\(Self.number(n)) customers are in the store. " + (room < 0.35 ? "It is quiet." : room < 0.75 ? "It is lively." : "It is packed."))
        t.append(need == 0 ? "John has nothing to do and waits." : need == 1 ? "John has one thing to do and keeps up easily." : need < 4 ? "John is busy but in control." : need < 6 ? "John has many things to do and struggles." : "John is overwhelmed and cannot keep up.")
        t.append(queue.isEmpty ? "There is no line." : queue.count < 3 && worst < 0.5 ? "The line is short and patient." : queue.count < 3 ? "The line is short but impatient." : worst < 0.5 ? "The line is long but patient." : "The line is long and angry.")
        let bad = inside.filter { $0.mood == .angry || $0.mood == .unhappy }.count, good = inside.filter { $0.mood == .happy }.count, open = inside.filter { $0.asking != nil && !$0.attended }.count
        if n > 0, !brief || bad > 0 { t.append(bad == 0 && good * 2 >= n ? "Customers are happy." : bad == 0 ? "Everybody is calm." : bad * 2 >= n ? "Most customers are angry." : "\(Self.number(bad)) \(bad == 1 ? "customer is" : "customers are") angry.") }
        if open > 0 { t.append(open == 1 ? "One question is unanswered." : "\(Self.number(open)) questions are unanswered.") }
        let waiting = inside.filter { !$0.attended }
        if waiting.contains(where: \.searching) { t.append("Somebody cannot find a comic.") }
        if waiting.contains(where: \.returning) { t.append("Somebody wants to return a comic.") }
        if !strays.isEmpty { t.append(strays.count == 1 ? "One comic lies on the floor." : "\(Self.number(strays.count)) comics lie on the floor.") }
        if lostLately > 0 { t.append(lostLately == 1 ? "Somebody just left angry." : "\(Self.number(lostLately)) people just left angry.") } else if streak >= 4, !brief { t.append("\(Self.number(streak)) happy customers in a row.") }
        for q in trouble { t.append(q.kind == .leak ? "Water leaks from the ceiling." : q.kind == .pile ? "A shelf fell down." : "The lights are out.") }
        let gaps = openBays.filter { comicsAt($0).count < 4 }.count, dirt = world.decals.filter { $0.kind != 6 }.count
        if gaps > 0, !brief { t.append(gaps == 1 ? "One shelf is almost empty." : "\(Self.number(gaps)) shelves are almost empty.") }
        if dirt > 2, !brief { t.append("The floor is dirty.") }
        if rushT > 0 { t.append("It is rush hour.") }
        guard !brief else { return (t + johnHardly).joined(separator: " ") }
        let r = rate, u = usual
        func pace(_ a: Float, _ b: Float) -> String { a < b * 0.55 ? "slowly" : a > b * 1.4 ? "quickly" : "at a normal speed" }
        if clock > 25 {
            t.append("Money comes in \(pace(r.money, u.money)): $\(Int(r.money)) a minute, $\(report.sales + report.tips) today.")
            t.append("XP grows \(pace(r.xp, u.xp)): \(Int(r.xp)) a minute, \(report.xp) today.")
        }
        guard log > 0 else { return t.joined(separator: " ") }
        let long = Plan.dayLength(s.day)
        if n > 0 { t.append("In the store now: " + inside.prefix(6).map { "\($0.kindOfPerson) \($0.doing), \($0.feeling)" }.joined(separator: "; ") + ".") }
        let came = today.visits.suffix(log / 2)
        if !came.isEmpty { t.append("Came in lately: " + came.map { "\(Self.times($0.t, length: long)) \($0.who), \($0.trait)" }.joined(separator: "; ") + ".") }
        let did = today.acts.suffix(log)
        if !did.isEmpty { t.append("John today: " + did.map { "\(Self.times($0.t, length: long)) \($0.what) \($0.at)" }.joined(separator: "; ") + ".") }
        return t.joined(separator: " ")
    }

    /// The last two weeks: what went wrong comes first, then every day in one line.
    func week() -> String {
        let last = Array(s.diary.suffix(3)), n = Float(max(1, last.count))
        func per(_ f: (DayLog) -> Int) -> Float { Float(last.reduce(0) { $0 + f($1) }) / n }
        let guests = max(1, per { $0.visits.count })
        var t: [(Float, String)] = []          // how bad it was, and the words for it
        func say(_ much: Float, _ words: String) { if much > 1 { t.append((much, words)) } }
        let waiting = last.map(\.wait).max() ?? 0
        say(per(\.gaveUp) / guests * 14, "Customers gave up in the long line and left angry, \(Int(per(\.gaveUp).rounded(.up))) every day.")
        say(waiting / 9, "Customers waited \(Int(waiting)) seconds at the checkout. The line was slow.")
        say(per(\.empty) / guests * 14, "Customers found an empty shelf \(Int(per(\.empty).rounded(.up))) times a day.")
        say(per { $0.times("filled the shelf") } / 9, "John filled the shelves \(Int(per { $0.times("filled the shelf") })) times a day and carried many boxes.")
        say(per(\.dirt) / 7, "The floor got dirty and John swept \(Int(per(\.dirt))) times a day.")
        say(per(\.wrong), "Customers asked questions and John gave \(Int(per(\.wrong).rounded(.up))) wrong answers a day.")
        say(per(\.ignored), "Nobody answered \(Int(per(\.ignored).rounded(.up))) questions a day.")
        say(per { $0.times("put a comic back") } / 5, "Customers left comics on the floor and John put \(Int(per { $0.times("put a comic back") }.rounded(.up))) of them back every day.")
        say(per { $0.times("found a comic for a customer") } / 3, "John looked for a comic on the shelves for \(Int(per { $0.times("found a comic for a customer") }.rounded(.up))) customers a day.")
        say(per { $0.counted("unhelped") } * 1.2, "Nobody helped \(Int(per { $0.counted("unhelped") }.rounded(.up))) customers a day who needed John.")
        say(per { $0.counted("fooled") + $0.counted("unfair") } * 1.2, "Customers returned comics and John did not see if they were damaged.")
        say(per(\.coins) / 22, "John picked up \(Int(per(\.coins))) tips from the floor every day.")
        say(per { $0.stolen } / 14, "Thieves left with comics worth $\(Int(per { $0.stolen })) a day.")
        say(per(\.jams) / 1.5, "People got stuck because the store is too small.")
        say(per { $0.times("fixed something broken") + $0.times("repaired a robot") } * 0.9, "Robots, pipes or shelves broke and John had to repair them.")
        say(Float(s.worn) / 6, "\(s.worn) old worn comics lie around and nobody buys them.")
        let packed = per(\.packed) / max(1, per(\.open)), idle = per(\.idle) / max(1, per(\.open))
        say(packed * 6, "John walked from one job to the next and was too slow for all of them.")
        say(idle * 3, "John often had nothing to do. The days are too easy and need something new.")
        if temp > 26 || (season == .summer && level >= 11) { say(isOn(.ac) ? 0 : 1.6, "It was too hot in the store.") }
        if season == .winter { say(isOn(.heater) ? 0 : 1.6, "It was too cold in the store.") }
        var out = t.sorted { $0.0 > $1.0 }.prefix(5).map(\.1)
        if out.isEmpty { out = ["The days went well. Customers were happy and John kept up. He wants something new."] }
        for d in s.diary.suffix(7).reversed() {
            var c: [String: Int] = [:]; for a in d.acts { c[a.what == "stood" ? "stood \(a.at)" : a.what, default: 0] += 1 }
            let did = c.sorted { $0.value > $1.value }.prefix(4).map { "\($0.key) \($0.value) times" }.joined(separator: ", ")
            out.append("Day \(d.day): \(d.visits.count) customers, $\(Int(Float(d.income) / d.minutes)) and \(Int(Float(d.experience) / d.minutes)) XP a minute. John \(did.isEmpty ? "rested" : did)." + (d.bought.isEmpty ? "" : " He bought \(d.bought.joined(separator: ", "))."))
        }
        return out.joined(separator: " ")
    }
}

extension Customer {
    enum Mood { case angry, unhappy, fine, happy }
    var kindOfPerson: String { switch role { case .guest: ["a student", "a collector", "a skater", "an office worker", "a parent"][sort.rawValue]; case .rich: "a rich collector"; case .teacher: "a teacher"; case .critic: "a critic"; case .alien: "an alien"; case .film: "a film maker"; case .star: "a famous artist"; case .seller: "a seller"; case .family: "a mother"; case .returner: "a customer with a returned comic" } }
    var trait: String { ["reads for a long time", "buys several comics", "quick and impatient", "often needs advice", "comes with a child"][sort.rawValue] }
    /// 0 when they just joined the line, 1 when they give up.
    var waited: Float { if let a = asking ?? needed, !attended { return clamp((world.time - a) / (maxWait * 0.8)) }; return since.map { served > 0 ? 0 : clamp((world.time - $0) / maxWait) } ?? 0 }
    var inside: Bool { pos.x < 262 && pos.y < 300 + game.s.layout.deep }
    var mood: Mood { rude != nil || waited > 0.6 || score < 2.5 ? .angry : waited > 0.35 || score < 4.2 ? .unhappy : score >= 6.2 ? .happy : .fine }
    var feeling: String {
        if rude != nil { return "furious" }
        if asking != nil, !attended { return waited > 0.5 ? "angry because nobody answers" : "has a question" }
        if need != nil, !attended { return waited > 0.5 ? "angry because nobody helps" : "in need of help" }
        if since != nil, served == 0, waited > 0.35 { return waited > 0.6 ? "angry because the line is slow" : "impatient" }
        switch mood { case .angry: return "angry"; case .unhappy: return "unhappy"; case .fine: return "fine"; case .happy: return "happy" }
    }
    var doing: String {
        if rude != nil { return "shouts at everybody" }
        if asking != nil { return "waits for advice" }
        if searching { return "cannot find a comic" }
        if returning { return "wants to return a comic" }
        if bought { return "leaves with a bag" }
        if since != nil { return "waits in line" }
        if seated || act == .read || act == .sitRead { return "reads a comic" }
        return bay >= 0 ? "looks at the shelf" : "looks around"
    }
    /// One person, for the question what they do next.
    func story() -> String {
        let who = kindOfPerson, long = Int(world.time - cameIn)
        var t = ["\(who.prefix(1).uppercased())\(who.dropFirst()) \(doing). They feel \(feeling).", "They are somebody who \(["reads for a long time", "buys several comics", "is quick and impatient", "often needs advice", "comes with a child"][sort.rawValue])."]
        if missed { t.append("The shelf they wanted was empty.") }
        if brought { t.append("John brought them the comic they wanted.") } else if let g = helped { t.append(g == 2 ? "John gave them a perfect answer." : g == 1 ? "John's answer was half right." : "John gave them the wrong comic.") }
        if count > 0, missed == false { t.append("They found a comic they like.") }
        if since != nil, served == 0 { t.append("They wait in line for \(Int(world.time - since!)) seconds.") }
        if game.world.decals.count > 3 { t.append("The floor is dirty.") }
        t.append(long < 9 ? "They just came in." : "They are here for \(long) seconds.")
        return t.joined(separator: " ")
    }
}
