import QuartzCore
import SwiftUI
import simd

/// Follows John softly. Fingers can take over at any time.
final class Camera {
    var center = V2(352 + Float(StoreScene.pad), 300 + Float(StoreScene.above)), scale: Float = 4
    private var goalScale: Float = 4, v = V2.zero, free: Float = 0, glide = V2.zero
    private(set) var view = V2(1, 1)
    private var userZoom: Float = 1
    var held = false
    var covered: Float = 0                      // how much of the picture a card hides
    private var lift: Float = 0, aside: Float = 0
    /// The part of the screen that is left for the whole store (x, y, width, height from 0 to 1), while the floor plan is open.
    var window: SIMD4<Float>? { didSet { if window == nil { goalScale = base * userZoom; free = 0 } } }
    /// How far the shelf wall went out: the picture gets wider on the left.
    var pull: Float = 0
    /// How far the street moved away in front: the picture gets longer.
    var deep: Float = 0 { didSet { wide = max(deep, hall ? 64 : 0) } }
    /// The event hall reaches out to the left and up.
    var hall = false { didSet { wide = max(deep, hall ? 64 : 0) } }
    private var wide: Float = 0
    private var high: Float { hall ? 69 + pull / 4 : 0 }
    private var base: Float { view.y > view.x ? view.x / 268 : min(view.x / 520, view.y / 250) }
    private var least: Float { min(view.x / (616 + pull + wide), view.y / (434 + pull / 4 + deep / 2 + high)) / max(base, 0.01) }

    func resize(_ s: V2) { guard s != view else { return }; let first = view.x <= 1; view = s; if first { scale = base }; goalScale = base * userZoom }
    func zoom(by k: Float, at p: V2) {
        userZoom = clamp(userZoom * k, least, 2.6)
        let before = scale
        scale = base * userZoom; goalScale = scale
        let q = (p - view / 2)
        center += q / before - q / scale
        free = 4; glide = .zero
    }
    func toggleZoom() -> Bool { let wide = userZoom > 0.85; userZoom = wide ? least : 1; goalScale = base * userZoom; free = 0; return wide }
    func pan(_ d: V2) { center -= d / scale; free = 4; glide = .zero; v = .zero }
    func fling(_ d: V2) { glide = -d / scale; free = 4 }
    func update(_ dt: Float, follow p: V2, scene: V2, calm: Bool) {
        scale += (goalScale - scale) * (1 - exp(-dt * 7))
        if let r = window {
            let ease = 1 - exp(-dt * 7)
            goalScale = min(view.x * r.z / (606 + pull + wide), view.y * r.w / (425 + pull / 4 + deep / 2 + high))
            center += (V2(350 + Float(StoreScene.pad) - (pull + wide) / 2, 280 + Float(StoreScene.above) - pull / 8 + deep / 4 - high / 2) - center) * ease; v = .zero; glide = .zero
            lift += (1 - (r.y + r.w / 2) * 2 - lift) * ease; aside += (1 - (r.x + r.z / 2) * 2 - aside) * ease
            return
        }
        aside += -aside * (1 - exp(-dt * 6))
        lift += (max(0, covered - 0.14) - lift) * (1 - exp(-dt * 6))
        let half = view / scale / 2
        if !held { free -= dt; center += glide * dt; glide *= exp(-dt * 4.5) }
        if free <= 0 {
            // small steps do not move the picture, longer walks pull it along
            let slack = V2(min(26, half.x * 0.2), min(20, half.y * 0.12)), d = p - center
            let want = center + simd_sign(d) * simd_max(simd_abs(d) - slack, .zero), goal = limit(want, half, scene), k: Float = 3.4
            v += ((goal - center) * k * k - v * 2 * k) * dt
            center += v * dt
        }
        center = limit(center, half, scene)
    }
    private func limit(_ c: V2, _ half: V2, _ scene: V2) -> V2 {
        func one(_ v: Float, _ h: Float, _ a: Float, _ b: Float) -> Float { b - a <= 2 * h ? (a + b) / 2 : clamp(v, a + h, b - h) }
        let o = Float(StoreScene.pad), up = Float(StoreScene.above)
        return V2(one(c.x, half.x, 42 + o - pull - wide, 658 + o), one(c.y, half.y, 66 + up - pull / 4 - high, 500 + up + deep / 2))
    }
    var corner: V2 { center + V2(aside * view.x, lift * view.y) / scale / 2 - view / scale / 2 }
    func store(_ p: V2) -> V2 { p / scale + corner }
}

