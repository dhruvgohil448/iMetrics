
import Foundation
import AVFoundation
import Combine

class VolumeManager: ObservableObject {
    @Published var currentVolume: Float = 0.0
    @Published var didPressUp: Bool = false
    @Published var didPressDown: Bool = false

    private var initialVolume: Float = 0.0
    private var previousVolume: Float = 0.0
    private let audioSession = AVAudioSession.sharedInstance()
    private var cancellables = Set<AnyCancellable>()

    func startObserving() {
        do {
            try audioSession.setActive(true)
        } catch {
            print("Error activating audio session: \(error.localizedDescription)")
        }

        initialVolume = audioSession.outputVolume
        previousVolume = initialVolume
        currentVolume = initialVolume

        // Observe the outputVolume property using KVO
        audioSession.publisher(for: \.outputVolume)
            .sink { [weak self] newVolume in
                self?.volumeDidChange(to: newVolume)
            }
            .store(in: &cancellables)
    }

    func stopObserving() {
        // Restore initial volume
        // Note: Setting volume programmatically is not possible on iOS.
        // This is a limitation of the platform. We can only observe.
        cancellables.forEach { $0.cancel() }
        do {
            try audioSession.setActive(false)
        } catch {
            print("Error deactivating audio session: \(error.localizedDescription)")
        }
    }

    private func volumeDidChange(to newVolume: Float) {
        if newVolume > previousVolume {
            didPressUp = true
        }
        if newVolume < previousVolume {
            didPressDown = true
        }
        
        previousVolume = newVolume
        currentVolume = newVolume
    }
}
