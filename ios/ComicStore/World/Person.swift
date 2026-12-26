import Foundation
import simd

/// Steps that run one after another. A step returns true when it is finished. While a step runs it can add more steps, they come next.
final class Script {
    private var steps: [(Float) -> Bool] = []
    private var at = 0, running = false, epoch = 0
    var isEmpty: Bool { steps.isEmpty }

    func add(_ s: @escaping (Float) -> Bool) { if running { steps.insert(s, at: at); at += 1 } else { steps.append(s) } }
    func call(_ f: @escaping () -> Void) { add { _ in f(); return true } }
    func wait(_ sec: Float) { var t = sec; add { dt in t -= dt; return t <= 0 } }
    func until(_ c: @escaping () -> Bool) { add { _ in c() } }
    func clear() { steps.removeAll(); at = 0; epoch += 1 }
    func tick(_ dt: Float) {
        var left = 40, d = dt
        while left > 0, let s = steps.first {
            left -= 1
            at = 1; running = true
            let e = epoch, finished = s(d)
            running = false
            if e != epoch { d = 0; continue }                 // the step threw everything away and wrote a new plan
            guard finished else { return }
            steps.removeFirst()
            d = 0
        }
    }
}

/// Somebody in the store: where they are, where they walk, what they do.
class Person {
    let id: Int
    unowned let world: World
    let fig: Figure
    let script = Script()
    var pos: V2
    var yaw: Float { fig.yaw }
    var topSpeed: Float
    // walking
    private(set) var track: Track?
    private(set) var s: Float = 0, v: Float = 0
    private(set) var goal: (p: V2, end: Float?)?
    private var wantYaw: Float, turnV: Float = 0, phase: Float = Float.random(in: 0..<1), walkAmount: Float = 0
    private var side: Float = 0, sideV: Float = 0, sideGoal: Float = 0, accel: Float = 0, blocked: Float = 0, retry: Float = 0, ghost: Float = 0
    fileprivate(set) var pace: Float = 1
    private var velocity = V2.zero
    // acting
    private(set) var act = Act.idle
    private(set) var actT: Float = 0
    var stand = Act.idle
    private var events: [(Float, () -> Void)] = []
    private var backwards = false, actDone = true
    // looks
    var lift: Float = 0, tint: Float = 1, fade: Float = 1, bar: Float = -1
    var bubble: Bubble?
    var gone = false
    var fixedWalk = false                      // ignores the floor plan (doors, stairs)
    var seated = false
    var halted = false                         // somebody talks to them: they stop where they are and go on later
    // what shoes and hats do to the way somebody moves
    var grip: Float = 1, hurry: Float = 1                  // how quickly he gets going, how quickly his hands work
    var canFly = false
    var rate: Float = 1                                    // the slow watch: how quickly time passes for them
    private(set) var air: Float = 0, airT: Float = 0
    private var jet: Float = 0
    var moving: Bool { track != nil }
    var speedNow: Float { v }

    init(_ w: World, look: Look, at p: V2, yaw: Float, speed: Float) {
        world = w; id = w.nextID(); pos = p; topSpeed = speed * look.speed
        fig = Figure(look: look, yaw: rad(yaw)); wantYaw = rad(yaw)
    }

