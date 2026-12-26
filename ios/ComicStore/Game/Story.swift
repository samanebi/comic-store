import Foundation
import simd

/// A card with a few words and one decision.
struct Letter: Equatable {
    var id: String, title: String, text: String, options: [String]
    var best = 0                                   // what test runs choose
    var who: Int?, comic: Comic?, style: Style?, clues: [String] = [], page: Int?
}

extension Game {
    func letter(_ l: Letter) { sheet = .card(l); world.sound(.page) }

    // ------------------------------------------------------------------ decisions
    func choose(_ i: Int) {
        guard case .card(let l)? = sheet else { return }
        sheet = nil; haptic(true)
        switch l.id {
        case "show": if i == 0, let x = l.style { book(x) } else { world.sound(.tap) }
        case "cat":
            if i == 0 { s.cat = true; world.sound(.meow); john.say(.love, 2); show("The cat lives here now. It sleeps where people walk.") }
            else if let k = kitty {
                world.things.removeAll { $0 === k.body }; kitty = nil
                let n = 40 + level * 2; s.cash += n; report.tips += n; world.sound(.good); show("A girl from next door takes the cat home. Her mother gives John $\(n).")
            }
            s.told.insert("cat")
        case "seller": deal(l, buy: i == 0)
        case "rival":
            if i == 0 { s.buzz += 0.15; tomorrow = "Planet Comics sends people who look for something special."; show("They ate the whole cake. Now they are friends.") }
            else { s.buzz += 0.3; show("Tomorrow the whole street will watch who is better.") }
        case "school": if i == 0 { s.cash = max(0, s.cash - 400); s.buzz += 0.3; tomorrow = "The school library says thank you. Every child knows John now." } else { world.sound(.tap) }
        case "noise": if i == 0 { s.cash = max(0, s.cash - 600); s.buzz += 0.3; tomorrow = "The neighbors liked the party. They want to know what happens in issue two." } else { s.buzz -= 0.08; tomorrow = "It was a quiet night. A bit too quiet." }
        case "offer":
            if i == 0 { letter(Letter(id: "dream", title: "John wakes up", text: "The store was a parking lot. The cat wore a tie. What a terrible dream! John tears the letter into very small pieces.", options: ["Never"])) }
            else { s.cash += 5000; s.buzz += 0.35; world.sound(.cheer); confetti(john.pos); tomorrow = "\"John doesn't sell.\" It is on the first page of the newspaper."; show("The street heard about it. Fans collected $5000 for the store.") }
        case "dream": s.cash += 5000; s.buzz += 0.35; tomorrow = "\"John doesn't sell.\" It is on the first page of the newspaper."
        default: world.sound(.tap)
        }
        if phase == .evening { save() }
    }
    func catCard() { letter(Letter(id: "cat", title: "Somebody new", text: "An orange cat walks in as if it always lived here. It looks at John. It looks at the reading corner. It has decided.", options: ["It can stay", "Find its home"])) }

    /// In the evening there is time for one letter, not more.
    func eveningCard() {
        guard phase == .evening, sheet == nil, s.lesson == .done else { return }
        func first(_ k: String, _ at: Int) -> Bool { level >= at && s.told.insert("card-\(k)").inserted }
        if first("rival", 51) { return letter(Letter(id: "rival", title: "Across the street", text: "A new sign, a lot of light: Planet Comics opens tomorrow, right across the street. They have three floors and no cat.", options: ["Bring them a cake", "Show them who is best"])) }
        if first("school", 61) { return letter(Letter(id: "school", title: "A letter from school", text: "The school library has forty chairs and nine books. One of the books is a phone book. Would John help?", options: s.cash >= 400 ? ["Give $400", "Not this time"] : ["Not this time"], best: s.cash > 3000 ? 0 : 1)) }
        if first("noise", 74) { return letter(Letter(id: "noise", title: "The neighbors", text: "Dear John, we can hear every song from your stage. We know all of them now. Even the baby does.", options: s.cash >= 600 ? ["Invite them all, $600", "Play more quietly"] : ["Play more quietly"], best: s.cash > 4000 ? 0 : 1)) }
        if first("offer", 95) { return letter(Letter(id: "offer", title: "A very big letter", text: "Dear Mr. John, we would like to buy your store for one million dollars. We need the space for parking. Yours, Mega Mall.", options: ["Sell the store", "Never"], best: 1)) }
        // a theme day nobody has seen yet
        if s.show == nil, let x = Style.allCases.first(where: { x in !s.told.contains("show-\(x.rawValue)") && x != .home && state(of: x) == .ready }), let o = x.offer, s.cash - orderCost >= o.fee {
            s.told.insert("show-\(x.rawValue)")
            letter(Letter(id: "show", title: x.name, text: "\(o.text) More people will come tomorrow, and you keep the decoration. You can also do it later, under Events.", options: ["Yes! For $\(o.fee)", "Not now"], best: s.cash - orderCost > o.fee * 2 ? 0 : 1, style: x))
        }
    }

