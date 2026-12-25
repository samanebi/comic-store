import Foundation

enum Kind: Int, CaseIterable, Codable, Identifiable {
    case hero, manga, scifi, horror
    var id: Int { rawValue }
    var name: String { ["Superhero", "Manga", "Sci-fi", "Horror"][rawValue] }
    var price: Int { [9, 9, 10, 10][rawValue] }
    var cost: Int { 3 }
    var color: UInt32 { [0xcf3f33, 0x2468b4, 0x1f9c93, 0x754f91][rawValue] }
    /// Shelf 3 and 4 (next to the counter) are there from day one. The two at the back come with the second shelf.
    var bay: Int { [2, 3, 1, 0][rawValue] }
    static func at(bay b: Int) -> Kind { allCases.first { $0.bay == b }! }
    var hypeNews: String { ["A new superhero movie is out", "Everyone watches the same anime", "There was a rocket launch on TV", "A scary series is on every night"][rawValue] }
}

/// Things John buys for himself. Every step is better than the one before.
enum Gadget: String, CaseIterable, Codable, Identifiable {
    case shoes, strength, scanner, magnet, tie, arm, specs, robot, cap
    struct Step { let name: String, text: String, level: Int, price: Int }
    var id: String { rawValue }
    var steps: [Step] {
        switch self {
        case .shoes: [Step(name: "Runners", text: "John stops walking and starts running.", level: 2, price: 40),
                      Step(name: "Spring shoes", text: "Every step is a small jump. Faster again.", level: 3, price: 60),
                      Step(name: "Skates", text: "The shoes grow wheels. John glides through the store.", level: 5, price: 140),
                      Step(name: "Rocket skates", text: "Small jets on the heels. Twice as fast as on foot.", level: 9, price: 520)]
        case .strength: [Step(name: "Lift gloves", text: "Bigger boxes, and the shelf fills quicker.", level: 3, price: 50),
                         Step(name: "Power belt", text: "Holds his back straight. Six comics at once.", level: 6, price: 220),
                         Step(name: "Mech arms", text: "Two steel arms on his back. They fill half a shelf in one go.", level: 8, price: 480)]
        case .scanner: [Step(name: "Scan gun", text: "One beep and the comics are paid. Twice as fast.", level: 2, price: 45),
                        Step(name: "Twin scanner", text: "Two beams. The line is gone before it is a line.", level: 13, price: 650)]
        case .magnet: [Step(name: "Coin magnet", text: "Tips nearby fly into John's pocket.", level: 4, price: 70),
                       Step(name: "Big magnet", text: "Pulls every tip in the store, and people tip more.", level: 15, price: 700)]
        case .tie: [Step(name: "Spin tie", text: "It turns and people smile. They wait much longer.", level: 4, price: 90),
                    Step(name: "Party tie", text: "It turns and it glows. Hardly anybody gets angry.", level: 17, price: 800)]
        case .arm: [Step(name: "Long arm", text: "Shoots out and gets the box from the back room. John stays where he is.", level: 6, price: 240)]
        case .specs: [Step(name: "Spy specs", text: "See through a question. One wrong comic is crossed out.", level: 7, price: 160)]
        case .robot: [Step(name: "Robot broom", text: "Rolls around and sweeps by itself.", level: 7, price: 300),
                      Step(name: "Robot helper", text: "Quicker, brings tips to John and mends worn comics.", level: 11, price: 560)]
        case .cap: [Step(name: "Copter cap", text: "John takes off and flies over long ways.", level: 10, price: 580)]
        }
    }
    /// What John gets when he already has `n` steps of it.
    func next(after n: Int) -> Step? { n < steps.count ? steps[n] : nil }
}

