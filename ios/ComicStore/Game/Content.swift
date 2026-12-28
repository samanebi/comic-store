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
    case shoes, strength, scanner, magnet, tie, arm, specs, robot, cap, tools, stacker, watch, drone, barista, suit
    struct Step { let name: String, text: String, level: Int, price: Int }
    var id: String { rawValue }
    /// Things with a will of their own. They work, they wear out and sometimes they go crazy.
    var isRobot: Bool { [.robot, .stacker, .drone, .barista].contains(self) }
    var steps: [Step] {
        switch self {
        case .shoes: [Step(name: "Runners", text: "John stops walking and starts running.", level: 2, price: 40),
                      Step(name: "Spring shoes", text: "Every step is a small jump. Faster again.", level: 3, price: 60),
                      Step(name: "Skates", text: "The shoes grow wheels. John glides through the store.", level: 5, price: 140),
                      Step(name: "Rocket skates", text: "Small jets on the heels. Twice as fast as on foot.", level: 9, price: 520),
                      Step(name: "Hover shoes", text: "No wheels, no floor, no squeaking. Just wooosh.", level: 70, price: 9000)]
        case .strength: [Step(name: "Lift gloves", text: "Bigger boxes, and the shelf fills quicker.", level: 3, price: 50),
                         Step(name: "Power belt", text: "Holds his back straight. Six comics at once.", level: 6, price: 220),
                         Step(name: "Mech arms", text: "Two steel arms on his back. They fill half a shelf in one go.", level: 8, price: 480),
                         Step(name: "Titan arms", text: "Gold joints, double speed. The box is empty before it lands.", level: 62, price: 7000)]
        case .scanner: [Step(name: "Scan gun", text: "One beep and the comics are paid. Twice as fast.", level: 2, price: 45),
                        Step(name: "Twin scanner", text: "Two beams. The line is gone before it is a line.", level: 13, price: 650),
                        Step(name: "Star scanner", text: "Everybody at both checkouts gets one. It scans the whole pile.", level: 55, price: 5200)]
        case .magnet: [Step(name: "Coin magnet", text: "Tips nearby fly into John's pocket.", level: 4, price: 70),
                       Step(name: "Big magnet", text: "Pulls every tip in the store, and people tip more.", level: 15, price: 700),
                       Step(name: "Gold magnet", text: "Every tip is worth half as much again.", level: 68, price: 8000)]
        case .tie: [Step(name: "Spin tie", text: "It turns and people smile. They wait much longer.", level: 4, price: 90),
                    Step(name: "Party tie", text: "It turns and it glows. Hardly anybody gets angry.", level: 17, price: 800),
                    Step(name: "Disco tie", text: "Lights for the whole line. Waiting is a party now.", level: 59, price: 6000)]
        case .arm: [Step(name: "Long arm", text: "Shoots out and gets the box from the back room. John stays where he is.", level: 6, price: 240),
                    Step(name: "Broom hand", text: "The long arm sweeps too. Tap the trash, the arm does the rest.", level: 33, price: 1700)]
        case .specs: [Step(name: "Spy specs", text: "See through a question. One wrong comic is crossed out.", level: 7, price: 160),
                      Step(name: "X-ray specs", text: "See into a bag before you say something you can't take back.", level: 29, price: 1500)]
        case .robot: [Step(name: "Robot broom", text: "Rolls around and sweeps by itself.", level: 7, price: 300),
                      Step(name: "Robot helper", text: "Quicker, brings tips to John and mends worn comics.", level: 11, price: 560),
                      Step(name: "Robot champion", text: "A golden broom. Nothing stays on the floor for long.", level: 88, price: 14000)]
        case .cap: [Step(name: "Copter cap", text: "John takes off and flies over long ways.", level: 10, price: 580),
                    Step(name: "Twin copter", text: "Two rotors. Takes off sooner and flies faster.", level: 27, price: 1400),
                    Step(name: "Jet pack", text: "Two bottles of comet fuel on his back. Hold on to your hat.", level: 75, price: 10000)]
        case .tools: [Step(name: "Tool belt", text: "Broken robots, shelves and pipes are fixed twice as fast.", level: 19, price: 650),
                      Step(name: "Auto wrench", text: "Fixes things in a blink, and robots break half as often.", level: 47, price: 3600)]
        case .stacker: [Step(name: "Stacker", text: "A small forklift with a big heart. It fills the shelves.", level: 25, price: 1300),
                        Step(name: "Super stacker", text: "Carries twice as much and never takes a wrong turn.", level: 57, price: 6000)]
        case .watch: [Step(name: "Slow watch", text: "Press the button and everybody slows down. Everybody but John.", level: 35, price: 1900),
                      Step(name: "Time watch", text: "Lasts longer and is ready again much sooner.", level: 78, price: 11000)]
        case .drone: [Step(name: "Watch drone", text: "Hums over the shelves and beeps when something goes into a bag.", level: 38, price: 2100),
                      Step(name: "Drone with a lamp", text: "The light finds them, and most of them give it back.", level: 66, price: 7500)]
        case .barista: [Step(name: "Tea robot", text: "Rolls along the line with something warm. Waiting starts again.", level: 45, price: 3200),
                        Step(name: "Tea robot deluxe", text: "Now with cake. People leave more tips.", level: 83, price: 13000)]
        case .suit: [Step(name: "Hero suit", text: "John looks like the cover of a comic. Everybody is a bit happier.", level: 85, price: 15000),
                     Step(name: "Cape", text: "Tips count double. Also, it is a cape.", level: 95, price: 22000)]
        }
    }
    /// What John gets when he already has `n` steps of it.
    func next(after n: Int) -> Step? { n < steps.count ? steps[n] : nil }
}

