import AVFoundation
import ImageIO
import PhotosUI
import UniformTypeIdentifiers
import UIKit

@MainActor
final class ChatMediaPicker: NSObject {
    nonisolated private static let byteLimit = 4 * 1024 * 1024
    private weak var controller: TopicsChatViewController?
    private var videoPicker = false
    private var recordingRequest: UUID?
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var recordingTimer: Timer?
    private var priorAudio: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?

    var hasActiveRecording: Bool { recorder != nil }

    init(controller: TopicsChatViewController) {
        self.controller = controller
    }

    func pick(_ kind: String) {
        guard let controller, controller.presentedViewController == nil else { return }
        switch kind {
        case "documents":
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.pdf, .plainText], asCopy: true)
            picker.delegate = self
            controller.present(picker, animated: true)
        case "photos", "video":
            videoPicker = kind == "video"
            var configuration = PHPickerConfiguration()
            configuration.filter = videoPicker ? .videos : .images
            configuration.selectionLimit = 1
            configuration.preferredAssetRepresentationMode = .current
            let picker = PHPickerViewController(configuration: configuration)
            picker.delegate = self
            controller.present(picker, animated: true)
        case "screen":
            consentToSnapshot(in: controller)
        case "voice":
            startRecording()
        default:
            break
        }
    }

    private func report(_ message: String) { controller?.showNotice(message) }

    private func complete(_ assets: [[String: String]], kind: String) {
        guard controller?.features[kind] == true else {
            report("This attachment is unavailable for this app.")
            return
        }
        controller?.attach(assets)
    }

    nonisolated private static func asset(kind: String, name: String, mime: String, data: Data) -> [String: String] {
        ["kind": kind, "name": String(name.prefix(120)), "mime": mime, "data": data.base64EncodedString()]
    }

    nonisolated private static func limitedFile(_ url: URL, max: Int = 4 * 1024 * 1024) throws -> Data {
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0, size <= max else {
            throw AttachmentError.invalidSize
        }
        let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
        guard !bytes.isEmpty, bytes.count <= max else { throw AttachmentError.invalidSize }
        return bytes
    }

    private enum AttachmentError: Error { case invalidSize, unreadable }

    private func consentToSnapshot(in controller: TopicsChatViewController) {
        let prompt = UIAlertController(
            title: "Share a screen snapshot?",
            message: "A still image will be attached to your next message. Check the screen for anything private before attaching it.",
            preferredStyle: .alert
        )
        prompt.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        prompt.addAction(UIAlertAction(title: "Attach snapshot", style: .default) { [weak self, weak controller] _ in
            guard let self, let controller else { return }
            if let provider = controller.screenSnapshotProvider {
                provider { [weak self] image in self?.attachSnapshot(image) }
                return
            }
            controller.web.takeSnapshot(with: nil) { [weak self] image, _ in self?.attachSnapshot(image) }
        })
        controller.present(prompt, animated: true)
    }

    private func attachSnapshot(_ image: UIImage?) {
        guard let image, let bytes = image.jpegData(compressionQuality: 0.75), bytes.count <= Self.byteLimit else {
            report("The screen snapshot could not be attached.")
            return
        }
        complete([Self.asset(kind: "screen", name: "Screen snapshot.jpg", mime: "image/jpeg", data: bytes)], kind: "screen")
    }

    func startRecording() {
        guard recordingRequest == nil, !hasActiveRecording, controller?.canRecordVoice == true else { return }
        let request = UUID()
        recordingRequest = request
        Task { [weak self] in await self?.record(request) }
    }

    private func record(_ request: UUID) async {
        guard Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil else {
            recordingRequest = nil
            report("The host app needs a microphone usage description to record.")
            return
        }
        let permission: Bool
        if #available(iOS 17.0, *) {
            permission = await AVAudioApplication.requestRecordPermission()
        } else {
            permission = await withCheckedContinuation { result in
                AVAudioSession.sharedInstance().requestRecordPermission { result.resume(returning: $0) }
            }
        }
        guard recordingRequest == request else { return }
        recordingRequest = nil
        guard permission else {
            report("Allow this app to use the microphone in Settings to record.")
            return
        }
        guard let controller, controller.canRecordVoice, controller.view.window != nil,
              controller.presentedViewController == nil else { return }

        let session = AVAudioSession.sharedInstance()
        priorAudio = (session.category, session.mode, session.categoryOptions)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        recordingURL = url
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers])
            try session.setActive(true)
            let recording = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 22050,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 32000,
            ])
            guard recording.record(forDuration: 60) else { throw AttachmentError.unreadable }
            recorder = recording
        } catch {
            cancelRecording()
            report("The microphone could not start recording.")
            return
        }
        controller.updateRecording(elapsed: 0)
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateRecording() }
        }
    }

    private func updateRecording() {
        guard let recorder else { return }
        if recorder.isRecording {
            controller?.updateRecording(elapsed: recorder.currentTime)
        } else {
            finishRecording(send: false)
        }
    }

    func finishRecording(send: Bool) {
        guard hasActiveRecording else { return }
        let url = recordingURL
        recorder?.stop()
        let bytes = url.flatMap { try? Self.limitedFile($0) }
        cancelRecording()
        guard let bytes, bytes.count > 400 else {
            report("No audio was recorded. Try a longer voice note.")
            return
        }
        let voice = Self.asset(kind: "voice", name: "Voice note.m4a", mime: "audio/mp4", data: bytes)
        if send { controller?.sendVoice(voice) }
        else { complete([voice], kind: "voice") }
    }

    func cancelRecording() {
        recordingRequest = nil
        recordingTimer?.invalidate()
        recordingTimer = nil
        recorder?.stop()
        recorder = nil
        if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
        recordingURL = nil
        if let priorAudio {
            let session = AVAudioSession.sharedInstance()
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            try? session.setCategory(priorAudio.0, mode: priorAudio.1, options: priorAudio.2)
            self.priorAudio = nil
        }
        controller?.updateRecording(elapsed: nil)
    }

    private func videoFrames(from url: URL) async {
        defer { try? FileManager.default.removeItem(at: url) }
        let video = AVURLAsset(url: url)
        do {
            let duration = try await video.load(.duration).seconds
            guard duration.isFinite, duration > 0, duration <= 45 else {
                report("Choose a video clip no longer than 45 seconds.")
                return
            }
            let generator = AVAssetImageGenerator(asset: video)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 1280, height: 1280)
            var frames = [[String: String]]()
            var total = 0
            let fractions = [0.15, 0.50, 0.85]
            for (index, fraction) in fractions.enumerated() {
                let frame = try await generator.image(at: CMTime(seconds: duration * fraction, preferredTimescale: 600))
                if let bytes = UIImage(cgImage: frame.image).jpegData(compressionQuality: 0.78) {
                    total += bytes.count
                    guard total <= Self.byteLimit else { throw AttachmentError.invalidSize }
                    frames.append(Self.asset(kind: "video", name: "Video frame \(index + 1).jpg", mime: "image/jpeg", data: bytes))
                }
            }
            guard !frames.isEmpty else { throw AttachmentError.unreadable }
            complete(frames, kind: "video")
        } catch {
            report("The video frames could not be attached.")
        }
    }
}