    // ------------------------------------------------------------------ orders, all of them wait their turn in the script
    func go(_ x: Float, _ y: Float, _ end: Float? = nil, drop: (() -> Bool)? = nil) {
        script.call { [unowned self] in goal = (V2(x, y), end.map(rad)); plan() }
        script.until { [unowned self] in
            if track == nil { goal = nil; return true }
            if drop?() == true { brake(); return true }
            return false
        }
        script.until { [unowned self] in track == nil }
    }
    /// A short fixed walk that ignores the floor plan.
    func steps(_ way: V2...) {
        script.call { [unowned self] in fixedWalk = true; setTrack([pos] + way) }
        script.until { [unowned self] in track == nil }
        script.call { [unowned self] in fixedWalk = false }
    }
    func face(_ yaw: Float) {
        script.call { [unowned self] in wantYaw = rad(yaw) }
        script.until { [unowned self] in abs(Self.diff(wantYaw, fig.yaw)) < 0.12 }
    }
    func face(at p: V2) {
        script.call { [unowned self] in look(at: p) }
        script.until { [unowned self] in abs(Self.diff(wantYaw, fig.yaw)) < 0.15 }
    }
    func look(at p: V2) { let d = p - pos; if simd_length(d) > 1 { wantYaw = atan2(d.y, d.x) } }
    func turn(_ yaw: Float) { wantYaw = rad(yaw) }
    /// One pass of an action. on: things that happen on the way, in seconds from the start.
    func play(_ a: Act, on: [(Float, () -> Void)] = [], backwards: Bool = false, rate: Float = 1) {
        script.call { [unowned self] in
            set(a); hurry = rate; self.backwards = backwards; events = on.sorted { $0.0 < $1.0 }; actDone = a.length == nil      // an endless pose never finishes, so nobody waits for it
        }
        script.until { [unowned self] in actDone }
    }
    func hold(_ a: Act, _ sec: Float) { script.call { [unowned self] in set(a) }; script.wait(sec); script.call { [unowned self] in set(stand) } }
    func set(_ a: Act) {
        if a != act || a.length != nil { fig.blend(a == .levelUp ? 0.12 : 0.24); act = a; actT = 0 }
        backwards = false; actDone = true; events = []; hurry = 1
    }
    func say(_ i: Icon, _ sec: Float = 1.8, alert: Bool = false) { bubble = Bubble(icon: i, until: world.time + sec, born: world.time, alert: alert) }

    // ------------------------------------------------------------------ walking
    private func setTrack(_ way: [V2]) {
        let t = Track(way, free: { [unowned self] p in fixedWalk || world.scene.isFree(at: p) })
        if t.length < 0.5 { arrive(); return }
        if track == nil, act != stand { set(stand) }
        track = t; s = 0
        sideGoal = 0; side = 0; sideV = 0
    }
    func plan(avoid more: [(V2, Float)] = []) {
        guard var goal else { return }
        if !world.scene.isFree(at: goal.p) { goal.p = world.scene.open(near: goal.p); self.goal = goal }          // something stands there now
        var avoid = more
        for q in world.people where q !== self && !q.moving && !q.seated { avoid.append((q.pos, 7)) }
        let h = v > 6 ? Router.heading(atan2(velocity.y, velocity.x)) : Router.heading(fig.yaw)
        guard let way = world.router.route(from: pos, to: goal.p, heading: h, end: goal.end.map(Router.heading), avoid: avoid) else { track = nil; return arrive() }
        var line = [pos]
        if v > 14 {                                            // already on the way: leave the old line softly
            let d = simd_normalize(velocity), ahead = pos + d * min(14, v * 0.2)
            if world.scene.isFree(at: ahead), let n = way.dropFirst().first, simd_dot(n - ahead, d) > -8 { line.append(ahead) }
        }
        let keepV = v
        setTrack(line + way.dropFirst())
        v = keepV
    }
    private func arrive() {
        track = nil; v = 0
        if let e = goal?.end { wantYaw = e }
        goal = nil
    }
    /// Stops soon, without a jolt.
    func brake() {
        goal = nil
        guard let t = track else { return }
        let need = min(t.length - s, v * v / 300 + 2), n = max(2, Int(need / 2))
        let line = (0...n).map { t.point(s + need * Float($0) / Float(n)) }
        fixedWalk = true
        let keepV = v
        track = Track(line, radius: 0.1, free: { _ in true }); s = 0; v = keepV
        fixedWalk = false
    }
    func dropEverything() { script.clear(); events = []; actDone = true; brake(); if act != stand { set(stand) } }

    static func diff(_ a: Float, _ b: Float) -> Float { var d = (a - b).truncatingRemainder(dividingBy: 2 * .pi); if d > .pi { d -= 2 * .pi }; if d < -.pi { d += 2 * .pi }; return d }

