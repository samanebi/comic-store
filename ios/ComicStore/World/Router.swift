import simd

/// Finds a way through the store: along the walls, few turns, keeping to the right so every aisle has two lanes.
final class Router {
    let scene: StoreScene
    private let n: Int
    private var cost: [Float], from: [Int32], done: [Bool], extra: [Float], tight: [Bool] = []
    private var heap: [(Float, Int32)] = []
    private static let hx = [1, 0, -1, 0], hy = [0, 1, 0, -1], turn: Float = 9
    private static let lane: [Float] = [250, 60, 234, 92], street: [Float] = [250, 304, 234, 312]

    init(_ s: StoreScene) {
        scene = s
        n = s.gridW * s.gridH
        cost = .init(repeating: 0, count: n * 4); from = .init(repeating: -1, count: n * 4); done = .init(repeating: false, count: n * 4); extra = .init(repeating: 0, count: n)
        refresh()
    }
    /// Call after furniture moved.
    func refresh() {
        tight = .init(repeating: false, count: n)
        for j in 0..<scene.gridH { for i in 0..<scene.gridW {
            for a in -1...1 { for b in -1...1 where !scene.isFree(i + a, j + b) { tight[j * scene.gridW + i] = true } }
        } }
    }
    func nearest(_ p: V2) -> (Int, Int) {
        let (i, j) = scene.cell(p.x, p.y)
        for r in 0..<14 { for a in -r...r { for b in -r...r where max(abs(a), abs(b)) == r && scene.isFree(i + a, j + b) { return (i + a, j + b) } } }
        return (i, j)
    }
    private func push(_ f: Float, _ s: Int) {
        heap.append((f, Int32(s)))
        var k = heap.count - 1
        while k > 0 { let p = (k - 1) >> 1; if heap[p].0 <= heap[k].0 { break }; heap.swapAt(p, k); k = p }
    }
    private func pop() -> (Float, Int)? {
        guard let t = heap.first else { return nil }
        let e = heap.removeLast()
        if !heap.isEmpty {
            heap[0] = e
            var k = 0
            while true {
                var c = 2 * k + 1
                if c >= heap.count { break }
                if c + 1 < heap.count, heap[c + 1].0 < heap[c].0 { c += 1 }
                if heap[k].0 <= heap[c].0 { break }
                heap.swapAt(c, k); k = c
            }
        }
        return (t.0, Int(t.1))
    }
    static func heading(_ yaw: Float) -> Int { let k = Int((yaw / (.pi / 2)).rounded()) % 4; return k < 0 ? k + 4 : k }

    /// Corner points from a to b, always with the start as the first one. `end`: wanted heading at the goal. `avoid`: people standing in the way.
    func route(from a: V2, to b: V2, heading: Int?, end: Int?, avoid: [(V2, Float)]) -> [V2]? {
        let W = scene.gridW, (si, sj) = nearest(a), (ti, tj) = nearest(b)
        if si == ti, sj == tj { return [a, b] }
        for i in 0..<n * 4 { cost[i] = 1e9; from[i] = -1; done[i] = false }
        for i in 0..<n { extra[i] = 0 }
        for (p, c) in avoid {
            let (i, j) = scene.cell(p.x, p.y)
            for x in -4...4 { for y in -4...4 where x * x + y * y <= 18 {
                let u = i + x, v = j + y
                if u >= 0, v >= 0, u < W, v < scene.gridH, abs(u - ti) + abs(v - tj) > 1 { extra[v * W + u] = max(extra[v * W + u], c) }
            } }
        }
        heap.removeAll(keepingCapacity: true)
        func est(_ i: Int, _ j: Int) -> Float { 0.9 * Float(abs(i - ti) + abs(j - tj)) }
        for h in 0..<4 {
            let s = (sj * W + si) * 4 + h
            cost[s] = heading == nil || heading == h ? 0 : (heading! + 2) % 4 == h ? 4 : 2
            push(cost[s] + est(si, sj), s)
        }
        var goal = -1, best: Float = 1e9
        while let (f, s) = pop() {
            if f >= best { break }
            if done[s] { continue }
            done[s] = true
            let h = s & 3, m = s >> 2, i = m % W, j = m / W
            if i == ti, j == tj {
                let c = cost[s] + (end == nil || end == h ? 0 : 5)
                if c < best { best = c; goal = s }
                continue
            }
            for q in 0..<4 where q != (h + 2) % 4 {
                let a = i + Self.hx[q], b = j + Self.hy[q]
                guard scene.isFree(a, b) else { continue }
                let k = b * W + a, p = scene.cellCenter(a, b), lane = (p.x > 296 ? Self.street : Self.lane)[q] == (q % 2 == 1 ? p.x : p.y)
                let c = cost[s] + (lane ? 0.9 : 1) + (tight[k] ? 0.35 : 0) + (p.x < 30 && p.y < 208 ? 1.5 : 0) + (q == h ? 0 : Self.turn) + extra[k], t = k * 4 + q
                if c < cost[t] { cost[t] = c; from[t] = Int32(s); push(c + est(a, b), t) }
            }
        }
        guard goal >= 0 else { return nil }
        var way: [V2] = [], s = goal, last = -1, cell = -1, noted = -1
        while s >= 0 { cell = s >> 2; if s & 3 != last { way.append(scene.cellCenter(cell % W, cell / W)); noted = cell }; last = s & 3; s = Int(from[s]) }
        if noted != cell || way.count == 1 { way.append(scene.cellCenter(cell % W, cell / W)) }
        way.reverse()
        if way.count > 1 { way[way.count - 1] = b }
        return way
    }
}

