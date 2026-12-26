import Metal
import QuartzCore
import simd

struct Uniforms {
    var view = V2.zero, cam = V2.zero
    var scale: Float = 4, radius: Float = 0.36, seam: Float = 0.10, time: Float = 0
    var sky = SIMD4<Float>(0.718, 0.788, 0.827, 1), outside = SIMD4<Float>(1, 1, 1, 1), inside = SIMD4<Float>(1, 1, 1, 1)
    var place = SIMD4<Float>.zero, place2 = SIMD4<Float>.zero
    var glow = (SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero)          // how strongly each tappable place lights up
    mutating func light(_ v: [Float]) { withUnsafeMutableBytes(of: &glow) { q in let f = q.bindMemory(to: Float.self); for i in 0..<min(24, v.count) { f[i] = v[i] } } }
}
struct Instance { var rect: SIMD4<Float>, uv = SIMD4<Float>(0, 0, 1, 1), color = SIMD4<Float>(1, 1, 1, 1), extra = SIMD4<Float>.zero }

/// Draws the store, the people and everything floating above them. One pass, every frame.
final class Renderer {
    private static let frames = 3
    let device: MTLDevice
    private let queue: MTLCommandQueue, scenePipe: MTLRenderPipelineState, spritePipe: MTLRenderPipelineState
    private let gate = DispatchSemaphore(value: frames)
    private var turn = 0
    private let sceneColor: MTLTexture, sceneData: MTLTexture
    private let figColor: [MTLTexture], figDepth: [MTLTexture], signTex: MTLTexture
    private var buffers: [MTLBuffer]
    private let cv = PixelCanvas(w: 100, h: 112, ax: 50, ay: 88)
    private static let figW = 1000, figRows = 8
    private var signs: [String: (SIMD4<Float>, V2)] = [:], signX = 0, signY = 0, signRow = 0
    private var data: [SIMD4<UInt16>] = []

    /// The shaders are compiled when the game starts, so building the app does not need Xcode's separate Metal Toolchain.
    private static func library(_ d: MTLDevice) -> MTLLibrary? {
        guard let u = Bundle.main.url(forResource: "Shaders.metal", withExtension: "txt"), let s = try? String(contentsOf: u, encoding: .utf8) else { return nil }
        do { return try d.makeLibrary(source: s, options: nil) } catch { print("shaders:", error); return nil }
    }