    /// Looks a little ahead: follow, step aside, wait, or take another way round.
    func watchOut(_ dt: Float) {
        pace = 1; sideGoal = 0
        retry -= dt; ghost -= dt
        guard let t = track, !fixedWalk, ghost <= 0, air < 0.5 else { blocked = 0; return }
        let dir = t.direction(s + 4), right = V2(-dir.y, dir.x), left = t.length - s
        if halted { pace = 0; blocked = 0; return }
        let mine = world.lane(pos)
        if mine == nil, priority == 0, waited < 4.5, let next = t.lane(from: s, to: min(s + 24, t.length), world), world.people.contains(where: { q in q !== self && !q.seated && world.lane(q.pos) == next && (q.track == nil || simd_dot(q.velocity, dir) < 4) }) {
            // somebody comes through the narrow aisle: wait at this end of it
            pace = 0; blocked = 0; waited += dt
            if waited > 1.3, waited - dt <= 1.3 { stuck() }
            return
        }
        waited = max(0, waited - dt * 0.7)
        if mine != nil, priority == 0 { pace = 0.55; if !squeezing { squeezing = true; squeeze() } } else { squeezing = false }          // sideways between the furniture
        for q in world.people where q !== self && !q.seated {
            let d = q.pos - pos, ahead = simd_dot(d, dir), off = simd_dot(d, right)
            guard ahead > 0, ahead < 34, abs(off) < 11, ahead - 11 < left || q.moving else { continue }
            let qv = q.track == nil ? V2.zero : q.velocity, along = simd_dot(qv, dir)
            if q.moving && along > 8 {                                  // same way: keep a distance
                if abs(off) < 8 { pace = min(pace, clamp((ahead - 12) / 10) * max(0.35, min(1, along / max(1, topSpeed) + 0.15))) }
            } else if q.moving && along < -8 {                          // towards me: both step to their right
                sideGoal = max(sideGoal, 6.5 * smooth(34, 20, ahead))
                if mine != nil || world.lane(q.pos) != nil, abs(off) < 9, ahead < 24, q.id < id || q.priority > priority { pace = 0; squeezed = true }          // no room for two
            } else if q.moving {                                        // crossing: whoever came later slows down
                if q.id < id || q.priority > priority, ahead < 22 { pace = min(pace, clamp((ahead - 11) / 11)) }
            } else {                                                    // standing in the way
                if retry <= 0, goal != nil { retry = 0.7; plan(avoid: [(q.pos, 26)]); return }
                if ahead < 15 { pace = min(pace, clamp((ahead - 10) / 6)) }
            }
        }
        blocked = pace < 0.12 ? blocked + dt : 0
        if blocked > 1.1 {                                               // never stay stuck
            if squeezed || mine != nil { stuck() }
            blocked = 0; ghost = 1.0; pace = 1; squeezed = false
        }
    }
    private var squeezed = false, waited: Float = 0
    /// Waited for somebody in an aisle that is too narrow.
    func stuck() {}
    /// Goes into an aisle that is too narrow.
    func squeeze() {}
    private var squeezing = false
    var priority: Int { 0 }
    var patience: Float? { nil }

    /// Moves gently to a nearby point without walking (sitting down, getting up).
    func slide(to p: V2, _ sec: Float) {
        var from: V2?, t: Float = 0
        script.add { [unowned self] dt in
            if from == nil { from = pos }
            t = min(1, t + dt / sec)
            pos = from! + (p - from!) * (t * t * (3 - 2 * t))
            return t >= 1
        }
    }

