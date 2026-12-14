import Foundation
import Observation
import SensorKit

@MainActor
@Observable
final class AmbientLightService {
    private static let averageWindowSize = 5
    private static let hysteresisLux = 10.0
    private static let defaultThreshold = 50.0
    private static let maxDisplayLux = 2000.0
    private static let refreshInterval: TimeInterval = 60

    var lux: Double = 0
    var smoothedLux: Double = 0
    var threshold: Double = AmbientLightService.defaultThreshold
    var isListening = false
    var isAvailable = true
    var hasReceivedReading = false
    var statusMessage = "Checking SensorKit…"
    var prefersDark = false
    var authorizationStatus: SRAuthorizationStatus = .notDetermined
    var needsAuthorization = false
    var lastSampleDate: Date?
    var detailMessage = "SensorKit records ambient light for research use. Samples become readable after a 24-hour hold."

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

    private let reader = SensorKitLightReader()
    private var recentSamples: [Double] = []
    private var refreshTask: Task<Void, Never>?
    private var bridge: ReaderBridge?

    init() {
        let bridge = ReaderBridge(service: self)
        self.bridge = bridge
        reader.delegate = bridge
        authorizationStatus = reader.authorizationStatus
    }

    func start() {
        guard !isListening else {
            reader.refresh()
            return
        }

        isListening = true
        authorizationStatus = reader.authorizationStatus
        reader.requestAuthorizationIfNeeded()
        startRefreshLoop()
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
        reader.stop()
        isListening = false
        if hasReceivedReading {
            statusMessage = "Paused"
        }
    }

    func requestAuthorization() {
        reader.requestAuthorizationIfNeeded()
    }

    func updateThreshold(_ value: Double) {
        threshold = min(max(value, 0), 500)
        applyThemeHysteresis(forceInitial: !hasReceivedReading)
    }

    fileprivate func handleAuthorization(_ status: SRAuthorizationStatus) {
        authorizationStatus = status
        needsAuthorization = status == .notDetermined

        switch status {
        case .authorized:
            statusMessage = hasReceivedReading ? "Live (SensorKit)" : "Recording…"
            detailMessage = hasReceivedReading
                ? "Showing the latest SensorKit sample released after the 24-hour hold."
                : "Authorized. SensorKit is recording. Lux values appear after the 24-hour holding period."
            isAvailable = true
        case .denied:
            statusMessage = "Authorization denied"
            detailMessage = "Enable Research Sensor & Usage Data for this app in Settings, or request the SensorKit entitlement from Apple."
            isAvailable = false
            needsAuthorization = false
        case .notDetermined:
            statusMessage = "Authorization needed"
            detailMessage = "SensorKit requires Research Sensor access and Apple’s ambient-light reader entitlement."
            needsAuthorization = true
            isAvailable = true
        @unknown default:
            statusMessage = "Unknown authorization"
            detailMessage = "SensorKit returned an unknown authorization state."
            isAvailable = false
        }
    }

    fileprivate func handleLux(_ lux: Double, at date: Date) {
        let wasFirstReading = !hasReceivedReading
        self.lux = max(lux, 0)
        hasReceivedReading = true
        lastSampleDate = date
        statusMessage = "Live (SensorKit)"
        detailMessage = "Latest released sample from \(date.formatted(date: .abbreviated, time: .shortened))."

        recentSamples.append(self.lux)
        if recentSamples.count > Self.averageWindowSize {
            recentSamples.removeFirst(recentSamples.count - Self.averageWindowSize)
        }

        smoothedLux = recentSamples.reduce(0, +) / Double(recentSamples.count)
        applyThemeHysteresis(forceInitial: wasFirstReading)
    }

    fileprivate func handleFetchComplete(sampleCount: Int) {
        guard authorizationStatus == .authorized else { return }

        if sampleCount == 0 && !hasReceivedReading {
            statusMessage = "Recording…"
            detailMessage = "No released samples yet. SensorKit holds new readings for 24 hours before apps can read them."
        } else if sampleCount > 0 {
            statusMessage = "Live (SensorKit)"
        }
    }

    fileprivate func handleFailure(_ message: String) {
        if authorizationStatus != .authorized {
            statusMessage = "SensorKit unavailable"
            detailMessage = message
            isAvailable = false
            return
        }

        detailMessage = message
    }

    private func startRefreshLoop() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(Self.refreshInterval * 1_000_000_000))
                guard !Task.isCancelled else { break }
                await MainActor.run {
                    self?.reader.refresh()
                }
            }
        }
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

@MainActor
private final class ReaderBridge: SensorKitLightReaderDelegate {
    weak var service: AmbientLightService?

    init(service: AmbientLightService) {
        self.service = service
    }

    func lightReaderDidUpdateAuthorization(_ status: SRAuthorizationStatus) {
        service?.handleAuthorization(status)
    }

    func lightReaderDidReceiveLux(_ lux: Double, at date: Date) {
        service?.handleLux(lux, at: date)
    }

    func lightReaderDidFail(_ message: String) {
        service?.handleFailure(message)
    }

    func lightReaderDidCompleteFetch(sampleCount: Int) {
        service?.handleFetchComplete(sampleCount: sampleCount)
    }
}
