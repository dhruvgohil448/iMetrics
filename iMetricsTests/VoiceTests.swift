#if DEBUG
import AVFoundation
import XCTest
@testable import iMetrics

final class VoiceTests: XCTestCase {
    func testBuiltInRouteOnly() {
        XCTAssertTrue(VoiceCapture.validRoute(inputs: [.builtInMic], outputs: [.builtInSpeaker]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [.headsetMic], outputs: [.builtInSpeaker]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [.builtInMic], outputs: [.headphones]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [.builtInMic], outputs: [.builtInSpeaker, .airPlay]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [], outputs: []))
    }

    func testFourSecondBuffer() throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let chunk = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000))
        chunk.frameLength = 8000
        let channel = try XCTUnwrap(chunk.floatChannelData?[0])
        func feed(_ samples: VoiceSamples, _ value: Float) {
            channel.update(repeating: value, count: 8000)
            samples.append(chunk)
        }
        let sound = try XCTUnwrap(VoiceSamples(rate: 8000))
        feed(sound, 0)
        feed(sound, 0.2)
        feed(sound, 0.3)
        XCTAssertNil(sound.review())
        feed(sound, 0)
        feed(sound, .nan)
        XCTAssertEqual(sound.review()?.frameLength, 32000)
        for level: Float in [0, 0.3, .nan] {
            let samples = try XCTUnwrap(VoiceSamples(rate: 8000))
            for _ in 0..<4 { feed(samples, level) }
            XCTAssertNil(samples.review())
        }
        XCTAssertNil(VoiceSamples(rate: 0))
    }
}
#endif