extension ChatMediaPicker: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let scope = url.startAccessingSecurityScopedResource()
        defer { if scope { url.stopAccessingSecurityScopedResource() } }
        let type = UTType(filenameExtension: url.pathExtension)
        let mime = type?.conforms(to: .pdf) == true ? "application/pdf" : "text/plain"
        do {
            let bytes = try Self.limitedFile(url)
            complete([Self.asset(kind: "documents", name: url.lastPathComponent, mime: mime, data: bytes)], kind: "documents")
        } catch {
            report("Choose a readable PDF or text file of 4 MB or less.")
        }
    }
}

extension ChatMediaPicker: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        let isVideo = videoPicker
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider else { return }
        if isVideo {
            provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { [weak self] source, _ in
                guard let source,
                      let size = try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                      size <= 100 * 1024 * 1024 else {
                    Task { @MainActor in self?.report("Choose a video file of 100 MB or less.") }
                    return
                }
                let temporary = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
                do {
                    try FileManager.default.copyItem(at: source, to: temporary)
                    Task { @MainActor in await self?.videoFrames(from: temporary) }
                } catch {
                    Task { @MainActor in self?.report("The video could not be opened.") }
                }
            }
        } else {
            provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] url, _ in
                guard let url, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 1840,
                      ] as CFDictionary),
                      let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.8), data.count <= Self.byteLimit else {
                    Task { @MainActor in self?.report("The photo could not be attached.") }
                    return
                }
                let name = url.deletingPathExtension().lastPathComponent + ".jpg"
                let asset = Self.asset(kind: "photos", name: name, mime: "image/jpeg", data: data)
                Task { @MainActor in self?.complete([asset], kind: "photos") }
            }
        }
    }
}