enum Feature: String, CaseIterable, Codable, Identifiable {
    case bin, ac, reading, shelf2, heater, music, cashier
    var id: String { rawValue }
    var level: Int { switch self { case .bin: 1; case .ac, .reading, .shelf2: 11; default: 21 } }
    var name: String { switch self { case .bin: "Bargain bin"; case .ac: "AC"; case .reading: "Reading corner"; case .shelf2: "Second shelf"; case .heater: "Heater"; case .music: "Jukebox"; case .cashier: "Cashier" } }
    var text: String {
        switch self {
        case .bin: "Sells worn comics cheaply"
        case .ac: "Keeps the store cool in summer"
        case .reading: "Two chairs. Happier readers, more worn comics"
        case .shelf2: "Room for sci-fi and horror"
        case .heater: "Keeps the store warm in winter"
        case .music: "People wait longer without complaining"
        case .cashier: "Mia serves the checkout, so John is free"
        }
    }
    var price: Int { switch self { case .bin: 100; case .ac: 600; case .reading: 300; case .shelf2: 500; case .heater: 900; case .music: 350; case .cashier: 400 } }
    var perMinute: Float { switch self { case .bin: 0; case .ac: 12; case .reading: 2; case .shelf2: 2; case .heater: 10; case .music: 1; case .cashier: 15 } }
    var hasSwitch: Bool { self == .ac || self == .heater || self == .music }
    /// First star the full price, second half of it, third the full price again.
    func price(star: Int) -> Int { star == 2 ? price / 2 : price }
    func cost(stars: Int) -> Float { perMinute * (1 - 0.1 * Float(max(0, stars - 1))) }
}

enum Season: Int, Codable, CaseIterable {
    case spring, summer, autumn, winter
    var name: String { ["Spring", "Summer", "Autumn", "Winter"][rawValue] }
    /// Outside, in the morning and at the hottest hour.
    var temp: (Float, Float) { [(14, 21), (24, 35), (10, 17), (-4, 3)][rawValue] }
}

enum Plan {
    static let chapters = ["Open for business", "Hot in here", "Help wanted", "Push the wall", "Ask the expert", "Across the street", "Behind glass", "The big store", "By John", "The last page"]
    /// XP to pass each level. The first ones go by quickly, so there is something new every minute.
    static let xp: [Int] = [
        12, 24, 36, 50, 65, 80, 100, 120, 140, 160, 170, 185, 200, 210, 225, 235, 250, 265, 280, 290, 310, 320, 340, 350, 370, 380, 400, 410, 430, 440,
        460, 470, 490, 510, 520, 540, 560, 570, 590, 610, 620, 640, 660, 680, 700, 710, 730, 750, 770, 790, 810, 820, 840, 860, 880, 900, 920, 940, 960, 980,
        1000, 1020, 1040, 1060, 1080, 1100, 1120, 1140, 1170, 1190, 1210, 1230, 1250, 1270, 1290, 1320, 1340, 1360, 1380, 1410, 1430, 1450, 1470, 1500, 1520, 1540, 1570, 1590, 1610, 1640,
        1660, 1680, 1710, 1730, 1750, 1780, 1800, 1830, 1850, 1880]
    static func need(_ level: Int) -> Int { xp[min(max(level, 1), 100) - 1] }
    static func chapter(_ level: Int) -> Int { min(10, (level - 1) / 10 + 1) }
    static let builtChapters = 3
    static let rent: Float = 4
    /// The first days are short.
    static func dayLength(_ day: Int) -> Float { day == 1 ? 150 : day == 2 ? 200 : day == 3 ? 250 : 300 }
    static let rushLength: Float = 24
    /// What a level is worth right away.
    static func bonus(_ level: Int) -> Int { min(100, 10 + 5 * level) }
}

