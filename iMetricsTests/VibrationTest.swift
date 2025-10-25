import XCTest
import CoreHaptics
@testable import iMetrics

class VibrationTest: XCTestCase {
    
    var hapticEngine: CHHapticEngine?
    var engineStartExpectation: XCTestExpectation?
    var hapticError: Error?
    
    override func setUpWithError() throws {
        // Check if device supports haptics
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            throw NSError(domain: "VibrationTest", code: -1, userInfo: [NSLocalizedDescriptionKey: "Device does not support haptics"])
        }
        
        // Create and configure the haptic engine
        engineStartExpectation = expectation(description: "Haptic engine started")
        
        do {
            hapticEngine = try CHHapticEngine()
            hapticEngine?.resetHandler = { [weak self] in
                do {
                    try self?.hapticEngine?.start()
                } catch {
                    self?.hapticError = error
                    self?.engineStartExpectation?.fulfill()
                }
            }
            
            hapticEngine?.stoppedHandler = { [weak self] reason in
                self?.hapticError = NSError(domain: "VibrationTest", code: -2, 
                                         userInfo: [NSLocalizedDescriptionKey: "Haptic engine stopped: \(reason.rawValue)"])
                self?.engineStartExpectation?.fulfill()
            }
            
            try hapticEngine?.start()
            engineStartExpectation?.fulfill()
        } catch {
            hapticError = error
            engineStartExpectation?.fulfill()
        }
    }
    
    func testVibration() throws {
        // Wait for the haptic engine to start
        waitForExpectations(timeout: 2.0) { error in
            if let error = error {
                XCTFail("Haptic engine setup timed out: \(error.localizedDescription)")
            }
        }
        
        // Check for any errors during setup
        if let error = hapticError {
            XCTFail("Haptic engine setup failed: \(error.localizedDescription)")
            return
        }
        
        // Create a haptic pattern
        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0)
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [intensity, sharpness],
            relativeTime: 0
        )
        
        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try hapticEngine?.makePlayer(with: pattern)
            
            // Create an expectation for the completion handler
            let playExpectation = expectation(description: "Haptic pattern played")
            
            // Play the haptic pattern
            try player?.start(atTime: 0) { error in
                if let error = error {
                    XCTFail("Failed to play haptic pattern: \(error.localizedDescription)")
                }
                playExpectation.fulfill()
            }
            
            // Wait for the haptic pattern to complete
            waitForExpectations(timeout: 1.0) { error in
                if let error = error {
                    XCTFail("Haptic pattern play timed out: \(error.localizedDescription)")
                }
            }
        } catch {
            XCTFail("Failed to create or play haptic pattern: \(error.localizedDescription)")
        }
    }
    
    override func tearDown() {
        hapticEngine?.stop(completionHandler: { error in
            if let error = error {
                print("Error stopping haptic engine: \(error.localizedDescription)")
            }
        })
        hapticEngine = nil
    }
}