    init?(scene: StoreScene) {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue(), let lib = Self.library(d) else { return nil }
        device = d; queue = q
        func tex(_ f: MTLPixelFormat, _ w: Int, _ h: Int) -> MTLTexture {
            let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: w, height: h, mipmapped: false)
            t.usage = .shaderRead; t.storageMode = .shared
            return d.makeTexture(descriptor: t)!
        }
        sceneColor = tex(.rgba8Unorm, scene.W, scene.H); sceneData = tex(.rgba16Uint, scene.W, scene.H)
        figColor = (0..<Self.frames).map { _ in tex(.rgba8Unorm, Self.figW, 112 * Self.figRows) }
        figDepth = (0..<Self.frames).map { _ in tex(.r16Uint, Self.figW, 112 * Self.figRows) }
        signTex = tex(.rgba8Unorm, 1024, 512)
        buffers = (0..<Self.frames).map { _ in d.makeBuffer(length: MemoryLayout<Instance>.stride * 1024, options: .storageModeShared)! }
        func pipe(_ v: String, _ f: String, blend: Bool) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.vertexFunction = lib.makeFunction(name: v); p.fragmentFunction = lib.makeFunction(name: f)
            let c = p.colorAttachments[0]!
            c.pixelFormat = .bgra8Unorm
            c.isBlendingEnabled = blend
            c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
            c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try d.makeRenderPipelineState(descriptor: p)
        }
        guard let a = try? pipe("sceneVertex", "sceneFragment", blend: false), let b = try? pipe("spriteVertex", "spriteFragment", blend: true) else { return nil }
        scenePipe = a; spritePipe = b
        data = .init(repeating: .zero, count: scene.W * scene.H)
    }

    private func upload(_ s: StoreScene) {
        guard let q = s.dirty else { return }
        s.dirty = nil
        let x0 = max(0, q.x0), y0 = max(0, q.y0), x1 = min(s.W, q.x1), y1 = min(s.H, q.y1)
        guard x1 > x0, y1 > y0 else { return }
        for y in y0..<y1 { for i in (y * s.W + x0)..<(y * s.W + x1) { data[i] = SIMD4(s.depth[i], s.glass[i], (s.isFloor[i] ? 1 : 0) | (s.indoors[i] ? 2 : 0), UInt16(s.glow[i])) } }
        let r = MTLRegionMake2D(x0, y0, x1 - x0, y1 - y0), o = y0 * s.W + x0
        s.color.withUnsafeBufferPointer { sceneColor.replace(region: r, mipmapLevel: 0, withBytes: $0.baseAddress! + o, bytesPerRow: s.W * 4) }
        data.withUnsafeBufferPointer { sceneData.replace(region: r, mipmapLevel: 0, withBytes: $0.baseAddress! + o, bytesPerRow: s.W * 8) }
    }

    /// A small drawing that stays in memory: balloons, words, dirt. Returns its place and its anchor.
    private func sign(_ key: String, _ make: () -> Bitmap) -> (SIMD4<Float>, V2) {
        if let s = signs[key] { return s }
        let b = make()
        if signX + b.w + 1 > 1024 { signX = 0; signY += signRow + 1; signRow = 0 }
        if signY + b.h > 512 { signs.removeAll(); signX = 0; signY = 0; signRow = 0 }
        signTex.replace(region: MTLRegionMake2D(signX, signY, b.w, b.h), mipmapLevel: 0, withBytes: b.px, bytesPerRow: b.w * 4)
        let r = (SIMD4<Float>(Float(signX), Float(signY), Float(b.w), Float(b.h)), V2(b.ax, b.ay))
        signs[key] = r
        signX += b.w + 1; signRow = max(signRow, b.h)
        return r
    }

    func draw(_ w: World, uniforms u0: Uniforms, to layer: CAMetalLayer, at time: CFTimeInterval) {
        guard layer.drawableSize.width > 0, let drawable = layer.nextDrawable() else { return }
        gate.wait()
        turn = (turn + 1) % Self.frames
        upload(w.scene)
        let sc = w.scene
        var u = u0
        u.place = SIMD4(Float(sc.d.c0), Float(sc.d.r0), Float(sc.d.ox), Float(sc.d.oy)); u.place2.x = Float(sc.d.g); u.place2.y = sc.layout.push; u.place2.w = sc.layout.pull
        var list: [Instance] = []
        list.reserveCapacity(300)

        // flat on the floor
        for m in w.decals {
            let (uv, a) = sign("decal\(m.kind)") { Bitmap.dirt(m.kind) }
            let c = (sc.col(m.p.x, m.p.y)).rounded(), r = (sc.row(m.p.x, m.p.y, 0)).rounded()
            list.append(Instance(rect: SIMD4(c - a.x, r - a.y, uv.z, uv.w), uv: uv, color: SIMD4(1, 1, 1, m.alpha), extra: SIMD4(0, 5, 0, 0)))
        }
        func ring(_ p: V2, _ R: Float, _ width: Float, _ c: V3, _ a: Float) {
            let q = R * 1.5 + 2
            list.append(Instance(rect: SIMD4(sc.col(p.x, p.y) - q, sc.row(p.x, p.y, 0) - q / 2 - 1, q * 2, q + 2), uv: SIMD4(width, 0, 1, 1), color: SIMD4(c, a), extra: SIMD4(R, 4, p.x, p.y)))
        }
        for r in w.rings { let k = r.t / r.life; ring(r.p, r.radius * (1 - (1 - k) * (1 - k)), 3 * (1 - k) + 0.8, r.color, 1 - k) }
        for m in w.marks { ring(m.p, 9 + (m.first ? sin(w.time * 6) * 1.1 : 0), 2.2, V3(1, 0.98, 0.9), m.first ? 0.95 : 0.6) }

        // people and boxes, from back to front
        struct Item { var z: Float; var p: V2; var h: Float; var person: Person?; var thing: Thing? }
        var items = w.people.map { Item(z: $0.pos.x + $0.pos.y, p: $0.pos, h: 0, person: $0) }
        items += w.things.map { Item(z: $0.p.x + $0.p.y + $0.z * 0.5, p: $0.p, h: $0.z, thing: $0) }
        items.sort { $0.z < $1.z }
        for i in items {
            let R: Float, a: Float
            if let q = i.person { let hop = q.fig.pose.hop; R = (7.8 - min(3, hop * 0.14)) * (0.35 + 0.65 * q.fig.look.size); a = q.fade * (q.seated ? 0.5 : 1) * (1 - min(0.5, hop * 0.02)) } else { R = 10; a = i.h > 0 ? 0 : i.thing!.fade }
            guard a > 0 else { continue }
            let c = sc.col(i.p.x - 1.4, i.p.y - 0.7), r = sc.row(i.p.x - 1.4, i.p.y - 0.7, 0)
            list.append(Instance(rect: SIMD4(c - 13, r - 8, 26, 16), color: SIMD4(1, 1, 1, a), extra: SIMD4(R, 1, c, r)))
        }
        let per = Self.figW / 100
        for (k, i) in items.prefix(per * Self.figRows).enumerated() {
            cv.clear()
            var tint: Float = 1, fade: Float = 1
            if let q = i.person { q.fig.draw(into: cv); tint = q.tint; fade = q.fade } else if let t = i.thing { t.draw(into: cv); fade = t.fade }
            let x = k % per * 100, y = k / per * 112, reg = MTLRegionMake2D(x, y, 100, 112)
            figColor[turn].replace(region: reg, mipmapLevel: 0, withBytes: cv.color, bytesPerRow: 400)
            figDepth[turn].replace(region: reg, mipmapLevel: 0, withBytes: cv.depth, bytesPerRow: 200)
            let c = sc.col(i.p.x, i.p.y) - 50, r = sc.row(i.p.x, i.p.y, i.h) - 88
            list.append(Instance(rect: SIMD4(c, r, 100, 112), uv: SIMD4(Float(x), Float(y), 100, 112), color: SIMD4(tint, sc.inside(i.p) ? 1 : 0, 1, fade), extra: SIMD4(sc.base(i.p.x, i.p.y) + i.h, 0, i.p.x, i.p.y)))
        }

        // the long arm: a folding lattice with a glove at the end
        if let q = w.reach, q.k > 0.01 {
            let way = q.to - q.from, tip = q.from + way * q.k, d = simd_length(way) * q.k, cells: Float = 11, tall = max(1.6, 7.5 * (1 - q.k * 0.72)), n = max(8, Int(d / 1.1))
            func tile(_ p: V3, _ size: Float, _ hex: UInt32, _ near: Float) {
                list.append(Instance(rect: SIMD4(sc.col(p.x, p.y) - size / 2, sc.row(p.x, p.y, p.z) - size / 2, size, size), color: SIMD4(V3(Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)) / 255, 1), extra: SIMD4(sc.base(p.x, p.y) + p.z + near, 3, 0, 0)))
            }
            for pass in 0..<2 { for i in 0...n {
                let u = Float(i) / Float(n), z = abs((u * cells).truncatingRemainder(dividingBy: 2) - 1) * 2 - 1, p = q.from + (tip - q.from) * u
                for sd in [Float(1), -1] { tile(p + V3(0, 0, z * tall * sd), pass == 0 ? 2.8 : 1.5, pass == 0 ? 0x23262e : sd > 0 ? 0xf2a93b : 0xd9dde2, 8) }
            } }
            tile(tip, 11, 0x5f1c18, 12); tile(tip, 9.4, 0xcf3f33, 13); tile(tip + V3(0, 0, 1.6), 3.4, 0xf08a78, 14)
        }

        // sparks, balloons, words
        for s in w.sparks {
            let a = s.t > s.life * 0.7 ? 1 - (s.t - s.life * 0.7) / (s.life * 0.3) : 1
            list.append(Instance(rect: SIMD4(sc.col(s.p.x, s.p.y) - s.size / 2, sc.row(s.p.x, s.p.y, s.p.z) - s.size / 2, s.size, s.size), color: SIMD4(s.color, a), extra: SIMD4(sc.base(s.p.x, s.p.y) + s.p.z + (s.paper ? 40 : 8), 3, 0, 0)))
        }
        func put(_ key: String, _ p: V3, zoom: Float = 1, alpha: Float = 1, _ make: () -> Bitmap) {
            let (uv, a) = sign(key, make)
            list.append(Instance(rect: SIMD4(sc.col(p.x, p.y) - a.x * zoom, sc.row(p.x, p.y, p.z) - a.y * zoom, uv.z * zoom, uv.w * zoom), uv: uv, color: SIMD4(1, 1, 1, alpha), extra: SIMD4(0, 2, 0, 0)))
        }
        for c in w.coins {
            let turn = c.p.z > 0 || c.taken >= 0 ? Int(c.t * 14) % 4 : max(0, Int((c.t + Float(c.id % 7) * 0.3).truncatingRemainder(dividingBy: 2.1) * 12) - 21) % 4
            put("coin\(turn)\(c.value > 3)", c.p + V3(0, 0, 2), zoom: min(1, 0.4 + c.t * 4), alpha: c.taken < 0 ? 1 : 1 - max(0, c.taken - 0.2) / 0.14) { Bitmap.coin(turn, big: c.value > 3) }
        }
        for t in w.tips { put("b\(t.icon.rawValue)\(t.alert)", t.p + V3(0, 0, sin(w.time * 3.6 + t.p.x) * 0.9), zoom: t.zoom, { Bitmap.balloon(t.icon, alert: t.alert) }) }
        for q in w.people {
            let top = V3(q.pos.x, q.pos.y, (q.seated ? 45 : 57) * q.fig.look.size + q.fig.pose.hop * 0.8)
            if let b = q.bubble {
                let k = clamp((w.time - b.born) / 0.22), out = clamp((b.until - w.time) / 0.12), z = k < 1 ? 1 + 0.28 * sin(k * .pi) - (1 - k) * (1 - k) : out
                put("b\(b.icon.rawValue)\(b.alert)", top, zoom: max(0.05, z)) { Bitmap.balloon(b.icon, alert: b.alert) }
            } else if let v = q.patience { let n = max(1, Int((15 * v).rounded(.up))); put("p\(n)", top + V3(0, 0, 3)) { Bitmap.patience(n) } }
            if q.bar >= 0 { let n = Int(21 * clamp(q.bar)); put("g\(n)", top + V3(0, 0, 3)) { Bitmap.bar(n) } }
        }
        if w.stockBar >= 0 { let n = Int(21 * clamp(w.stockBar)); put("g\(n)", V3(136, 0, 92)) { Bitmap.bar(n) } }
        for n in w.notes {
            let k = min(1, n.t / 0.2), up = n.big ? 9 * k + n.t * 5 : 17 * (1 - pow(1 - n.t / n.life, 2)), z: Float = k < 1 ? 0.6 + 0.4 * k + 0.25 * sin(k * .pi) : 1
            put("w\(n.big)\(n.text)\(n.color)", n.p + V3(0, 0, up), zoom: z, alpha: min(1, (n.life - n.t) / 0.25)) { Bitmap.words(n.text, big: n.big, color: n.color) }
        }

        if let p = w.pointer {                                    // a hand that taps the place again and again
            let k = (w.time * 1.25).truncatingRemainder(dividingBy: 1), down = k < 0.3 ? smooth(0, 0.3, k) : 1 - smooth(0.42, 0.8, k)
            put("hand", p + V3(0, 0, -7 * (1 - down)), zoom: 1.5 - 0.16 * down) { Bitmap.hand() }
        }

        let count = min(list.count, 1024)
        list.withUnsafeBytes { buffers[turn].contents().copyMemory(from: $0.baseAddress!, byteCount: count * MemoryLayout<Instance>.stride) }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let cb = queue.makeCommandBuffer(), let e = cb.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        e.setRenderPipelineState(scenePipe)
        e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        e.setFragmentTexture(sceneColor, index: 0); e.setFragmentTexture(sceneData, index: 1)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if count > 0 {
            e.setRenderPipelineState(spritePipe)
            e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
            e.setVertexBuffer(buffers[turn], offset: 0, index: 1); e.setFragmentBuffer(buffers[turn], offset: 0, index: 1)
            e.setFragmentTextures([figColor[turn], figDepth[turn], signTex, sceneData], range: 0..<4)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
        }
        e.endEncoding()
        let g = gate
        cb.addCompletedHandler { _ in g.signal() }
        cb.present(drawable, atTime: time)
        cb.commit()
    }
}