enum Feature: String, CaseIterable, Codable, Identifiable {
    case bin, ac, reading, shelf2, can, heater, music, figures, island, space, mirror, thermo, coffee, desk, till2, glass, stage, space2, arcade, print, parcels, island2, island3, figureRoom, hall, office
    var id: String { rawValue }
    struct Facts { let level: Int, price: Int, perMinute: Float, name: String, text: String }
    private static let facts: [Feature: Facts] = [
        .bin: Facts(level: 1, price: 100, perMinute: 0, name: "Bargain bin", text: "Sells worn comics cheaply"),
        .ac: Facts(level: 11, price: 600, perMinute: 12, name: "AC", text: "Cools the store. Only for hot days"),
        .reading: Facts(level: 11, price: 300, perMinute: 2, name: "Reading corner", text: "Two chairs. Happier readers, more worn comics"),
        .shelf2: Facts(level: 11, price: 500, perMinute: 2, name: "Second shelf", text: "Room for sci-fi and horror"),
        .can: Facts(level: 16, price: 220, perMinute: 0, name: "Hungry bin", text: "Children love to feed it. It also eats what lies around"),
        .heater: Facts(level: 21, price: 900, perMinute: 10, name: "Heater", text: "Warms the store. Only for cold days"),
        .music: Facts(level: 21, price: 350, perMinute: 1, name: "Jukebox", text: "People wait longer without complaining"),
        .figures: Facts(level: 31, price: 1500, perMinute: 3, name: "Action figure shelf", text: "Few people buy one, but each figure brings $\(Plan.figurePrice)"),
        .island: Facts(level: 31, price: 900, perMinute: 2, name: "Top 10 shelf", text: "In the middle of the store. Many people take one more comic on the way"),
        .space: Facts(level: 31, price: 3000, perMinute: 8, name: "More space", text: "The window wall moves out. Room for more people, and more rent"),
        .mirror: Facts(level: 34, price: 900, perMinute: 0, name: "Hero mirror", text: "Everybody looks like a hero in it. Smiles for free"),
        .thermo: Facts(level: 40, price: 1200, perMinute: 0, name: "Thermostat", text: "Switches AC and heater by itself, and never at the wrong time"),
        .coffee: Facts(level: 41, price: 2200, perMinute: 4, name: "Coffee bar", text: "People buy a cup and stay in a good mood. Some spill it"),
        .desk: Facts(level: 43, price: 1500, perMinute: 1, name: "Old comics desk", text: "People bring treasures from the attic. Or fakes"),
        .till2: Facts(level: 51, price: 4000, perMinute: 2, name: "Second checkout", text: "A second line. Somebody has to stand behind it"),
        .glass: Facts(level: 61, price: 5000, perMinute: 3, name: "Glass case", text: "First issues for serious collectors. Real old comics go in here"),
        .stage: Facts(level: 63, price: 6000, perMinute: 3, name: "Stage", text: "Signings, songs, drawing battles. Tap it to start a show"),
        .space2: Facts(level: 71, price: 9000, perMinute: 12, name: "The big wall", text: "The wall behind the comics moves out too"),
        .arcade: Facts(level: 73, price: 6500, perMinute: 6, name: "Arcade corner", text: "Old games, new coins. Sometimes one of them needs a kick"),
        .print: Facts(level: 81, price: 12000, perMinute: 5, name: "Print corner", text: "John prints his own comic. Somebody has to buy it first"),
        .parcels: Facts(level: 91, price: 16000, perMinute: 8, name: "Packing table", text: "Orders from the internet. Pack them before the courier is here"),
        .island2: Facts(level: 37, price: 1500, perMinute: 1, name: "New arrivals shelf", text: "A second shelf in the middle. It holds as much as the first one"),
        .island3: Facts(level: 54, price: 3200, perMinute: 1, name: "Classics shelf", text: "And a third one beside them"),
        .figureRoom: Facts(level: 46, price: 3000, perMinute: 4, name: "Figure room", text: "A room only for action figures, with a table for eight more"),
        .hall: Facts(level: 62, price: 5000, perMinute: 6, name: "Event hall", text: "The biggest room there is, for music and shows. Behind the wall with the comics"),
        .office: Facts(level: 78, price: 3500, perMinute: 2, name: "Staff office", text: "Very small, and only for the team. The printer and the packing table go in here")]
    private var facts: Facts { Self.facts[self]! }
    var level: Int { facts.level }
    var name: String { facts.name }
    var text: String { facts.text }
    var price: Int { facts.price }
    var perMinute: Float { facts.perMinute }
    /// How many stars it can get.
    var most: Int { [.shelf2, .thermo, .island2, .island3, .office].contains(self) ? 1 : self == .till2 ? 2 : 3 }
    var hasSwitch: Bool { self == .ac || self == .heater || self == .music }
    /// What has to be there first.
    var needs: Feature? { switch self { case .stage, .arcade: .hall; case .print, .parcels: .office; case .figureRoom: .figures; case .island2: .island; case .island3: .island2; default: nil } }
    var room: Room? { switch self { case .figureRoom: .figures; case .hall: .hall; case .office: .office; default: nil } }
    /// What stands on the floor for it.
    var piece: Layout.Piece? { self == .reading ? .chairs : self == .music ? .jukebox : Layout.Piece(rawValue: rawValue) }
    /// First star the full price, second half of it, third the full price again.
    func price(star: Int) -> Int { star == 2 ? price / 2 : price }
    func cost(stars: Int) -> Float { perMinute * (1 - 0.1 * Float(max(0, stars - 1))) }
}

