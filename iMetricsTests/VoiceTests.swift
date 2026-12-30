#if DEBUG
import AVFoundation
import XCTest
import SwiftUI
@testable import iMetrics

final class VoiceTests: XCTestCase {
    @MainActor
    func testMeterLayout() throws {
        for quiet in [true, false] {
            let levels = quiet ? Array(repeating: 0.0, count: 6) :
                Array(repeating: 0.04, count: 10) + [0.2, 0.6, 0.5, 0.45, 0.3, 0.1, 0.07, 0.32, 0.66, 0.44, 0.2]
            let preview = RecordingMeter(levels: levels, reduceMotion: !quiet)
                .frame(width: 310)
                .environment(\.dynamicTypeSize, quiet ? .large : .xxLarge)
                .padding()
            let renderer = ImageRenderer(content: preview)
            let image = try XCTUnwrap(renderer.uiImage)
            XCTAssertEqual(image.size.width, 342, accuracy: 1)
            let attachment = XCTAttachment(image: image)
            attachment.name = quiet ? "QuietMeter" : "SpeechMeter"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testMeterWaitsForCompleteWindowsAndIgnoresDC() throws {
        let samples = try XCTUnwrap(VoiceSamples(rate: 8000))
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let chunk = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 400))
        chunk.frameLength = 400
        let data = try XCTUnwrap(chunk.floatChannelData?[0])
        data.update(repeating: 0.2, count: 400)
        samples.append(chunk)
        XCTAssertTrue(samples.meterLevels(after: 0).isEmpty)
        samples.append(chunk)
        XCTAssertEqual(samples.meterLevels(after: 0), [0])
        XCTAssertTrue(samples.meterLevels(after: 1).isEmpty)
        data.update(repeating: .nan, count: 400)
        samples.append(chunk)
        samples.append(chunk)
        XCTAssertEqual(samples.meterLevels(after: 1), [0])
    }

    func testSpeakerPatternHasThreeBoundedPulses() throws {
        let buffer = try XCTUnwrap(VoiceCapture.speakerPattern())
        let channel = try XCTUnwrap(buffer.floatChannelData?[0])
        XCTAssertEqual(buffer.format.sampleRate, 48000)
        XCTAssertEqual(buffer.frameLength, 72000)
        for start in [0, 24000, 48000] {
            let pulse = UnsafeBufferPointer(start: channel + start, count: 12000)
            let gap = UnsafeBufferPointer(start: channel + start + 12000, count: 12000)
            XCTAssertTrue(pulse.contains { abs($0) > 0.15 })
            XCTAssertTrue(pulse.allSatisfy { abs($0) <= 0.2 })
            XCTAssertTrue(gap.allSatisfy { $0 == 0 })
        }
    }

    @MainActor
    func testAudioAnswersRequireMatchingCompletedPlayback() {
        let capture = VoiceCapture()
        for guide in [Guide.voice, Guide.speaker] {
            let other = guide.id == Guide.voice.id ? Guide.speaker.id : Guide.voice.id
            for answer in guide.answers {
                let skip = answer.outcome == .unverified(.skipped)
                XCTAssertEqual(PilotModel.permitsAudioAnswer(id: guide.id, answer: answer.label,
                                                             reviewedID: capture.reviewedID), skip)
                XCTAssertEqual(PilotModel.permitsAudioAnswer(id: guide.id, answer: answer.label,
                                                             reviewedID: other), skip)
                XCTAssertTrue(PilotModel.permitsAudioAnswer(id: guide.id, answer: answer.label,
                                                            reviewedID: guide.id))
            }
        }
        capture.stop()
        XCTAssertNil(capture.reviewedID)
        XCTAssertNil(capture.measurement)
        XCTAssertTrue(capture.levels.isEmpty)
        XCTAssertEqual(capture.playbackProgress, 0)
    }

    func testBuiltInRouteOnly() {
        XCTAssertTrue(VoiceCapture.validRoute(inputs: [.builtInMic], outputs: [.builtInSpeaker]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [.headsetMic], outputs: [.builtInSpeaker]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [.builtInMic], outputs: [.headphones]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [.builtInMic], outputs: [.builtInSpeaker, .airPlay]))
        XCTAssertFalse(VoiceCapture.validRoute(inputs: [], outputs: []))
    }

