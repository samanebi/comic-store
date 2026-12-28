import AVFoundation

/// Small sounds, made from plain waves when the game starts.
final class SoundBox {
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = [], next = 0
    private var bank: [Sound: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private enum Wave { case sine, square, triangle, noise }

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        for _ in 0..<8 { let p = AVAudioPlayerNode(); engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format); players.append(p) }
        engine.mainMixerNode.outputVolume = 0.5
        bank[.bell] = make([(1318, 0, 0.5, .sine, 0.22), (1046, 0.16, 0.6, .sine, 0.20)])
        bank[.pop] = make([(520, 0, 0.07, .triangle, 0.3), (780, 0.04, 0.08, .triangle, 0.25)])
        bank[.coin] = make([(988, 0, 0.09, .square, 0.12), (1319, 0.08, 0.32, .square, 0.12)])
        bank[.step] = make([(180, 0, 0.03, .noise, 0.05)])
        bank[.sweep] = make([(0, 0, 0.24, .noise, 0.07)])
        bank[.box] = make([(120, 0, 0.10, .triangle, 0.5), (80, 0.02, 0.12, .noise, 0.12)])
        bank[.page] = make([(0, 0, 0.10, .noise, 0.09), (660, 0.05, 0.08, .triangle, 0.15)])
        bank[.level] = make([(523, 0, 0.12, .square, 0.12), (659, 0.10, 0.12, .square, 0.12), (784, 0.20, 0.12, .square, 0.12), (1046, 0.30, 0.45, .square, 0.13), (1318, 0.30, 0.45, .triangle, 0.16)])
        bank[.good] = make([(659, 0, 0.10, .triangle, 0.28), (880, 0.09, 0.22, .triangle, 0.28)])
        bank[.bad] = make([(330, 0, 0.13, .triangle, 0.28), (247, 0.12, 0.22, .triangle, 0.28)])
        bank[.angry] = make([(140, 0, 0.12, .square, 0.12), (120, 0.14, 0.18, .square, 0.12)])
        bank[.tap] = make([(700, 0, 0.04, .triangle, 0.2)])
        bank[.open] = make([(210, 0, 0.07, .triangle, 0.25), (280, 0.05, 0.07, .triangle, 0.2)])
        bank[.close] = make([(240, 0, 0.05, .triangle, 0.25), (150, 0.05, 0.08, .triangle, 0.3)])
        for (i, f) in [784, 880, 988, 1175, 1319, 1568, 1760, 1976].enumerated() { bank[.chime(i)] = make([(Float(f), 0, 0.07, .square, 0.10), (Float(f) * 1.335, 0.06, 0.26, .square, 0.11)]) }
        bank[.beep] = make([(1760, 0, 0.08, .square, 0.10)])
        bank[.zip] = make([(300, 0, 0.05, .square, 0.09), (420, 0.045, 0.05, .square, 0.09), (560, 0.09, 0.05, .square, 0.09), (740, 0.135, 0.07, .square, 0.09)])
        bank[.gift] = make([(659, 0, 0.10, .triangle, 0.26), (784, 0.09, 0.10, .triangle, 0.26), (988, 0.18, 0.10, .triangle, 0.26), (1319, 0.27, 0.5, .triangle, 0.28)])
        bank[.rush] = make([(784, 0, 0.09, .square, 0.12), (784, 0.13, 0.09, .square, 0.12), (1046, 0.26, 0.30, .square, 0.13)])
        bank[.hush] = make([(392, 0, 0.16, .triangle, 0.26), (370, 0.17, 0.16, .triangle, 0.24), (349, 0.34, 0.16, .triangle, 0.22), (330, 0.51, 0.6, .triangle, 0.24)])
        bank[.alarm] = make([(988, 0, 0.10, .square, 0.12), (740, 0.12, 0.10, .square, 0.12), (988, 0.24, 0.10, .square, 0.12), (740, 0.36, 0.18, .square, 0.12)])
        bank[.crash] = make([(90, 0, 0.22, .triangle, 0.5), (0, 0, 0.34, .noise, 0.22), (160, 0.12, 0.10, .triangle, 0.3), (110, 0.22, 0.16, .triangle, 0.3)])
        bank[.zap] = make([(1400, 0, 0.04, .square, 0.10), (300, 0.04, 0.05, .square, 0.11), (1100, 0.09, 0.04, .square, 0.10), (180, 0.13, 0.16, .square, 0.11), (0, 0, 0.24, .noise, 0.07)])
        bank[.meow] = make([(620, 0, 0.12, .triangle, 0.22), (820, 0.08, 0.18, .triangle, 0.24), (700, 0.2, 0.16, .triangle, 0.2), (560, 0.3, 0.24, .triangle, 0.16)])
        bank[.fix] = make([(1250, 0, 0.05, .triangle, 0.2), (620, 0.02, 0.06, .triangle, 0.2)])
        bank[.slow] = make([(740, 0, 0.16, .sine, 0.2), (560, 0.13, 0.18, .sine, 0.2), (415, 0.28, 0.22, .sine, 0.2), (311, 0.45, 0.4, .sine, 0.2)])
        bank[.cheer] = make([(523, 0, 0.10, .triangle, 0.2), (659, 0.07, 0.10, .triangle, 0.2), (784, 0.14, 0.12, .triangle, 0.22), (1046, 0.24, 0.32, .triangle, 0.22), (0, 0.1, 0.5, .noise, 0.05)])
        bank[.stock] = make([(420, 0, 0.04, .triangle, 0.22), (560, 0.05, 0.05, .triangle, 0.2)])
    }
    private func make(_ tones: [(Float, Float, Float, Wave, Float)]) -> AVAudioPCMBuffer {
        let rate: Float = 44100, n = Int((tones.map { $0.1 + $0.2 }.max()! + 0.02) * rate)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
        b.frameLength = AVAudioFrameCount(n)
        let out = b.floatChannelData![0]
        for i in 0..<n { out[i] = 0 }
        for (f, at, len, w, vol) in tones {
            var low: Float = 0
            let start = Int(at * rate), count = Int(len * rate)
            for i in 0..<count {
                let t = Float(i) / rate, ph = (f * t).truncatingRemainder(dividingBy: 1), k = Float(i) / Float(count), env = min(1, t / 0.004) * pow(1 - k, 2.2)
                let v: Float
                switch w {
                case .sine: v = sin(ph * 2 * .pi)
                case .square: v = ph < 0.5 ? 1 : -1
                case .triangle: v = 4 * abs(ph - 0.5) - 1
                case .noise: low += (Float.random(in: -1...1) - low) * 0.35; v = low * 2
                }
                out[start + i] += v * env * vol
            }
        }
        return b
    }
    private var quietUntil = Date.distantPast
    /// The players start once and then only get new sounds, because starting one waits for the speaker and can fail.
    /// The phone can stop the sound at any moment: a call, headphones that go away. Then the game goes on without it and tries again a little later.
    func play(_ s: Sound) {
        guard let b = bank[s], Date() > quietUntil else { return }
        let p = players[next]
        next = (next + 1) % players.count
        do {
            if !engine.isRunning { try engine.start() }
            if !p.isPlaying { if #available(iOS 27, *) { try p.playAudio() } else if engine.isRunning { p.play() } }
            p.scheduleBuffer(b, at: nil, options: .interrupts)
        } catch { quietUntil = Date().addingTimeInterval(3) }
    }
}
