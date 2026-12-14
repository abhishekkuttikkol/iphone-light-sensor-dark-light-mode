import Foundation
import Observation

@MainActor
@Observable
final class AmbientLightService {
    private static let averageWindowSize = 5
    private static let hysteresisLux = 10.0
    private static let defaultThreshold = 50.0
    private static let maxDisplayLux = 2000.0

    var lux: Double = 0
    var smoothedLux: Double = 0
    var threshold: Double = AmbientLightService.defaultThreshold
    var isListening = false
    var isAvailable = true
    var hasReceivedReading = false
    var statusMessage = "Demo light source"
    var prefersDark = false
    var needsAuthorization = false
    var detailMessage = "Using a local demo light source until SensorKit is wired."

    var brightnessLabel: String {
        switch smoothedLux {
        case ..<40:
            return "Dark"
        case ..<200:
            return "Dim"
        default:
            return "Bright"
        }
    }

    var normalizedLevel: Double {
        min(max(smoothedLux / Self.maxDisplayLux, 0), 1)
    }

    private var recentSamples: [Double] = []
    private var demoTask: Task<Void, Never>?
    private var demoPhase = 0.0

    func start() {
        guard !isListening else { return }
        isListening = true
        statusMessage = "Live (demo)"
        startDemoLoop()
    }

    func stop() {
        demoTask?.cancel()
        demoTask = nil
        isListening = false
        if hasReceivedReading {
            statusMessage = "Paused"
        }
    }

    func requestAuthorization() {}

    func updateThreshold(_ value: Double) {
        threshold = min(max(value, 0), 500)
        applyThemeHysteresis(forceInitial: !hasReceivedReading)
    }

    private func startDemoLoop() {
        demoTask?.cancel()
        demoTask = Task { [weak self] in
            while !Task.isCancelled {
                await MainActor.run {
                    self?.emitDemoSample()
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func emitDemoSample() {
        demoPhase += 0.35
        let wave = (sin(demoPhase) + 1) / 2
        let sample = 20 + wave * 180
        handleLux(sample)
    }

    private func handleLux(_ lux: Double) {
        let wasFirstReading = !hasReceivedReading
        self.lux = max(lux, 0)
        hasReceivedReading = true
        statusMessage = "Live (demo)"

        recentSamples.append(self.lux)
        if recentSamples.count > Self.averageWindowSize {
            recentSamples.removeFirst(recentSamples.count - Self.averageWindowSize)
        }

        smoothedLux = recentSamples.reduce(0, +) / Double(recentSamples.count)
        applyThemeHysteresis(forceInitial: wasFirstReading)
    }

    private func applyThemeHysteresis(forceInitial: Bool = false) {
        let enterDark = max(0, threshold - Self.hysteresisLux)
        let enterLight = threshold + Self.hysteresisLux

        if forceInitial {
            prefersDark = smoothedLux < threshold
            return
        }

        if prefersDark {
            if smoothedLux >= enterLight {
                prefersDark = false
            }
        } else if smoothedLux <= enterDark {
            prefersDark = true
        }
    }
}