    private func review(_ signal: (Int) -> Float) throws -> Bool {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let input = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 32000))
        input.frameLength = 32000
        let data = try XCTUnwrap(input.floatChannelData?[0])
        for i in 0..<32000 { data[i] = signal(i) }
        let samples = try XCTUnwrap(VoiceSamples(rate: 8000))
        samples.append(input)
        return samples.review() != nil
    }

    func testRejectsNonSpeechArtifacts() throws {
        XCTAssertFalse(try review { $0 < 8000 ? 0 : 0.2 }, "DC offset")
        XCTAssertFalse(try review { $0 == 8900 || $0 == 15000 ? 0.7 : 0 }, "Two clicks")
        XCTAssertFalse(try review { $0 < 8000 ? 0 : ($0 % 2 == 0 ? 1 : -1) }, "Clipping")
    }

    func testPlaybackRequiresSustainedSignalAboveRoomNoise() throws {
        func tone(_ i: Int, _ amplitude: Float) -> Float {
            amplitude * sin(Float(i) * 2 * .pi * 250 / 8000)
        }
        XCTAssertFalse(try review { tone($0, $0 < 8000 ? 0.02 : 0.03) })
        XCTAssertTrue(try review { tone($0, $0 < 8000 ? 0.02 : 0.08) })
        XCTAssertFalse(try review { $0 == 31999 ? .nan : tone($0, $0 < 8000 ? 0 : 0.08) })
        XCTAssertFalse(try review { tone($0, $0 >= 8000 && $0 / 320 % 3 == 0 ? 0.08 : 0) })
    }

    func testChunkedCaptureAtCommonDeviceRates() throws {
        for rate in [44100, 48000] {
            let samples = try XCTUnwrap(VoiceSamples(rate: Double(rate)))
            let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 1))
            let chunk = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024))
            chunk.frameLength = 1024
            let data = try XCTUnwrap(chunk.floatChannelData?[0])
            for offset in stride(from: 0, to: 4 * rate, by: 1024) {
                for index in 0..<1024 {
                    let frame = offset + index
                    // Two distinct bursts, both crossing tap boundaries.
                    let active = (rate..<(2 * rate)).contains(frame) || (3 * rate..<(4 * rate)).contains(frame)
                    data[index] = active ? (frame % 40 < 20 ? 0.08 : -0.08) : 0
                }
                samples.append(chunk)
            }
            let result = try XCTUnwrap(samples.review())
            XCTAssertEqual(Int(result.buffer.frameLength), rate * 4)
            XCTAssertEqual(result.measurement.sampleRate, Double(rate))
            let levels = samples.meterLevels(after: 0)
            XCTAssertEqual(levels.count, 40)
            XCTAssertEqual(levels.prefix(10).reduce(0, +), 0)
            XCTAssertTrue(levels[10..<20].allSatisfy { $0 > 0 && $0 <= 1 })
            XCTAssertEqual(samples.meterLevels(after: 20), Array(levels.suffix(20)))
            XCTAssertTrue(samples.meterLevels(after: 40).isEmpty)
            XCTAssertEqual(result.measurement.activeMilliseconds, 2000)
            XCTAssertEqual(result.measurement.longestMilliseconds, 1000)
        }
    }

    func testFourSecondBuffer() throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let chunk = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000))
        chunk.frameLength = 8000
        let channel = try XCTUnwrap(chunk.floatChannelData?[0])
        func feed(_ samples: VoiceSamples, _ value: Float) {
            for i in 0..<8000 { channel[i] = i % 32 < 16 ? value : -value }
            samples.append(chunk)
        }
        let sound = try XCTUnwrap(VoiceSamples(rate: 8000))
        feed(sound, 0)
        feed(sound, 0.2)
        feed(sound, 0.3)
        XCTAssertNil(sound.review())
        feed(sound, 0)
        feed(sound, .nan)
        let review = try XCTUnwrap(sound.review())
        XCTAssertEqual(review.buffer.frameLength, 32000)
        XCTAssertEqual(review.measurement.sampleRate, 8000)
        XCTAssertEqual(review.measurement.activeMilliseconds, 2000)
        XCTAssertEqual(review.measurement.longestMilliseconds, 2000)
        for level: Float in [0, 0.3, .nan] {
            let samples = try XCTUnwrap(VoiceSamples(rate: 8000))
            for _ in 0..<4 { feed(samples, level) }
            XCTAssertNil(samples.review())
        }
        XCTAssertNil(VoiceSamples(rate: 0))
    }
}
#endif