    // a child walks in the footsteps of the parent
    weak var leader: Person?
    private var trail: [V2] = []
    private func leaveTrail() { if trail.last.map({ simd_distance($0, pos) > 1.2 }) ?? true { trail.append(pos); if trail.count > 240 { trail.removeFirst(40) } } }
    private func follow(_ l: Person, _ dt: Float) {
        var left: Float = 17, p = l.pos
        for q in l.trail.reversed() { let d = simd_distance(p, q); if d >= left { p += (q - p) * (left / max(d, 0.001)); left = 0; break }; left -= d; p = q }
        let gap = simd_distance(p, pos)
        // far behind: run after them on the same way, not through the furniture
        if gap > 26, let k = l.trail.indices.min(by: { simd_distance_squared(l.trail[$0], pos) < simd_distance_squared(l.trail[$1], pos) }) { let q = l.trail[min(l.trail.count - 1, k + 9)]; if simd_distance(q, l.pos) > 17 { p = q } }
        let d = p - pos, far = simd_length(d)
        v += clamp(min(topSpeed * (gap > 60 ? 2.1 : gap > 26 ? 1.6 : 1.25), max(gap, far) * 5) - v, -300 * dt, 220 * dt)
        if far > 0.05 { pos += d / far * min(far, v * dt) }
        if v > 7, far > 0.4 { wantYaw = atan2(d.y, d.x) } else if far < 0.6 { v = min(v, 4) }
    }