final class StageView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer { layer as! CAMetalLayer }
    private let game: Game, renderer: Renderer?, camera: Camera
    private var link: CADisplayLink?, last: CFTimeInterval = 0
    #if DEBUG
    private var frames = 0, slow = 0, since: CFTimeInterval = 0, busy: CFTimeInterval = 0, worst: CFTimeInterval = 0
    #endif

    init(game: Game, camera: Camera) {
        self.game = game; self.camera = camera
        renderer = Renderer(scene: game.world.scene)
        super.init(frame: .zero)
        metal.device = renderer?.device
        metal.pixelFormat = .bgra8Unorm
        metal.framebufferOnly = true
        metal.maximumDrawableCount = 3
        isOpaque = true
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(pan)), pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinch))
        addGestureRecognizer(pan); addGestureRecognizer(pinch)
        isAccessibilityElement = true
        accessibilityLabel = "The comic store"
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate(); link = nil
        guard window != nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(beat))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        let k = window?.screen.scale ?? 3
        metal.contentsScale = k
        metal.drawableSize = CGSize(width: bounds.width * k, height: bounds.height * k)
        camera.resize(V2(Float(metal.drawableSize.width), Float(metal.drawableSize.height)))
    }

    /// Every step is as long as the picture stays on the screen, so movement is even.
    @objc private func beat(_ l: CADisplayLink) {
        #if DEBUG
        game.timeFrame(at: l.timestamp)
        #endif
        #if DEBUG
        let began = CACurrentMediaTime()
        #endif
        let dt = Float(min(0.1, last == 0 ? l.duration : l.targetTimestamp - last))
        last = l.targetTimestamp
        guard dt > 0, let renderer else { return }
        game.demoBeat(dt)
        game.update(dt)
        #if DEBUG
        game.autoCards(dt)
        #endif
        let w = game.world, sc = w.scene, j = game.john!
        var look = game.phase == .title ? V2(330 + Float(StoreScene.pad), 292 + Float(StoreScene.above)) : V2(sc.col(j.pos.x, j.pos.y), sc.row(j.pos.x, j.pos.y, 26))
        if game.phase != .title, let p = w.pointer { let q = V2(sc.col(p.x, p.y), sc.row(p.x, p.y, p.z)); look = q + simd_clamp((look - q) * 0.4, V2(-30, -60), V2(30, 60)) }      // a beginner sees the hand, wherever John is
        switch game.sheet { case .question?: camera.covered = view(tall: 0.5); case .rude?, .watch?: camera.covered = view(tall: 0.3); default: camera.covered = 0 }
        camera.pull = sc.layout.pull; camera.deep = sc.layout.deep; camera.hall = sc.layout.has(.hall)
        camera.update(dt, follow: look, scene: V2(Float(sc.W), Float(sc.H)), calm: false)
        var u = Uniforms()
        u.view = camera.view; u.scale = camera.scale; u.time = w.time
        u.cam = camera.corner + (w.shake > 0 ? V2(0, sin(w.time * 85) * w.shake * 9) : .zero)
        let d = Daylight.at(game.dayPart, game.phase, game.season)
        u.sky = SIMD4(d.sky, 1); u.outside = SIMD4(d.outside, 1); u.inside = SIMD4(d.inside * mood, 1)
        glow(&u)
        let dark = game.dark ? V3(0.34, 0.38, 0.62) : V3(1, 1, 1)          // a blown fuse
        mood += (sc.style.colors.light * dark - mood) * min(1, dt * 7)
        w.sunny = game.season != .winter && game.dayPart < 0.7
        renderer.draw(w, uniforms: u, to: metal, at: l.targetTimestamp)
        #if DEBUG
        let took = CACurrentMediaTime() - began
        frames += 1; busy += took; worst = max(worst, took)
        if dt > 0.026 { slow += 1 }
        if l.targetTimestamp - since > 5 {
            if since > 0 { print(String(format: "FPS %.1f  late frames %d  work %.2f ms, worst %.2f  people %d", Double(frames) / (l.targetTimestamp - since), slow, busy / Double(frames) * 1000, worst * 1000, w.people.count)) }
            frames = 0; slow = 0; busy = 0; worst = 0; since = l.targetTimestamp
        }
        #endif
    }
    private func view(tall k: Float) -> Float { bounds.height > bounds.width ? k : k * 0.5 + 0.35 }
    private var mood = V3(1, 1, 1)
    /// Places that need John shine a little.
    private var shine = [Float](repeating: 0, count: Spot.allCases.count)
    private func glow(_ u: inout Uniforms) {
        let sc = game.world.scene, beat = 0.09 + 0.05 * sin(game.world.time * 4.2)
        for s in Spot.allCases {
            let want: Float = game.phase == .title ? 0 : game.world.tips.contains { $0.p.x == sc.tip(s).x && $0.p.y == sc.tip(s).y } || (s == .door && game.phase == .morning && game.hint == "Everything is ready.") ? beat : 0
            shine[s.rawValue] += (want - shine[s.rawValue]) * 0.12
        }
        u.light(shine)
    }

    private func point(_ g: UIGestureRecognizer) -> V2 { let p = g.location(in: self), k = metal.contentsScale; return V2(Float(p.x * k), Float(p.y * k)) }
    @objc private func tap(_ g: UITapGestureRecognizer) { let p = camera.store(point(g)); game.tap(col: p.x, row: p.y, reach: max(17, 24 * Float(metal.contentsScale) / camera.scale)) }
    @objc private func pan(_ g: UIPanGestureRecognizer) {
        let k = metal.contentsScale, t = g.translation(in: self)
        camera.held = g.state == .began || g.state == .changed
        if g.state == .changed { camera.pan(V2(Float(t.x * k), Float(t.y * k))); g.setTranslation(.zero, in: self) }
        if g.state == .ended { let v = g.velocity(in: self); camera.fling(V2(Float(v.x * k), Float(v.y * k))) }
    }
    @objc private func pinch(_ g: UIPinchGestureRecognizer) {
        camera.held = g.state == .began || g.state == .changed
        if g.state == .changed { camera.zoom(by: Float(g.scale), at: point(g)); g.scale = 1 }
    }
}