/// People John can hire. Everybody is good at one thing and a little strange in another.
enum Staff: String, CaseIterable, Codable, Identifiable {
    case mia, bruno, ines, pip, theo, nora, gus, vera
    var id: String { rawValue }
    struct Facts { let name: String, job: String, level: Int, fee: Int, wage: Float, text: String, odd: String }
    private static let facts: [Staff: Facts] = [
        .mia: Facts(name: "Mia", job: "Cashier", level: 21, fee: 400, wage: 12, text: "Serves the checkout, so John is free.", odd: "Names every coin."),
        .gus: Facts(name: "Gus", job: "Cleaner", level: 26, fee: 500, wage: 7, text: "Sweeps, mops and empties the bin.", odd: "Whistles only sad songs."),
        .bruno: Facts(name: "Bruno", job: "Guard", level: 34, fee: 900, wage: 10, text: "Watches bags and calms rude people.", odd: "Cries at love stories."),
        .ines: Facts(name: "Ines", job: "Comic expert", level: 42, fee: 1400, wage: 13, text: "Answers questions, finds comics and knows every fake.", odd: "Reads the last page first."),
        .pip: Facts(name: "Pip", job: "Mechanic", level: 48, fee: 1800, wage: 10, text: "Fixes robots, pipes, shelves and fuses.", odd: "Says good night to every robot."),
        .theo: Facts(name: "Theo", job: "Second cashier", level: 52, fee: 2000, wage: 13, text: "Runs the second checkout.", odd: "Folds every receipt into a crane."),
        .nora: Facts(name: "Nora", job: "Stocker", level: 56, fee: 2400, wage: 12, text: "Keeps every shelf full and puts comics back.", odd: "Sorts by color of the hero's boots."),
        .vera: Facts(name: "Vera", job: "Manager", level: 82, fee: 8000, wage: 24, text: "Does whatever nobody else is doing.", odd: "Counts everything twice. Twice.")]
    private var facts: Facts { Self.facts[self]! }
    var name: String { facts.name }
    var job: String { facts.job }
    var level: Int { facts.level }
    var fee: Int { facts.fee }
    var wage: Float { facts.wage }
    var text: String { facts.text }
    var odd: String { facts.odd }
}

