import AVFoundation
import Foundation
import Observation

@Observable
@MainActor
final class AudioRecorderService: NSObject, AVAudioRecorderDelegate {
    var isRecording: Bool = false
    var elapsedTime: TimeInterval = 0
    var audioLevel: Float = 0
    var permissionDenied: Bool = false

    private var isStarting: Bool = false
    private var recorder: AVAudioRecorder?
    private var activeTempURL: URL?
    private var meterTimer: Timer?
    private var startedAt: Date?

    func refreshPermissionStatus() {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        permissionDenied = (status == .denied || status == .restricted)
    }

    func startRecording() async -> Bool {
        guard !isRecording && !isStarting else { return false }
        isStarting = true
        defer { isStarting = false }

        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            permissionDenied = false
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            permissionDenied = !granted
            guard granted else { return false }
        case .denied, .restricted:
            permissionDenied = true
            return false
        @unknown default:
            permissionDenied = true
            return false
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mifel_rec_\(UUID().uuidString.lowercased()).m4a")

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
            AVEncoderBitRateKey: 64_000
        ]

        do {
            let rec = try AVAudioRecorder(url: tempURL, settings: settings)
            rec.delegate = self
            rec.isMeteringEnabled = true
            guard rec.record() else {
                try? FileManager.default.removeItem(at: tempURL)
                return false
            }
            recorder = rec
            activeTempURL = tempURL
            startedAt = Date()
            elapsedTime = 0
            audioLevel = 0
            isRecording = true

            meterTimer?.invalidate()
            meterTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 15.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.sampleMeter()
                }
            }
            return true
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            return false
        }
    }

    func stopRecording() -> (url: URL, duration: TimeInterval)? {
        guard isRecording, let rec = recorder, let url = activeTempURL else { return nil }
        let finalDuration = max(rec.currentTime, elapsedTime)
        meterTimer?.invalidate()
        meterTimer = nil
        rec.delegate = nil
        rec.stop()
        recorder = nil
        activeTempURL = nil
        startedAt = nil
        isRecording = false
        audioLevel = 0
        elapsedTime = 0
        return (url, finalDuration)
    }

    func cancelRecording() {
        meterTimer?.invalidate()
        meterTimer = nil
        recorder?.delegate = nil
        recorder?.stop()
        recorder = nil
        if let url = activeTempURL {
            try? FileManager.default.removeItem(at: url)
        }
        activeTempURL = nil
        startedAt = nil
        isRecording = false
        audioLevel = 0
        elapsedTime = 0
    }

    private func sampleMeter() {
        guard let rec = recorder else {
            cancelRecording()
            return
        }
        guard rec.isRecording else {
            cancelRecording()
            return
        }
        rec.updateMeters()
        let power = rec.averagePower(forChannel: 0)
        let normalized = max(0, min(1, (power + 52) / 52))
        audioLevel = normalized
        if let start = startedAt {
            elapsedTime = Date().timeIntervalSince(start)
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === recorder else { return }
            self.cancelRecording()
        }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === recorder else { return }
            if !flag {
                self.cancelRecording()
            }
        }
    }
}