    func update(_ dt: Float) {
        var turnRate: Float = 0
        let before = pos, old = v
        let up = canFly && !fixedWalk && track.map { $0.length > (fig.look.gear.cap > 1 ? 70 : 95) && $0.length - s > 34 && s > 4 } ?? false
        air += clamp((up ? 1 : 0) - air, -dt * 3.2, dt * 2.6); airT += dt
        fig.flying = air
        fig.work += ((act == .sort ? 1 : 0) - fig.work) * min(1, dt * 9)
        if let t = track {
            let left = t.length - s
            // slow down for the end and for corners, softly
            let here = t.direction(s), next = t.direction(min(t.length, s + 13)), bend = acos(clamp(simd_dot(here, next), -1, 1))
            var want = topSpeed * pace * (1 + (0.2 + 0.14 * Float(fig.look.gear.cap)) * air) * (1 - 0.30 * min(1, bend / 1.4))
            let look = t.direction(min(t.length, s + 5))
            wantYaw = atan2(look.y, look.x)
            let off = abs(Self.diff(wantYaw, fig.yaw))
            if off > 0.9 { want *= max(0.12, 1 - (off - 0.9) * 0.75) }           // turn first, then go
            want = min(want, (2 * 118 * grip * max(0.02, left - 0.15)).squareRoot() + 1.5)
            v += clamp(want - v, -330 * grip * dt, 165 * grip * dt)
            // whoever steps to the outside of a curve has the longer way and must not get faster
            let a = t.direction(s), b = t.direction(min(t.length, s + 3)), outer = max(1, 1 - (a.x * b.y - a.y * b.x) / 3 * side)
            s = min(t.length, s + v * dt / outer)
            if let e = goal?.end, left < 7 { wantYaw = e }
            sideV += ((sideGoal * min(1, left / 20) - side) * 60 - sideV * 15.5) * dt
            side += sideV * dt
            var p = t.point(s)
            let d = t.direction(s), n = V2(-d.y, d.x)
            if abs(side) > 0.05 { let q = p + n * side; if fixedWalk || world.scene.isFree(at: q) { p = q } else { side *= 0.8; p += n * side } }
            pos = p
            if t.length - s < 0.12 { arrive() }
        } else if let l = leader { follow(l, dt) } else { v = 0 }
        leaveTrail()
        velocity = dt > 0 ? (pos - before) / dt : .zero
        accel += ((v - old) / max(dt, 0.001) - accel) * min(1, dt * 9)

        // the body turns like a body: gathers speed, slows down, never snaps
        let e = Self.diff(wantYaw, fig.yaw), k: Float = track == nil ? 95 : 130
        turnV += (e * k - turnV * 2 * k.squareRoot() * 0.92) * dt
        turnV = clamp(turnV, -11, 11)
        fig.yaw += turnV * dt
        turnRate = turnV

        // legs: the walk follows the distance, so feet stay where they are put down
        let speed = max(simd_length(velocity), abs(turnRate) * 3.1), r = min(1.15, speed / 60)
        let wheels = fig.look.gear.shoes > 2, run = smooth(76, 96, speed)
        let cycle = wheels ? 34 + 66 * min(1, speed / 110) : fig.look.cycle * fig.look.size * (0.46 + 0.54 * min(1, pow(r, 0.8))) * (1 + 0.45 * run)
        phase = (phase + speed * dt / cycle).truncatingRemainder(dividingBy: 1)
        let wantWalk = smooth(2, 15, speed) * (seated ? 0 : 1)
        walkAmount += (wantWalk - walkAmount) * (1 - exp(-dt * (wantWalk > walkAmount ? 16 : 11)))

        actT += dt * hurry
        var t = actT
        if let L = act.length {
            while let q = events.first, actT >= q.0 { events.removeFirst(); q.1() }
            if actT >= L, !actDone { actDone = true; let a = stand; events = []; hurry = 1; act = a; actT = 0; fig.blend(0.2); t = 0 }
            if backwards { t = max(0, L - t) }
            t = min(t, L)
        }
        var p = Actions.pose(act, t, held: fig.held)
        if walkAmount > 0.004 {
            let springs = fig.look.gear.shoes == 2
            var g = wheels ? Gait.glide(phase: phase, lean: 7 + 9 * min(1, speed / 110), power: smooth(6, 40, speed))
                : Gait.pose(phase: phase, stride: cycle * View3D.floor / fig.look.size, amount: 1, lean: 3 + 3 * r + 6 * run, arms: 0.75 + 0.35 * r + 0.3 * run, bounce: fig.look.bounce, run: run)
            if springs { g.hop += 6.5 * run * Gait.flight(phase) }
            if air > 0.01 { let k = air * air * (3 - 2 * air); g = Pose.mix(g, Gait.fly(airT, lean: 16 + 10 * min(1, v / 130)), k); g.hop += (15 + 5 * Float(max(0, fig.look.gear.cap - 1))) * k + 1.2 * sin(airT * 4) * k }
            switch fig.held {
            case .box: g = Actions.carry(g)
            case .comic, .book, .toy: g = Actions.withComic(g)
            case .bag: g.handL = g.handL * 0.35 + V3(1.5, 1.4, -19.4) * 0.65
            case .broom: let q = Actions.pose(.sweep, 0.24, held: .broom); g.handL = q.handL; g.handR = q.handR; g.elbow = q.elbow
            default: break
            }
            // lean into speeding up, slowing down and curves
            g.spine.x += rad(clamp(accel / 165, -1, 1) * 6.5)
            g.pelvis.y -= rad(clamp(turnRate * v / 330, -1, 1) * 6)
            p = Pose.mix(p, g, walkAmount)
        }
        p.hop += lift + fig.heel
        if wheels, speed > 60, air < 0.5 {                             // little marks behind the wheels, flames behind the jets
            jet -= dt
            if jet < 0 {
                let d = V2(cos(fig.yaw), sin(fig.yaw)), hot = fig.look.gear.shoes == 4
                jet = hot ? 0.03 : 0.09
                world.trail(V3(pos.x - d.x * 5, pos.y - d.y * 5, 2.5), back: -d, hot: hot)
            }
        }
        fig.lookAt = track != nil ? clamp(turnRate * 0.16, -0.5, 0.5) : 0
        fig.update(p, dt: dt, velocity: velocity, turnRate: turnRate)

        let inside = world.scene.inside(pos)
        let l: Float = world.dim ? 0.8 : world.sunny && world.scene.sunny(pos.x, pos.y) ? 1.13 : inside ? 1 : 0.94
        tint += (l - tint) * min(1, dt * 7)
        if let b = bubble, world.time > b.until { bubble = nil }
        if !halted { script.tick(dt) }
    }
}

struct Bubble { var icon: Icon; var until: Float; var born: Float; var alert = false }
