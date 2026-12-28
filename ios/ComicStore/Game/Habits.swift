import Foundation
import simd

/// Parts of the store where John could be needed.
enum Place: String, CaseIterable {
    case hero, manga, scifi, horror, chairs, figures, middle, door
    var name: String { switch self { case .hero, .manga, .scifi, .horror: "the \(kind!.name.lowercased()) shelf"; case .chairs: "the reading corner"; case .figures: "the figure shelf"; case .middle: "the middle of the store"; case .door: "the entrance" } }
    var kind: Kind? { switch self { case .hero: .hero; case .manga: .manga; case .scifi: .scifi; case .horror: .horror; default: nil } }
    var near: Float { kind == nil ? 44 : 27 }
}

/// Things customers do besides buying. `usual`: how many of them do it on a normal day.
enum Doing: String, CaseIterable {
    case ask, sit, figures, glass, coffee, mirror, arcade
    var usual: Float { switch self { case .ask: 0.35; case .sit: 0.3; case .figures: 0.12; default: 0.1 } }
    var words: String { switch self { case .ask: "ask for advice"; case .sit: "sit down to read"; case .figures: "look at the figures"; case .glass: "look at the rare comics"; case .coffee: "drink coffee"; case .mirror: "look into the mirror"; case .arcade: "play the games" } }
    var piece: Layout.Piece? { switch self { case .glass: .glass; case .coffee: .coffee; case .mirror: .mirror; case .arcade: .arcade; default: nil } }
}

/// What gets too little attention today.
struct Habits {
    var seen: [Place: Float] = [:]                 // when John was there the last time
    var called: [Place: Float] = [:]               // when something happened there, to get him to come
    var longest: [Place: Float] = [:]              // the longest time without him
}

/// The game counts, because that is exact. The director reads the result in words (see Diary.swift) and decides whether something happens.
/// If something does, it happens where John has not been, and it is what there was least of.
extension Game {
    static let forgotten: Float = 45               // seconds

    // ------------------------------------------------------------------ places
    /// Nil when it is not there yet.
    func middle(of p: Place) -> V2? {
        switch p {
        case .hero, .manga, .scifi, .horror: return openBays.contains(p.kind!.bay) ? bayFront(p.kind!.bay) : nil
        case .chairs: return owns(.reading) ? chairAt(1) + V2(0, 24) : nil
        case .figures: return owns(.figures) ? V2(figureFront.x, figureFront.y) : nil
        case .middle: return V2(146, 134)
        case .door: return V2(212, 238)
        }
    }
    func lookAround() {
        for p in Place.allCases {
            guard let m = middle(of: p) else { continue }
            if simd_distance(m, john.pos) < p.near { habits.seen[p] = clock } else { habits.longest[p] = max(habits.longest[p] ?? 0, clock - (habits.seen[p] ?? 0)) }
        }
    }
    /// Where John has not been for the longest time.
    func neglected(_ fits: (Place) -> Bool = { _ in true }) -> Place? {
        Place.allCases.filter { middle(of: $0) != nil && fits($0) && clock - (habits.seen[$0] ?? 0) > Self.forgotten }.min { (habits.seen[$0] ?? 0) < (habits.seen[$1] ?? 0) }
    }
    /// The same place, once: the next thing happens somewhere else.
    func call(_ fits: (Place) -> Bool = { _ in true }) -> Place? {
        guard directed, let p = neglected({ fits($0) && clock - (habits.called[$0] ?? -99) > 30 }) else { return nil }
        habits.called[p] = clock
        return p
    }
    /// A free spot there where somebody can stand, or something can lie, out of everybody's way.
    func room(at p: Place) -> V2? {
        guard let m = middle(of: p) else { return nil }
        let busy = queueSpots + queueSpots2, from = m + (p.kind == nil ? .zero : V2(30, 0))
        let q = world.scene.open(near: from) { a in !busy.contains { simd_distance($0, a) < 22 } }
        return simd_distance(q, from) < 40 ? q : nil
    }

    // ------------------------------------------------------------------ what John does least
    /// Today and yesterday. A return takes longer than a comic on the floor, so there are fewer of them on a normal day.
    func share(_ c: Chore) -> Float {
        let n = today.times(c.done) + (s.diary.last?.times(c.done) ?? 0)
        return Float(n) / [Chore.lying: 2, .find: 1.5, .back: 1][c]!
    }
    var leastJob: Chore? {
        let all = Chore.allCases.filter { level >= $0.level }.map { ($0, share($0)) }
        guard let low = all.min(by: { $0.1 < $1.1 }), let high = all.map(\.1).max(), low.1 < high * 0.7 else { return nil }
        return low.0
    }

    // ------------------------------------------------------------------ what customers do least
    func does(_ d: Doing) { today.count("did-\(d.rawValue)") }
    private func possible(_ d: Doing) -> Bool {
        switch d {
        case .ask: true
        case .sit: owns(.reading)
        case .figures: owns(.figures) && s.shown > 0
        case .glass: fronts[.glass] != nil && s.rare > 0
        case .arcade: fronts[.arcade] != nil && !stuckGame && !dark
        case .coffee, .mirror: fronts[d.piece!] != nil
        }
    }
    /// Getting angry or leaving is rare too, but nobody should do that only because it is rare.
    var leastDoing: Doing? {
        guard directed, today.visits.count > 4 else { return nil }
        let all = Doing.allCases.filter(possible).map { ($0, Float(today.counted("did-\($0.rawValue)")) / Float(today.visits.count) / $0.usual) }
        guard let low = all.min(by: { $0.1 < $1.1 }), low.1 < 0.5 else { return nil }
        return low.0
    }

    // ------------------------------------------------------------------ in words
    // Every question gets only what it needs. In all of them, these sentences made the other answers worse: fewer people bought something.
    /// For the small jobs.
    var johnHardly: [String] {
        guard directed else { return [] }
        var t: [String] = []
        if let p = neglected() { t.append("John has not been at \(p.name) for a long time.") }
        if let c = leastJob { t.append(c.hardly) }
        return t
    }
    /// For the question who comes in, because every kind of person likes something else.
    var customersHardly: String { leastDoing.map { " Customers hardly \($0.words)." } ?? "" }
}

extension Chore {
    /// In the diary.
    var done: String { switch self { case .lying: "put a comic back"; case .find: "found a comic for a customer"; case .back: "checked a returned comic" } }
    var hardly: String { switch self { case .lying: "John hardly puts comics back."; case .find: "John hardly looks for comics for customers."; case .back: "John hardly checks returned comics." } }
}
