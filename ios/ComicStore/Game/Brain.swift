import Foundation
import MediaPipeTasksDecision

/// Google's Decision Maker with the small EmbeddingGemma model. It runs on the phone, without internet, and never on the main thread.
/// If the model file is missing or something breaks, `ready` stays false and the game goes on with its old rules.
final class Brain {
    struct Answer {
        let best: String, odds: [String: Float]
        init(_ o: [String: Float]) { odds = o; best = o.max { $0.value < $1.value }?.key ?? "" }
    }
    /// Either a lesson, which it learned from example moments (ios/director/teach.py), or a description for every answer.
    struct Ask {
        let texts: [String]
        /// The longer version of every text, with John's timeline. It counts as much as the short one, which is only about right now.
        var log: [String] = []
        var lesson: Lesson?, options: [String: String] = [:]
    }
    enum Lesson: String, CaseIterable { case pace, guest, event, rush, chore, fate }
    static let shared = Brain()

    private(set) var ready = false                 // only read and changed on the main thread
    /// Test runs that are faster than time wait for every answer.
    var waits = false
    private let queue = DispatchQueue(label: "director", qos: .utility)
    private var maker: DecisionMaker?
    private var learned: [String: ChoiceQuestion] = [:]
    private var broken = 0
    private(set) var took = 0                      // milliseconds for the last decision
    private var asleep = true

    func wake() {
        guard asleep, let path = Bundle.main.path(forResource: "embeddinggemma-2-text-270m", ofType: "litertlm") else { return }
        asleep = false
        run { [self] in
            do {
                let m = try DecisionMaker(options: DecisionMakerOptions(modelPath: path, maxNumTokens: 2048, delegate: .cpu))
                for l in Lesson.allCases {
                    for name in l == .fate || l == .chore ? [l.rawValue] : [l.rawValue, "\(l.rawValue)-now"] { learned[name] = ChoiceQuestion(fittedHead: try Data(contentsOf: Bundle.main.url(forResource: "director-\(name)", withExtension: "head") ?? URL(filePath: "/missing"))) }
                }
                _ = try m.evaluate(text: "The store is empty.", question: learned["pace"]!)          // the first answer takes longer, so nobody waits for it
                maker = m
                return true
            } catch { print("No director today: \(error)"); return false }
        } then: { [self] in ready = $0 }
    }
    /// One list of answers for every question, one answer for every text. Nil when something went wrong.
    func ask(_ asks: [Ask], then: @escaping ([[Answer]]?) -> Void) {
        run { [self] () -> [[Answer]]? in
            guard let maker else { return nil }
            let began = Date(); defer { let ms = Int(Date().timeIntervalSince(began) * 1000); if waits { took = ms } else { DispatchQueue.main.async { self.took = ms } } }
            return try? asks.map { a in
                guard !a.texts.isEmpty, a.lesson != nil || a.options.count > 1 else { return [] }
                func odds(_ t: [String], _ q: ChoiceQuestion) throws -> [[String: Float]] { try maker.evaluateBatch(texts: t, question: q).map(\.probabilities) }
                guard let l = a.lesson else {                          // balanced, otherwise one broad description would win most of the time
                    let k = a.options.keys.sorted()
                    return try odds(a.texts, ChoiceQuestion(choices: k, descriptions: k.map { a.options[$0]! }, normalizePrior: true)).map(Answer.init)
                }
                if a.log.isEmpty { return try odds(a.texts, learned[l.rawValue]!).map(Answer.init) }
                return try zip(odds(a.texts, learned["\(l.rawValue)-now"]!), odds(a.log, learned[l.rawValue]!)).map { now, all in
                    let both = now.mapValues { $0 + 1e-6 }.merging(all.mapValues { $0 + 1e-6 }) { ($0 * $1).squareRoot() }, sum = both.values.reduce(0, +)
                    return Answer(both.mapValues { $0 / sum })
                }
            }
        } then: { [self] r in
            broken = r == nil ? broken + 1 : 0
            if broken > 2 { ready = false }
            then(r)
        }
    }
    private func run<T>(_ work: @escaping () -> T, then: @escaping (T) -> Void) {
        if waits { return then(queue.sync(execute: work)) }
        queue.async { let r = work(); DispatchQueue.main.async { then(r) } }
    }
}