enum Mood: String, CaseIterable { case sad, funny, scary, exciting, cozy, strange }
enum Theme: String, CaseIterable {
    case robots, ghosts, cats, space, pirates, detectives, dragons, love, monsters, sports
    var art: [String] {
        switch self {
        case .robots: ["....a.......", "....b.......", "..bbbbbbbb..", "..bwwbbwwb..", "..bwabbwab..", "..bbbbbbbb..", "..b.b.b.bb..", "..bbbbbbbb..", ".....bb.....", ".bbbbbbbbbb.", ".b.bbaabb.b.", ".b.bbbbbb.b."]
        case .ghosts: ["....wwww....", "..wwwwwwww..", ".wwwwwwwwww.", ".wwdwwwwdww.", ".wwdwwwwdww.", ".wwwwwwwwww.", ".wwwwddwwww.", ".wwwwddwwww.", ".wwwwwwwwww.", ".wwwwwwwwww.", ".ww.wwww.ww.", ".w...ww...w."]
        case .cats: ["............", ".b........b.", ".bb......bb.", ".bbbbbbbbbb.", ".bwabbbbwab.", ".bwabbbbwab.", ".bbbbaabbbb.", "wbbwbbbbwbbw", ".bbbwwwwbbb.", "wbbbbbbbbbbw", "..bbbbbbbb..", "............"]
        case .space: ["......w.....", ".....www....", "....wwwww...", "....wbbbw...", "....wbbbw...", "....wwwww...", "...awwwwwa..", "..aawwwwwaa.", "..aa.www.aa.", ".....aaa....", "......y.....", ".....y.y...."]
        case .pirates: ["...wwwwww...", "..wwwwwwww..", "..wddwwddw..", "..wddwwddw..", "..wwwddwww..", "...wwwwww...", "...w.ww.w...", "w..........w", ".ww......ww.", "...ww..ww...", ".....ww.....", "wwww....wwww"]
        case .detectives: ["...bbbb.....", "..bwwwwb....", ".bwwwwwwb...", ".bwaawwwb...", ".bwawwwwb...", ".bwwwwwwb...", "..bwwwwb....", "...bbbbbb...", ".......bbb..", "........bbb.", ".........bb.", "............"]
        case .dragons: ["..b.....b...", "..bb...bb...", "..bbbbbbb...", ".bbwabbwab..", ".bbbbbbbbb..", "bbbbbbbbbbb.", "b.b.bbb.b.b.", "...aaaaa....", "..yyayyay...", "...yyyyy....", ".....yy.....", "............"]
        case .love: ["............", "..aaa..aaa..", ".aawaaaaaaa.", ".awwaaaaaaa.", ".aaaaaaaaaa.", ".aaaaaaaaaa.", "..aaaaaaaa..", "...aaaaaa...", "....aaaa....", ".....aa.....", "............", "............"]
        case .monsters: [".b..bbbb..b.", ".bbbbbbbbbb.", ".bbbwwwwbbb.", ".bbwwddwwbb.", ".bbwwddwwbb.", ".bbbwwwwbbb.", ".bbbbbbbbbb.", ".bwbwbwbwbb.", ".bddddddddb.", ".bbwbwbwbwb.", ".bbbbbbbbbb.", ".bb.bb.bb.b."]
        case .sports: ["....aaaa....", "..aawwwwaa..", ".aawaaaawaa.", ".awaaaaaawa.", "awaaaaaaaawa", "awaaaaaaaawa", "awaaaaaaaawa", "awaaaaaaaawa", ".awaaaaaawa.", ".aawaaaawaa.", "..aawwwwaa..", "....aaaa...."]
        }
    }
}