/// A walked line with soft corners, measured by length.
struct Track {
    private(set) var pts: [V2] = [], at: [Float] = []
    var length: Float { at.last ?? 0 }
    /// The next narrow aisle on the way, if there is one.
    func lane(from: Float, to: Float, _ world: World) -> Int? {
        for q in stride(from: from + 4, through: to, by: 5) { if let l = world.lane(point(q)) { return l } }
        return nil
    }

    init(_ raw: [V2], radius: Float = 19, free: (V2) -> Bool) {
        var way: [V2] = []
        for p in raw where way.last.map({ simd_distance($0, p) > 0.6 }) ?? true { way.append(p) }
        // drop points in the middle of a straight line, and points that would mean stepping back for a moment
        var i = 1
        while i + 1 < way.count {
            let u = simd_normalize(way[i] - way[i - 1]), v = simd_normalize(way[i + 1] - way[i]), k = simd_dot(u, v)
            if k > 0.999 || (k < -0.5 && min(simd_distance(way[i], way[i - 1]), simd_distance(way[i], way[i + 1])) < 9) { way.remove(at: i); i = max(1, i - 1) } else { i += 1 }
        }
        guard let first = way.first else { return }
        add(first)
        guard way.count > 1 else { return }
        for k in 1..<way.count {
            if k == way.count - 1 { line(to: way[k]); break }
            let c = way[k], a = way[k - 1], b = way[k + 1], u = simd_normalize(c - a), v = simd_normalize(b - c)
            var cut = min(radius, simd_distance(a, c) * (k == 1 ? 0.95 : 0.5), simd_distance(b, c) * (k == way.count - 2 ? 0.95 : 0.5))
            var arc: [V2] = []
            for _ in 0..<4 {
                let p0 = c - u * cut, p3 = c + v * cut, p1 = c - u * cut * 0.36, p2 = c + v * cut * 0.36, n = max(4, Int(cut * 1.3))
                arc = (0...n).map { q in let t = Float(q) / Float(n), s = 1 - t; return p0 * (s * s * s) + p1 * (3 * s * s * t) + p2 * (3 * s * t * t) + p3 * (t * t * t) }
                if arc.allSatisfy(free) { break }
                cut *= 0.6
            }
            line(to: arc[0])
            for p in arc.dropFirst() { add(p) }
        }
    }
    private mutating func add(_ p: V2) {
        if let q = pts.last { let d = simd_distance(p, q); if d < 0.01 { return }; at.append(length + d) } else { at.append(0) }
        pts.append(p)
    }
    private mutating func line(to p: V2) {
        guard let q = pts.last else { return add(p) }
        let d = simd_distance(p, q), n = max(1, Int(d / 6))
        for k in 1...n { add(q + (p - q) * (Float(k) / Float(n))) }
    }
    func point(_ s: Float) -> V2 {
        guard pts.count > 1 else { return pts.first ?? .zero }
        if s <= 0 { return pts[0] }
        if s >= length { return pts[pts.count - 1] }
        var lo = 0, hi = at.count - 1
        while hi - lo > 1 { let m = (lo + hi) / 2; if at[m] <= s { lo = m } else { hi = m } }
        return pts[lo] + (pts[hi] - pts[lo]) * ((s - at[lo]) / (at[hi] - at[lo]))
    }
    func direction(_ s: Float) -> V2 {
        let a = point(max(0, s - 1.6)), b = point(min(length, s + 1.6)), d = b - a, l = simd_length(d)
        return l > 0.001 ? d / l : V2(1, 0)
    }
}
