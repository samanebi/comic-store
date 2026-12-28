import Foundation

/// The descriptions the directors choose from.
///
/// Google's small model does not follow orders like "make it fun". It reads a text and finds the description that means the same.
/// So the goal is inside the descriptions: each one tells for which moment an answer is the right one.
/// Tried out in December 2026: an order in front of the question made the answers much worse, so there is none.
///
/// The six questions of the day (how many come, who comes, does something happen, the rush hour, which small job there is, what a customer does)
/// have to be right every five seconds, and descriptions were not good enough for that. They are taught with example moments:
/// the rules and the examples are in ios/director/teach.py.
enum Prompts {
    // ------------------------------------------------------------------ during the day
    /// Which surprise fits, once it is clear that there should be one.
    static func surprise(_ x: Special) -> String {
        switch x {
        case .rich: "Money comes in slowly but the shelves are full. A rich collector could buy a lot."
        case .cat: "The store is quiet and calm. A stray cat walks in."
        case .film: "The floor is clean and customers are happy. Somebody could film the beautiful store."
        case .star: "The store is empty and boring. A famous artist brings a crowd."
        case .alien: "Everything is normal and nothing special happened. Somebody very strange walks in."
        case .seller: "John has time at the desk. Somebody brings an old treasure."
        case .critic: "Customers are happy and John works well. A critic comes to judge the store."
        case .school: "The store is empty and clean. A loud school class fills it and leaves a mess."
        case .lost: "The store is calm and John has nothing to do. A lost child needs his help."
        case .shelf: "The shelves are full and nobody stands there. A part of the shelf falls down."
        case .leak: "John waits and the floor is clean. Water drips from the ceiling."
        case .fuse: "Everything runs by itself and robots do the work. Suddenly the lights go out."
        }
    }

    // ------------------------------------------------------------------ at the end of the day
    /// For which problem something helps. The first step of a gadget, or a better one, solves the same problem.
    static func need(_ g: Gadget) -> String {
        switch g {
        case .shoes: "John walks long ways and is too slow for all his jobs. Faster shoes let him run through the store."
        case .strength: "Customers find empty shelves and John carries many boxes. Stronger arms fill the shelves quicker."
        case .scanner: "The line at the checkout is long and slow. A scanner lets customers pay faster."
        case .magnet: "Many tips lie on the floor and John picks up every coin. A magnet pulls the tips into his pocket."
        case .tie: "Customers lose patience, give up in the line and leave angry. A funny tie makes them wait longer."
        case .arm: "John runs to the back room for every box. A long arm gets it for him."
        case .specs: "Customers ask questions and John gives wrong answers, or he does not see damage on a returned comic. Special glasses help his eyes."
        case .robot: "The floor gets dirty and John sweeps all the time. A robot sweeps for him."
        case .cap: "The store is big and the ways are long. John could fly over everybody."
        case .tools: "Robots, pipes and shelves break and repairs take too long. Good tools fix them faster."
        case .stacker: "John fills the shelves again and again. A small robot could fill them."
        case .watch: "Too many things happen at the same time. A watch slows everybody down but John."
        case .drone: "Thieves put comics into their bags and leave. A drone sees them."
        case .barista: "People wait in a long line and get angry. A robot brings them tea."
        case .suit: "The days are easy and John has everything. He wants to look like a hero."
        }
    }
    static func need(_ f: Feature) -> String {
        switch f {
        case .bin: "Old worn comics lie around and nobody buys them. A bargain bin sells them."
        case .ac: "It is too hot in the store. An air conditioner cools it."
        case .heater: "It is too cold in the store. A heater warms it."
        case .thermo: "It is too hot or too cold and John forgets the switch. A thermostat does it."
        case .reading: "Customers want to sit and read. Chairs make them happier."
        case .shelf2: "Customers want new kinds of comics. A second shelf has science fiction and horror."
        case .can: "Children drop trash on the floor. A hungry bin eats it."
        case .music: "Customers are bored while they wait. Music keeps them patient."
        case .figures: "The days are easy and John wants to earn more. Action figures bring a lot of money."
        case .island, .island2, .island3: "The shelves run empty and customers would buy more. A shelf in the middle of the store sells more comics."
        case .space, .space2: "People get stuck and the store is too small. More space gives them room."
        case .mirror: "Customers are not very happy. A funny mirror makes them smile."
        case .coffee: "Customers lose their good mood. A coffee bar cheers them up and earns money."
        case .desk: "John knows comics well and wants something new. People bring old treasures to his desk."
        case .till2: "One checkout is not enough and the line is too long. A second checkout helps."
        case .glass: "Collectors want rare and expensive comics. A glass case shows them."
        case .stage: "The days need more fun. A stage brings music and shows."
        case .arcade: "Young customers are bored. Old arcade games entertain them and earn coins."
        case .print: "John wants something of his own. He can print his own comic."
        case .parcels: "John has time and wants more income. He can send orders from the internet."
        case .figureRoom: "Action figures sell well and need more room."
        case .hall: "The store is successful and wants big events. A hall has room for them."
        case .office: "The team and the machines need their own small room."
        }
    }
    static func need(_ w: Staff) -> String {
        switch w {
        case .mia: "John stands at the checkout all day and has no time for anything else. A cashier takes over."
        case .gus: "The floor is dirty every day and John sweeps too much. A cleaner takes over."
        case .bruno: "Thieves steal comics and rude people shout. A guard watches them."
        case .ines: "Customers ask many questions, look for comics and nobody helps them. An expert helps them."
        case .pip: "Robots, pipes and shelves break all the time. A mechanic repairs them."
        case .theo: "The second checkout is empty and people wait in line. A second cashier helps."
        case .nora: "The shelves are empty too often and comics lie on the floor. A stocker keeps them full and puts comics back."
        case .vera: "John has too many jobs everywhere at once. A manager does whatever is left."
        }
    }
}
