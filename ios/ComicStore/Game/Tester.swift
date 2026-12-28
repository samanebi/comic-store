#if DEBUG
import Foundation
import simd

/// Shortcuts for trying things out. They are only in test builds. The player's own game is put aside before the first change.
extension Game {
    enum Shopping: String, CaseIterable { case keep = "Keep mine", all = "Buy all", best = "All stars" }

    private var ownGame: URL? { file?.deletingLastPathComponent().appending(path: "store_mine.json") }
    /// The own game waits beside the test game. It is never written over.
    var parked: Bool { ownGame.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }
    private func keepOwnGame() {
        guard !s.testing, let file, let ownGame else { return }
        if phase != .title { save() }                                  // the title picture plays with its own numbers
        if !parked { try? FileManager.default.copyItem(at: file, to: ownGame) }
        s.testing = true
    }
    /// Ends the test and brings the real game back.
    func backToOwnGame() {
        guard let file, let ownGame else { return }
        try? FileManager.default.removeItem(at: file)
        try? FileManager.default.moveItem(at: ownGame, to: file)       // no file there: they had not started yet
        restart()
    }
    private func restart() {
        tester = false; sheet = nil; paused = false; planning = false
        begin()
    }

    static func season(level: Int, day: Int) -> (index: Int, day: Int) {
        var i = (day - 1) / 7
        if level < 11 { i = 0 } else if level < 21, i % 4 == 3 { i -= 1 }          // the first summer and the first winter wait
        return (i, (day - 1) % 7 + 1)
    }
    /// Starts the morning of any day at any level.
    func jump(level: Int, day: Int, shopping: Shopping) {
        if phase == .title { s = file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Save.self, from: $0) } ?? Save() }
        keepOwnGame()
        if phase != .title { s.shelves = world.scene.comics }
        s.testing = true; s.lesson = .done; s.level = level; s.xp = 0; s.day = day; s.news = ""; s.dirt = []; s.picks = []
        (s.seasonIndex, s.seasonDay) = Self.season(level: level, day: day)
        if shopping != .keep {
            for f in Feature.allCases where f.level <= level { s.stars[f.rawValue] = shopping == .best ? f.most : max(1, stars(f)) }
            for g in Gadget.allCases { s.gadgets[g.rawValue] = max(has(g), g.steps.filter { $0.level <= level }.count) }
            s.layout.wall = wallMost
            buildRooms()
            let l = s.layout.pulled(to: backMost); if problem(with: l) == nil { s.layout = l }
            if let l = bestPlan() { s.layout = l.0 }
            for w in Staff.allCases where w.level <= level { s.team[w.rawValue] = s.team[w.rawValue] ?? 0 }
            if shopping == .best { for x in Style.allCases where (x.offer?.level ?? 999) <= level && !s.looks.contains(x.rawValue) { s.looks.append(x.rawValue) } }
            s.rare = owns(.glass) ? rareRoom : 0
            s.pages = max(s.pages, max(0, pagesOpen - 2)); s.broken = []
            for (k, v) in [("rival", 51), ("school", 61), ("noise", 74), ("offer", 95)] where v < level { s.told.insert("card-\(k)") }
        }
        s.cash = max(s.cash, 150 + level * 40)
        buildRooms()
        if problem(with: s.layout) != nil { tidyAll() }
        fill()
        world.decals = []
        write(); restart()
        if (level - 1) % 10 == 0, level > 1, Plan.chapter(level) <= Plan.builtChapters { sheet = .chapter(Plan.chapter(level)) }
    }
    /// Full shelves and a full back room.
    private func fill() {
        for k in Kind.allCases { s.inventory[k.rawValue] = max(40, s.inventory[k.rawValue]) }
        for b in openBays { s.shelves[b] = .init(repeating: true, count: 16) }
        if owns(.glass) { s.rare = rareRoom }
        s.shown = figureRoom; s.figures = owns(.figures) ? max(8, s.figures) : 0
        s.island = (0..<islandRoom).map { _ in openKinds.randomElement()!.rawValue }
    }
    func fillEverything() { keepOwnGame(); s.shelves = world.scene.comics; fill(); furnish(); world.sound(.stock) }
    func money(_ n: Int) { keepOwnGame(); s.cash += n; world.sound(.coin) }

    /// Has it at once, for nothing. 0 takes it away.
    func have(_ f: Feature, _ n: Int) {
        keepOwnGame()
        s.shelves = world.scene.comics
        let had = stars(f)
        s.stars[f.rawValue] = n == 0 ? nil : n
        switch f {
        case .space: s.layout.wall = wallMost
        case .figures: if had == 0 { findPlace(for: .figures); s.figures = max(8, s.figures) }; s.shown = figureRoom
        case .island: if had == 0 { findPlace(for: .island) }; s.island = (0..<islandRoom).map { _ in openKinds.randomElement()!.rawValue }
        case .island2, .island3: if had == 0, n > 0, let p = f.piece, !findPlace(for: p) { s.stars[f.rawValue] = nil; return show("No room for that. Make the store bigger first.") }; s.island = (0..<islandRoom).map { _ in openKinds.randomElement()!.rawValue }
        case .figureRoom, .hall, .office: buildRooms(); s.shown = figureRoom
        case .shelf2: if n > 0 { for b in 0..<2 { s.shelves[b] = .init(repeating: true, count: 16) } } else { for b in 0..<2 { s.shelves[b] = .init(repeating: false, count: 16) }; s.island = s.island.filter { $0 < 2 } }
        case .space2: let l = s.layout.pulled(to: backMost); if problem(with: l) == nil { s.layout = l }
        case .glass: s.rare = n > 0 ? rareRoom : 0
        default: if had == 0, let p = f.piece, !findPlace(for: p) { s.stars[f.rawValue] = nil; return show("No room for that. Make the store bigger first.") }
        }
        buildRooms()                                                   // some things bring their room along
        if problem(with: s.layout) != nil { tidyAll() }
        furnish(); world.sound(.gift)
    }
    func have(_ g: Gadget, _ n: Int) { keepOwnGame(); s.gadgets[g.rawValue] = n; gearUp(); world.sound(.gift) }

    func have(_ w: Staff, _ on: Bool) { keepOwnGame(); s.team[w.rawValue] = on ? 0 : nil; s.resting.remove(w.rawValue); muster(); world.sound(.gift) }
    func happenNow(_ x: Special) {
        guard unlock() else { return show("Open the store first.") }
        if x == .seller, !owns(.desk) { return show("This needs the old comics desk.") }
        if x == .cat, kitty != nil { return show("The cat is already here.") }
        keepOwnGame(); happen(x)
    }
    func breakNow(_ g: Gadget) { guard has(g) > 0, unlock() else { return show("Open the store first.") }; keepOwnGame(); goCrazy(g) }
    func choreNow(_ c: Chore) {
        guard unlock() else { return show("Open the store first.") }
        keepOwnGame()
        switch c {
        case .lying: leaveLying(openKinds.randomElement()!, near: world.scene.open(near: V2(.random(in: 90...210), .random(in: 60...200))))
        case .find: arrive(alone: true).lookFor = true
        case .back: begin(.back)
        }
    }
    func pageNow() { keepOwnGame(); dropPage() }
    /// Today becomes this theme day, or a normal one again.
    func dress(_ x: Style?) { keepOwnGame(); s.show = x == .home ? nil : x?.rawValue; furnish(); if x != nil, x != .home { confetti(V2(130, 120)); world.sound(.cheer) } }

    func nextLevel() { keepOwnGame(); gain(Plan.need(level) - s.xp) }
    /// Opens the store at once, so things can happen right away.
    @discardableResult private func unlock() -> Bool {
        if phase == .morning {
            keepOwnGame(); s.lesson = .done; world.pointer = nil
            if current == .door, !waking { john.script.clear(); john.set(.idle); current = nil }
            jobs.removeAll { $0 == .door }
            openUp()
        }
        return phase == .open
    }
    func rushNow() { if unlock() { keepOwnGame(); clock = max(clock, Plan.dayLength(s.day) * 0.52); startRush() } }
    func eveningNow() {
        guard phase == .morning || phase == .open || phase == .closing else { return }
        keepOwnGame(); sheet = nil
        clearPeople(); john.dropEverything(); john.set(.idle)
        phase = .closing
        evening()
    }
    enum Role: String, CaseIterable { case thief = "Thief", nervous = "Nervous", rude = "Rude", fan = "Figure fan", sorry = "Sorry" }
    func invite(_ r: Role) {
        guard unlock() else { return show("Open the store first.") }
        keepOwnGame()
        let c = arrive(sorry: r == .sorry, alone: true)
        c.thief = r == .thief; c.nervous = r == .nervous; c.wish = r == .rude ? .shout : r == .fan ? .figure : nil
    }
}
#endif