    // ------------------------------------------------------------------ treasures from the attic
    private static let real = ["The paper smells like an attic.", "The price on the cover is ten cents.", "The staples have a little rust.", "The colors are made of tiny dots."]
    private static let fake = ["The paper is very, very white.", "The ink comes off on John's thumb.", "There is a website on the last page.", "The staples shine like new."]
    private static let plain = ["One corner is bent.", "Somebody wrote a name inside.", "There is a coffee stain on page three.", "It was in a box with old socks."]
    func offer(_ c: Customer) {
        guard c.offers else { return }
        let x = Comic.all.randomElement()!, price = 40 + level / 2
        c.asks = price
        var clues = c.fake ? [Self.fake.randomElement()!, Self.plain.randomElement()!] + (Bool.random() ? [Self.real.randomElement()!] : [Self.fake.randomElement()!]) : Self.real.shuffled().prefix(2) + [Self.plain.randomElement()!]
        clues = Array(Set(clues)).shuffled()
        if here(.ines) { clues.append(c.fake ? "Ines shakes her head. Slowly." : "Ines whispers: \"Buy it. Now.\"") }
        letter(Letter(id: "seller", title: "From the attic", text: "\u{201C}My uncle had this. It is the first issue! Only $\(price).\u{201D}", options: s.cash >= price ? ["Buy it", "No, thank you"] : ["No, thank you"], best: c.fake ? 1 : 0, who: c.id, comic: x, clues: clues))
    }
    private func deal(_ l: Letter, buy: Bool) {
        guard let c = l.who.flatMap(customer) else { return }
        c.offers = false
        let bought = buy && l.options.count > 1
        john.play(.talk)
        if bought {
            s.cash -= c.asks; report.spent += Float(c.asks)
            if c.fake {
                world.sound(.bad); s.worn = min(40, s.worn + 1); c.score = 5
                show("It is a fake. A good one, but a fake."); capture("fake", 3.2, c.pos, "First issue, printed last Tuesday.", "HMPF.")
            } else {
                world.sound(.gift); c.score = 9; reward(john, xp: 10, at: john.pos)
                if owns(.glass), s.rare < rareRoom { s.rare += 1; show("A real first issue! It goes into the glass case.") }
                else { let n = c.asks * 3; s.cash += n; report.sales += n; show("A real first issue! A collector on the phone pays $\(n).") }
                capture("treasure", 4, c.pos, "Sixty years in a box with old socks.", "REAL!")
            }
        } else if c.fake { world.sound(.good); reward(john, xp: 10, at: john.pos); c.score = 5; show("Good eye. That was a fake.") }
        else { world.sound(.tap); c.score = 4; show("They pack it up again. It was a real one.") }
        c.script.clear(); c.set(.idle); c.fig.held = bought ? .none : .comic; c.stand = bought ? .idle : .comicIdle; c.script.wait(0.8); c.leave()
    }
    var rareCost: Int { 60 + level / 2 }
    /// First issues from an auction, in the evening.
    func buyRare() {
        guard owns(.glass), s.rare < rareRoom, s.cash - orderCost >= rareCost else { return haptic(false) }
        s.cash -= rareCost; s.rare += 1; world.sound(.coin); haptic(true); save()
    }

