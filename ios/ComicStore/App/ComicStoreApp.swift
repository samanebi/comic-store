import SwiftUI

@main
struct ComicStoreApp: App {
    @State private var game = Game(file: URL.applicationSupportDirectory.appending(path: "store.json"))
    @Environment(\.scenePhase) private var scene

    var body: some Scene {
        WindowGroup {
            RootView(game: game)
                .onAppear(perform: start)
                .onChange(of: scene) { _, now in
                    if now != .active, game.phase != .title { game.save(); if game.phase == .open || game.phase == .closing { game.paused = true } }
                }
        }
    }

    private func start() {
        guard game.phase == .title, !game.autopilot else { return }
        let box = SoundBox()
        game.world.sound = { [unowned game] s in if game.phase != .title, game.s.sound { box.play(s) } }
        let soft = UIImpactFeedbackGenerator(style: .light), firm = UIImpactFeedbackGenerator(style: .medium)
        game.haptic = { light in (light ? soft : firm).impactOccurred() }
        game.demo()
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-play") { game.begin() }
        if args.contains("-auto") { game.begin(); game.autopilot = true }
        if let i = args.firstIndex(of: "-skip"), i + 1 < args.count, let n = Int(args[i + 1]) { for _ in 0..<n * 60 { game.update(1 / 60); game.autoCards(1 / 60) } }     // seconds
        if let i = args.firstIndex(of: "-until"), i + 1 < args.count { for _ in 0..<60 * 900 where "\(game.phase)" != args[i + 1] && !(args[i + 1] == "card" && game.sheet != nil) { game.update(1 / 60); game.autoCards(1 / 60) } }     // a phase, or the next card
        if args.contains("-stop") { game.autopilot = false }
        #endif
    }
}
