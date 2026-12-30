#if DEBUG
import AVFoundation
import UIKit

// One session per shot. All session mutations run in order off the UI thread.
final class CameraCapture: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    enum Event { case ready, photo(UIImage), failed }
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "iMetrics.camera")
    private let output = AVCapturePhotoOutput()
    private var callback: (@Sendable (Event) -> Void)?

    private static func device(for step: CameraStep) -> AVCaptureDevice? {
        let type: AVCaptureDevice.DeviceType = switch step {
        case .ultraWide: .builtInUltraWideCamera
        case .telephoto: .builtInTelephotoCamera
        default: .builtInWideAngleCamera
        }
        return AVCaptureDevice.default(type, for: .video, position: step == .front ? .front : .back)
    }

    static func choices(scope: Scope) -> [CameraStep] {
        CameraStep.choices(scope: scope, ultraWide: device(for: .ultraWide) != nil,
                           telephoto: scope == .full && device(for: .telephoto) != nil)
    }

    func start(step: CameraStep, callback: @escaping @Sendable (Event) -> Void) {
        queue.async { [self] in
            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
                  let camera = Self.device(for: step),
                  let input = try? AVCaptureDeviceInput(device: camera),
                  session.canAddInput(input) else { callback(.failed); return }
            session.addInput(input)
            guard session.canAddOutput(output) else { callback(.failed); return }
            session.addOutput(output)
            self.callback = callback
            session.startRunning()
            callback(session.isRunning ? .ready : .failed)
        }
    }

    func capture() {
        queue.async { [self] in
            guard session.isRunning, !session.isInterrupted else { callback?(.failed); return }
            let settings = AVCapturePhotoSettings()
            settings.flashMode = .off
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    func stop() {
        queue.async { [self] in
            callback = nil
            if session.isRunning { session.stopRunning() }
            for input in session.inputs { session.removeInput(input) }
            for output in session.outputs { session.removeOutput(output) }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let bytes = photo.fileDataRepresentation(), !bytes.isEmpty,
              let image = UIImage(data: bytes), image.size.width > 0, image.size.height > 0 else {
            queue.async { self.callback?(.failed) }
            return
        }
        queue.async { self.callback?(.photo(image)) }
    }
}
#endif