enum Season: Int, Codable, CaseIterable {
    case spring, summer, autumn, winter
    var name: String { ["Spring", "Summer", "Autumn", "Winter"][rawValue] }
    /// Outside, in the morning and at the hottest hour.
    var temp: (Float, Float) { [(14, 21), (24, 35), (10, 17), (-4, 3)][rawValue] }
}

enum Plan {
    static let chapters = ["Open for business", "Hot in here", "Help wanted", "Push the wall", "Ask the expert", "Across the street", "Behind glass", "The big store", "By John", "The last page"]
    /// XP to pass each level. The first ones go by quickly, so there is something new every minute. Later a level takes about two days.
    private static let xp: [Int] = [
        12, 24, 36, 50, 65, 80, 100, 120, 140, 160, 170, 185, 200, 210, 225, 235, 250, 265, 280, 290, 300, 310, 320, 330, 340, 350, 360, 370, 380, 390]
    static func need(_ level: Int) -> Int { level <= xp.count ? xp[max(level, 1) - 1] : 390 + (min(level, 100) - xp.count) * 6 }
    static func chapter(_ level: Int) -> Int { min(10, (level - 1) / 10 + 1) }
    static let builtChapters = 10
    static let rent: Float = 4
    static let figurePrice = 45, figureCost = 18
    /// Squares the wall may go out with one, two and three stars, and what each of them costs a minute.
    static let squares = [0, 3, 5, 7], spaceRent: [Float] = [0, 3, 6, 8, 9, 10, 11, 12], squaresBack = [0, 2, 4, 6]
    /// The first days are short.
    static func dayLength(_ day: Int) -> Float { day == 1 ? 150 : day == 2 ? 200 : day == 3 ? 250 : 300 }
    static let rushLength: Float = 24
    /// What a level is worth right away.
    static func bonus(_ level: Int) -> Int { level < 18 ? 10 + 5 * level : 100 + 10 * (level - 18) }
    /// More people know the store with every level.
    static func perMinute(_ level: Int) -> Float { 4.4 + 0.10 * Float(min(level, 45)) + 0.05 * Float(max(0, level - 45)) }
    static func guests(_ level: Int) -> Int { min(24, 11 + max(0, level - 30) / 7) }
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