    // ------------------------------------------------------------------ the torn comic
    static let story = [
        "A boy stands in front of an empty store. Two letters are missing on the sign.",
        "Under the flowerpot is a key. It should not fit. It fits.",
        "Inside there is dust, a broken lamp and one comic without an ending.",
        "\"Who drew this?\" asks the boy. The dust does not answer.",
        "He sweeps the floor. He sells the lamp. He keeps the comic.",
        "The first customer wants something sad with robots. The boy knows just the one.",
        "It gets hot. It gets cold. The boy buys a fan, then a blanket, then a fan.",
        "Somebody asks: \"Do you need help?\" He thinks about it for a whole page.",
        "A man in a long coat looks at the shelves for too long. He leaves without a word, and without a comic.",
        "The next day he brings it back. \"I only wanted to know how it ends,\" he says.",
        "\"Me too,\" says the boy.",
        "A machine learns to sweep. It also learns to dance. Nobody taught it that.",
        "One night all the heroes on the shelves turn around and look at the door.",
        "Outside stands an old woman with ink on her fingers.",
        "\"This was my store,\" she says. \"I never finished the last page.\"",
        "\"Why not?\" \"Because I did not know who would come in next.\"",
        "She puts a pen on the counter. Then she goes, and the bell rings twice.",
        "The boy is not a boy any more. The store has grown, and so has the line.",
        "He turns the page. It is empty.",
        "In the corner, very small, it says: your turn, John."]
    var pagesOpen: Int { min(Self.story.count, Plan.chapter(level) * 2) }
    /// Now and then one of the pages lies on the floor in the morning.
    func layPage() {
        guard s.lesson == .done, level >= 5, s.pages < pagesOpen, Float.random(in: 0..<1) < 0.4 else { return }
        dropPage()
    }
    func dropPage() {
        guard s.pages < Self.story.count, !world.things.contains(where: { if case .page = $0.kind { return true }; return false }) else { return }
        let e = world.scene.layout.edge
        var q = V2(150, 120)
        for _ in 0..<30 { let a = V2(.random(in: 66...e - 16), .random(in: 44...200)); if world.scene.isFree(at: a), world.scene.isFree(at: a + V2(0, 12)) { q = a; break } }
        let t = Thing(.page, q, yaw: 45); t.tag = 1000 + s.pages; world.things.append(t)
    }
    func pickPage(_ tag: Int) {
        guard let x = world.things.first(where: { $0.tag == tag }) else { return finish() }
        let q = world.scene.open(near: x.p + V2(12, 0))
        john.go(q.x, q.y); john.face(at: x.p)
        john.play(.stockLow, on: [(0.5, { [unowned self] in
            world.things.removeAll { $0 === x }; john.fig.held = .page
            world.spark(V3(x.p.x, x.p.y, 12), 16, [0xffffff, 0xffe07a, 0x7ff0e4], up: 60, out: 24)
        })], rate: 1.5)
        john.script.call { [unowned self] in
            john.fig.held = .none
            guard s.pages < Self.story.count, tag == 1000 + s.pages else { return }
            s.pages += 1; gain(6)
            letter(Letter(id: "page", title: "Page \(s.pages) of \(Self.story.count)", text: Self.story[s.pages - 1], options: [s.pages == Self.story.count ? "The end?" : "Keep it"], page: s.pages))
        }
        finish()
    }
    /// Level 100.
    func lastPage() {
        guard s.told.insert("end").inserted else { return }
        s.pages = Self.story.count; s.cash += 10000
        confetti(john.pos); confetti(V2(200, 240)); world.sound(.cheer)
        capture("end", 9, john.pos, "John drew the last page himself.", "THE END?")
        letter(Letter(id: "end", title: "The last page", text: "John puts all twenty pages next to each other. He takes the pen and draws a store. A line at the checkout, a robot that dances, everybody who works here, and somebody new in the door. Under it he writes: to be continued.", options: ["Back to work"], page: 20))
    }
}
