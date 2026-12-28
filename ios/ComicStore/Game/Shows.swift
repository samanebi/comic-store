import Foundation
import simd

/// Theme days. Nobody has to have one: the player invites them, pays for them and keeps the decoration.
extension Style {
    struct Offer { let level: Int, fee: Int, kinds: [Kind], text: String }
    var offer: Offer? {
        switch self {
        case .home: nil
        case .manga: Offer(level: 12, fee: 120, kinds: [.manga], text: "Cat ears, pink paper and a lucky cat at the door.")
        case .hero: Offer(level: 15, fee: 180, kinds: [.hero], text: "Everybody comes with a cape. Some try to fly.")
        case .horror: Offer(level: 18, fee: 250, kinds: [.horror], text: "Pumpkins, purple light and very pale customers.")
        case .space: Offer(level: 22, fee: 350, kinds: [.scifi], text: "A rocket at the entrance. Helmets stay on.")
        case .winter: Offer(level: 24, fee: 450, kinds: [.hero, .manga], text: "Only in winter. A snowman watches the door.")
        case .retro: Offer(level: 26, fee: 550, kinds: [.scifi, .hero], text: "Neon, big hair and a ghost from an old game.")
        case .con: Offer(level: 30, fee: 900, kinds: [.hero, .manga, .scifi], text: "Comic con in your store! Costumes everywhere, and a very long line.")
        case .festival: Offer(level: 45, fee: 2000, kinds: [.manga, .hero, .horror], text: "The whole street has a party, and it starts at your door.")
        }
    }
}

/// A small goal for the day. Reaching it is nice, missing it costs nothing.
struct Aim: Codable, Equatable {
    enum What: String, Codable, CaseIterable { case sell, happy, row, sweep, answer, tips, figures, tidy, find, check }
    var what: What, need: Int, have = 0, prize: Int, big = false
    var done: Bool { have >= need }
    var text: String {
        switch what {
        case .sell: "Sell \(need) comics"
        case .happy: "\(need) very happy customers"
        case .row: "\(need) happy in a row"
        case .sweep: "Sweep up \(need) times"
        case .answer: need == 1 ? "One perfect answer" : "\(need) perfect answers"
        case .tips: "Collect $\(need) in tips"
        case .figures: "Sell \(need) figures"
        case .tidy: "Put \(need) comics back"
        case .find: need == 1 ? "Find a comic for somebody" : "Find \(need) comics for people"
        case .check: "Judge a returned comic right"
        }
    }
}

extension Game {
    // ------------------------------------------------------------------ theme days
    /// The one that is booked. In the evening the store already wears it for tomorrow.
    var showToday: Style? { s.show.flatMap(Style.init) }
    var style: Style { showToday ?? Style(rawValue: s.look) ?? .home }
    enum ShowState: Equatable { case level(Int), winter, booked, wait(Int), ready }
    func state(of x: Style) -> ShowState {
        guard let o = x.offer else { return .ready }
        if level < o.level { return .level(o.level) }
        if s.show == x.rawValue { return .booked }
        if x == .winter, tomorrowSeason != .winter { return .winter }
        if s.day + 1 < s.nextShow { return .wait(s.nextShow - s.day - 1) }
        return .ready
    }
    private var tomorrowSeason: Season { s.seasonDay >= 7 && !(s.seasonIndex == 0 && level < 11) && !(s.seasonIndex == 2 && level < 21) ? Season(rawValue: (s.seasonIndex + 1) % 4)! : season }
    func canBook(_ x: Style) -> Bool { phase == .evening && s.show == nil && state(of: x) == .ready && s.cash - orderCost >= (x.offer?.fee ?? .max) }
    func book(_ x: Style) {
        guard canBook(x), let o = x.offer else { return haptic(false) }
        s.cash -= o.fee; s.show = x.rawValue; s.told.insert("show-\(x.rawValue)")
        world.sound(.cheer); haptic(false)
        s.order = suggestedOrder()
        furnish(); confetti(V2(130, 120)); save()
    }
    /// Changed their mind: nothing was built yet, so the money comes back.
    func unbook() { guard phase == .evening, let x = showToday else { return }; s.cash += x.offer?.fee ?? 0; s.show = nil; s.order = suggestedOrder(); furnish(); world.sound(.close); save() }
    func wearLook(_ x: Style) { guard x == .home || s.looks.contains(x.rawValue) else { return }; s.look = x.rawValue; world.sound(.gift); haptic(true); furnish(); save() }
    func confetti(_ p: V2) { world.spark(V3(p.x, p.y, 70), 60, showToday?.colors.flags ?? [0xffd84a, 0xffffff, 0xcf3f33], up: 80, out: 90, paper: true) }
    func cheerForShow() {
        guard let x = showToday else { return }
        confetti(V2(110, 110)); confetti(V2(200, 250)); world.sound(.cheer); show("\(x.name) starts now!")
    }
    /// More people come when there is something to see, or something to talk about.
    var talk: Float { 1 + s.buzz + (showToday == nil ? 0 : 0.35) }

