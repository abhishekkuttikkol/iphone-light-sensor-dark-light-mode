import Foundation
import SensorKit

@MainActor
protocol SensorKitLightReaderDelegate: AnyObject {
    func lightReaderDidUpdateAuthorization(_ status: SRAuthorizationStatus)
    func lightReaderDidReceiveLux(_ lux: Double, at date: Date)
    func lightReaderDidFail(_ message: String)
    func lightReaderDidCompleteFetch(sampleCount: Int)
}

final class SensorKitLightReader: NSObject, SRSensorReaderDelegate {
    weak var delegate: SensorKitLightReaderDelegate?

    private let reader = SRSensorReader(sensor: .ambientLightSensor)
    private var device: SRDevice = .current
    private var isRecording = false
    private var latestLux: Double?
    private var samplesInCurrentFetch = 0

    var authorizationStatus: SRAuthorizationStatus {
        reader.authorizationStatus
    }

    override init() {
        super.init()
        reader.delegate = self
    }

    func requestAuthorizationIfNeeded() {
        switch reader.authorizationStatus {
        case .authorized:
            Task { @MainActor in
                self.delegate?.lightReaderDidUpdateAuthorization(.authorized)
            }
            startRecordingAndFetch()
        case .denied:
            Task { @MainActor in
                self.delegate?.lightReaderDidUpdateAuthorization(.denied)
            }
        case .notDetermined:
            SRSensorReader.requestAuthorization(sensors: [.ambientLightSensor]) { [weak self] error in
                Task { @MainActor in
                    guard let self else { return }
                    if let error, !Self.isAlreadyAuthorizedError(error) {
                        self.delegate?.lightReaderDidFail(error.localizedDescription)
                    }
                    self.delegate?.lightReaderDidUpdateAuthorization(self.reader.authorizationStatus)
                    if self.reader.authorizationStatus == .authorized {
                        self.startRecordingAndFetch()
                    }
                }
            }
        @unknown default:
            Task { @MainActor in
                self.delegate?.lightReaderDidFail("Unknown SensorKit authorization state.")
            }
        }
    }

    func startRecordingAndFetch() {
        guard reader.authorizationStatus == .authorized else { return }

        if !isRecording {
            reader.startRecording()
            isRecording = true
        }

        reader.fetchDevices()
        fetchRecentSamples()
    }

    func stop() {
        if isRecording {
            reader.stopRecording()
            isRecording = false
        }
    }

    func refresh() {
        guard reader.authorizationStatus == .authorized else { return }
        fetchRecentSamples()
    }

    private func fetchRecentSamples() {
        let request = SRFetchRequest()
        request.device = device

        let now = CFAbsoluteTimeGetCurrent()
        let holdingPeriod: CFAbsoluteTime = 24 * 60 * 60
        let lookback: CFAbsoluteTime = 7 * 24 * 60 * 60

        request.from = SRAbsoluteTime(now - lookback)
        request.to = SRAbsoluteTime(now - holdingPeriod)

        samplesInCurrentFetch = 0
        latestLux = nil
        reader.fetch(request)
    }

    private static func isAlreadyAuthorizedError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == "SRErrorDomain", nsError.code == 8201 {
            return true
        }

        for underlying in nsError.underlyingErrors {
            let nested = underlying as NSError
            if nested.domain == "SRErrorDomain", nested.code == 8201 {
                return true
            }
        }

        return false
    }

    func sensorReader(
        _ reader: SRSensorReader,
        didChange authorizationStatus: SRAuthorizationStatus
    ) {
        Task { @MainActor in
            self.delegate?.lightReaderDidUpdateAuthorization(authorizationStatus)
            if authorizationStatus == .authorized {
                self.startRecordingAndFetch()
            }
        }
    }

    func sensorReader(_ reader: SRSensorReader, didFetch devices: [SRDevice]) {
        if let first = devices.first {
            device = first
            fetchRecentSamples()
        }
    }

    func sensorReader(_ reader: SRSensorReader, fetchDevicesDidFailWithError error: Error) {
        Task { @MainActor in
            self.delegate?.lightReaderDidFail(error.localizedDescription)
        }
    }

    func sensorReader(
        _ reader: SRSensorReader,
        fetching fetchRequest: SRFetchRequest,
        didFetchResult result: SRFetchResult<AnyObject>
    ) -> Bool {
        guard let sample = result.sample as? SRAmbientLightSample else {
            return true
        }

        let lux = sample.lux.converted(to: .lux).value
        latestLux = lux
        samplesInCurrentFetch += 1

        let date = Date(timeIntervalSinceReferenceDate: result.timestamp.toCFAbsoluteTime())
        Task { @MainActor in
            self.delegate?.lightReaderDidReceiveLux(lux, at: date)
        }
        return true
    }

    func sensorReader(_ reader: SRSensorReader, didCompleteFetch fetchRequest: SRFetchRequest) {
        let count = samplesInCurrentFetch
        Task { @MainActor in
            self.delegate?.lightReaderDidCompleteFetch(sampleCount: count)
        }
    }

    func sensorReader(
        _ reader: SRSensorReader,
        fetching fetchRequest: SRFetchRequest,
        failedWithError error: Error
    ) {
        Task { @MainActor in
            self.delegate?.lightReaderDidFail(error.localizedDescription)
        }
    }
}
