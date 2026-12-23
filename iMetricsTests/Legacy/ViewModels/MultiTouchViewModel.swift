import SwiftUI
import Combine

class MultiTouchViewModel: ObservableObject {
    @Published var touchPoints: [TouchPoint] = []
    @Published var showSuccessMessage = false

    private var successTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init() {
        // Observe changes to the touchPoints array
        $touchPoints
            .sink { [weak self] points in
                self?.handleTouchPointsChange(points)
            }
            .store(in: &cancellables)
    }

    private func handleTouchPointsChange(_ points: [TouchPoint]) {
        // Check if the pass condition is met (3 or more fingers)
        if points.count >= 3 {
            // If the timer isn't already running, start it
            if successTimer == nil {
                successTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: false) { [weak self] _ in
                    withAnimation {
                        self?.showSuccessMessage = true
                    }
                }
            }
        } else {
            // If the condition is no longer met, invalidate the timer and hide the message
            successTimer?.invalidate()
            successTimer = nil
            if showSuccessMessage {
                withAnimation {
                    showSuccessMessage = false
                }
            }
        }
    }
    
    deinit {
        successTimer?.invalidate()
    }
}