    // ------------------------------------------------------------------ the day begins and ends
    func dayBegins() {
        clearTrouble()
        once = []; copies = 0; tokens = 0; stuckGame = false; onStage = 0; crowded = 0
        if boost > 0 { boost = 0; gearUp() }
        slow = 0; slowRest = 0; slowLeft = 0; slowWait = 0
        for p in world.people { p.rate = 1 }
        world.things.removeAll { if case .page = $0.kind { return true }; return false }
        for r in bots.values where !r.body.off { r.way = nil; r.goal = nil; r.wild = 0; r.step = 0; r.bay = -1; if r.load > 0 { s.inventory[r.kind.rawValue] += r.load; r.load = 0 }; r.body.p = r.home; r.body.z = 0 }
        for p in team.values { p.unload?(); p.unload = nil; p.job = nil; p.script.clear(); p.set(.idle); p.fig.held = .none; p.stand = .idle; p.bar = -1; let q = post(p.who); p.pos = V2(q.x, q.y); p.turn(q.z) }
        if let x = showToday { for k in x.offer?.kinds ?? [] where openKinds.contains(k) { s.hype[k.rawValue] = max(1.6, s.hype[k.rawValue]) } }
        if owns(.parcels) { s.parcels = min(3, s.parcels + 1); furnish() }
        today = DayLog(day: s.day, level: level); pulse = [(0, 0, 0)]; lostLately = 0; lostBefore = 0; lostNow = 0; lastSecond = 0; directorSays = ""
        lastReturn = -20
        habits = Habits()
        director.begin(day: s.day, surprises: Brain.shared.ready ? surprisesToday : 0)          // otherwise the old plan is in charge of them today
        planDay(); newAim(); layPage()
    }
    func dayEnds() {
        for p in world.people where p is Pupil { p.gone = true }
        slow = 0; slowLeft = 0; for p in world.people { p.rate = 1 }
        clearTrouble(); plans = []; mess = 0; onStage = 0
        if let a = s.aim { if !a.done { s.aims = 0 }; s.aim = nil }
        if tokens > 0 { s.cash += tokens; report.sales += tokens; tokens = 0 }
        weigh(); closeDiary()
        if let x = showToday {
            s.shows += 1; s.nextShow = s.day + 4; s.show = nil
            if !s.looks.contains(x.rawValue) { s.looks.append(x.rawValue); show("The \(x.name) decoration is yours now. Look at Events.") }
        }
        furnish()
    }
    func overnight() {
        for k in s.team.keys where !s.resting.contains(k) { s.team[k, default: 0] += 1 }
        s.buzz = clamp(s.buzz * 0.55, -0.12, 0.4)
        if abs(s.buzz) < 0.02 { s.buzz = 0 }
    }
    func nightNews() -> String? { let t = tomorrow; tomorrow = ""; return t.isEmpty ? nil : t }

    // ------------------------------------------------------------------ the goal of the day
    func newAim() {
        s.aim = nil
        guard s.lesson == .done, s.day >= 4, level >= 3 else { return }
        let guests = Plan.perMinute(level) * Plan.dayLength(s.day) / 60 * talk
        if showToday != nil { s.aim = Aim(what: .sell, need: max(8, Int(guests * 0.95) / 5 * 5), prize: (showToday?.offer?.fee ?? 100) * 3 / 4, big: true); return }
        var pool: [Aim.What] = [.sell, .happy, .row, .answer, .tips]
        if !here(.gus), has(.robot) < 2 { pool.append(.sweep) }
        if owns(.figures) { pool.append(.figures) }
        if !here(.nora) { pool.append(.tidy) }
        if !here(.ines) { pool.append(.find) }
        pool.append(.check)
        let w = pool.randomElement()!, prize = 10 + level * 3
        let need: Int
        switch w {
        case .sell: need = max(6, Int(guests * 0.75) / 5 * 5)
        case .happy: need = max(3, Int(guests * 0.3))
        case .row: need = min(12, 4 + level / 10)
        case .sweep: need = 4 + min(4, level / 10)
        case .answer: need = 1 + min(2, level / 15)
        case .tips: need = max(10, Int(guests * 0.75) * coinValue / 5 * 5)
        case .figures: need = 2
        case .tidy: need = 3 + min(3, level / 10)
        case .find: need = level < 12 ? 1 : 2
        case .check: need = 1
        }
        s.aim = Aim(what: w, need: need, prize: prize)
    }
    func progress(_ w: Aim.What, _ n: Int = 1, total: Bool = false) {
        guard var a = s.aim, a.what == w, !a.done, n > 0, phase == .open || phase == .closing else { return }
        a.have = total ? max(a.have, min(a.need, n)) : min(a.need, a.have + n)
        s.aim = a
        guard a.done else { return }
        s.aims += 1
        let row = s.aims % 3 == 0, n = a.prize * (row ? 2 : 1)
        s.cash += n; report.tips += n; gain(5 + level / 6)
        world.sound(.gift); haptic(false)
        world.float(V3(john.pos.x, john.pos.y, 92), "GOAL! +$\(n)", 0xffd84a, big: false); confetti(john.pos)
        show(row ? "Three goals in a row: double prize!" : "Goal of the day done: +$\(n).")
    }
}