struct Daylight {
    var sky: V3, outside: V3, inside: V3
    static func at(_ t: Float, _ phase: Game.Phase, _ s: Season) -> Daylight {
        let day = V3(0.718, 0.788, 0.827), keys: [(Float, V3, V3, V3)] = [
            (0.00, V3(0.80, 0.80, 0.80), V3(1.00, 0.97, 0.92), V3(1.00, 0.98, 0.95)),
            (0.18, day, V3(1, 1, 1), V3(1, 1, 1)),
            (0.66, day, V3(1, 0.99, 0.96), V3(1, 1, 0.98)),
            (0.88, V3(0.86, 0.66, 0.58), V3(0.96, 0.82, 0.74), V3(1.02, 0.97, 0.89)),
            (1.00, V3(0.36, 0.38, 0.55), V3(0.62, 0.60, 0.76), V3(1.02, 0.95, 0.84))]
        let v = phase == .title ? 0.4 : phase == .evening || phase == .night ? 1 : t
        let i = min(keys.count - 2, keys.lastIndex { $0.0 <= v } ?? 0), a = keys[i], b = keys[i + 1], k = smooth(0, 1, (v - a.0) / (b.0 - a.0))
        var d = Daylight(sky: a.1 + (b.1 - a.1) * k, outside: a.2 + (b.2 - a.2) * k, inside: a.3 + (b.3 - a.3) * k)
        switch s {
        case .spring: break
        case .summer: d.outside *= V3(1.03, 1.0, 0.93); d.sky *= V3(1.02, 1.03, 1.02)
        case .autumn: d.outside *= V3(1.0, 0.93, 0.84); d.sky *= V3(1.0, 0.95, 0.90)
        case .winter: d.outside *= V3(0.92, 0.98, 1.06); d.sky *= V3(0.97, 1.0, 1.04)
        }
        return d
    }
}

struct Stage: UIViewRepresentable {
    let game: Game, camera: Camera
    func makeUIView(context: Context) -> StageView { StageView(game: game, camera: camera) }
    func updateUIView(_ v: StageView, context: Context) {}
}