struct Comic: Identifiable, Equatable {
    let title: String, kind: Kind, mood: Mood, theme: Theme, blurb: String
    var id: String { title }
    static let all: [Comic] = [
        Comic(title: "Rust and Rain", kind: .scifi, mood: .sad, theme: .robots, blurb: "The last machine waters a garden nobody visits."),
        Comic(title: "Toaster Squad", kind: .scifi, mood: .funny, theme: .robots, blurb: "Five kitchen helpers try to rob a bakery. Badly."),
        Comic(title: "Unit Nine Awake", kind: .horror, mood: .scary, theme: .robots, blurb: "It was switched off. So why is the door open?"),
        Comic(title: "Boo, Sorry", kind: .manga, mood: .funny, theme: .ghosts, blurb: "A very polite spirit haunts the wrong flat."),
        Comic(title: "The House Hums", kind: .horror, mood: .scary, theme: .ghosts, blurb: "Every night the wall sings one note lower."),
        Comic(title: "Grandma Stays", kind: .manga, mood: .sad, theme: .ghosts, blurb: "She still sets the table. Nobody can see her."),
        Comic(title: "Soup for Mochi", kind: .manga, mood: .cozy, theme: .cats, blurb: "A stray, a rainy window and a warm bowl."),
        Comic(title: "Captain Whisker", kind: .hero, mood: .exciting, theme: .cats, blurb: "Nine lives, one city, no time for a nap."),
        Comic(title: "The Tenth Life", kind: .horror, mood: .strange, theme: .cats, blurb: "It came back again. It speaks Latin now."),
        Comic(title: "Orbit Zero", kind: .scifi, mood: .exciting, theme: .space, blurb: "Twelve minutes of air. One rocket. Go."),
        Comic(title: "Moon Laundry", kind: .scifi, mood: .cozy, theme: .space, blurb: "Quiet days washing suits on the far side."),
        Comic(title: "The Sky Upside Down", kind: .scifi, mood: .strange, theme: .space, blurb: "They land on a planet that is also a dream."),
        Comic(title: "Black Tide Betty", kind: .hero, mood: .exciting, theme: .pirates, blurb: "She stole the sea. The navy wants it back."),
        Comic(title: "Parrot in Charge", kind: .manga, mood: .funny, theme: .pirates, blurb: "The captain is asleep. The bird has ideas."),
        Comic(title: "Letters to a Lighthouse", kind: .manga, mood: .sad, theme: .pirates, blurb: "The crew came home. He did not."),
        Comic(title: "Trench and Coat", kind: .hero, mood: .funny, theme: .detectives, blurb: "Two kids, one long coat, forty clues."),
        Comic(title: "Nobody on Line Two", kind: .horror, mood: .scary, theme: .detectives, blurb: "The caller knows what is in the inspector's drawer."),
        Comic(title: "Tea at the Crime Scene", kind: .hero, mood: .cozy, theme: .detectives, blurb: "Miss Plum solves small mysteries before lunch."),
        Comic(title: "Ember Rider", kind: .manga, mood: .exciting, theme: .dragons, blurb: "A girl, a wild beast and a burning race."),
        Comic(title: "The Smallest Dragon", kind: .manga, mood: .cozy, theme: .dragons, blurb: "It only wants to keep the kettle hot."),
        Comic(title: "Seat 14B", kind: .manga, mood: .sad, theme: .love, blurb: "They met on one train and never again."),
        Comic(title: "Kiss the Villain", kind: .hero, mood: .funny, theme: .love, blurb: "He wants the world. She wants a second date."),
        Comic(title: "It Lives in the Lift", kind: .horror, mood: .scary, theme: .monsters, blurb: "Always press the button for floor four."),
        Comic(title: "Gary, Eater of Suns", kind: .hero, mood: .funny, theme: .monsters, blurb: "Huge, terrible and on a diet."),
        Comic(title: "Under the Bed Club", kind: .hero, mood: .cozy, theme: .monsters, blurb: "They come out at eight for hot chocolate."),
        Comic(title: "Last Lap Lena", kind: .hero, mood: .exciting, theme: .sports, blurb: "Broken bike. Final hill. No brakes."),
        Comic(title: "The Goalkeeper's Winter", kind: .manga, mood: .sad, theme: .sports, blurb: "One missed ball, and a whole town went quiet."),
    ]
}

struct Question: Equatable {
    let who: Int, answer: Comic, options: [Comic], text: String
    var hidden: Set<String> = []          // wrong ones the Spy specs crossed out
    static func make(for id: Int, kinds: [Kind], specs: Bool) -> Question {
        let pool = Comic.all.filter { kinds.contains($0.kind) }, a = pool.randomElement()!
        let same = pool.filter { $0 != a && ($0.theme == a.theme) != ($0.mood == a.mood) }.shuffled()
        var opts = [a] + same.prefix(2)
        for c in pool.shuffled() where opts.count < 3 && !opts.contains(c) { opts.append(c) }
        let m = a.mood.rawValue, t = a.theme.rawValue
        let text = ["Something \(m), with \(t).", "I want \(t). But \(m), please.", "Do you have \(t), only \(m)?", "My friend likes \(t). It should be \(m)."].randomElement()!
        var q = Question(who: id, answer: a, options: opts.shuffled(), text: text)
        if specs, let w = opts.filter({ $0 != a }).randomElement() { q.hidden = [w.id] }
        return q
    }
    /// The very first question is an easy one.
    static func first(for id: Int) -> Question {
        func c(_ t: String) -> Comic { Comic.all.first { $0.title == t }! }
        return Question(who: id, answer: c("Captain Whisker"), options: [c("Seat 14B"), c("Captain Whisker"), c("Kiss the Villain")], text: "Something exciting, with cats.")
    }
    /// 2 perfect, 1 half right, 0 wrong
    func grade(_ c: Comic) -> Int { c == answer || (c.mood == answer.mood && c.theme == answer.theme) ? 2 : c.mood == answer.mood || c.theme == answer.theme ? 1 : 0 }
}
