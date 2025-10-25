//
//  MicrophoneTestViewModel.swift
//  iMetrics
//
//  Created by Cascade on 10/23/25.
//

import Foundation
import Speech
import AVKit
import Combine

class MicrophoneTestViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var testSentence: String = ""
    @Published var transcribedText: String = ""
    @Published var statusMessage: String = "Tap 'Start Test' to begin."
    @Published var isTesting: Bool = false
    @Published var testResult: TestResult = .pending
    @Published var hasPermission: Bool = false

    enum TestResult {
        case pending
        case success
        case failure
    }

    // MARK: - Private Properties
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var silenceTimer: Timer?

    private let sentences = [
        "I am testing the microphone.",
        "Hello this is a mic test.",
        "My voice should be clear and loud.",
        "This phone microphone is working.",
        "Testing the microphone now."
    ]

    init() {
        selectRandomSentence()
        requestPermissions()
    }

    // MARK: - Public Methods
    func startTest() {
        guard hasPermission else {
            statusMessage = "Permissions not granted. Please enable them in Settings."
            return
        }

        if audioEngine.isRunning {
            audioEngine.stop()
            recognitionRequest?.endAudio()
            isTesting = false
            statusMessage = "Test stopped."
            return
        }

        do {
            try startRecording()
            DispatchQueue.main.async {
                self.isTesting = true
                self.statusMessage = "Listening..."
                self.testResult = .pending
                self.transcribedText = ""
            }
        } catch {
            stopTest()
            statusMessage = "Error starting the test: \(error.localizedDescription)"
        }
    }

    func stopTest() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
            recognitionRequest?.endAudio()
        }
        isTesting = false
        statusMessage = "Processing..."
        // The recognition task will call the completion handler where we process the result.
    }

    func resetTest() {
        stopTest()
        selectRandomSentence()
        transcribedText = ""
        testResult = .pending
        statusMessage = "Tap 'Start Test' to begin."
    }

    // MARK: - Private Methods
    private func requestPermissions() {
        SFSpeechRecognizer.requestAuthorization { authStatus in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async {
                    self.hasPermission = (authStatus == .authorized && granted)
                    if !self.hasPermission {
                        self.statusMessage = "Microphone and Speech Recognition permissions are required."
                    }
                }
            }
        }
    }

    private func selectRandomSentence() {
        testSentence = sentences.randomElement() ?? "The quick brown fox jumps over the lazy dog."
    }

    private func startRecording() throws {
        recognitionTask?.cancel()
        self.recognitionTask = nil

        // Invalidate any existing timer
        silenceTimer?.invalidate()

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else {
            fatalError("Unable to create a SFSpeechAudioBufferRecognitionRequest object")
        }
        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        // Start a timer to detect initial silence
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { [weak self] _ in
            guard let self = self, self.isTesting, self.transcribedText.isEmpty else { return }
            self.handleSilence()
        }

        recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }

            // Reset the timer whenever speech is recognized
            self.silenceTimer?.invalidate()
            self.silenceTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { [weak self] _ in
                guard let self = self, self.isTesting else { return }
                // If the timer fires, stop the test as there's a pause in speech
                self.stopTest()
            }
            var isFinal = false

            if let result = result {
                DispatchQueue.main.async {
                    self.transcribedText = result.bestTranscription.formattedString
                }
                isFinal = result.isFinal
            }

            if error != nil || isFinal {
                self.audioEngine.stop()
                inputNode.removeTap(onBus: 0)

                self.recognitionRequest = nil
                self.recognitionTask = nil

                DispatchQueue.main.async {
                    self.isTesting = false
                    self.compareResults()
                }
            }
        }

        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { (buffer, when) in
            self.recognitionRequest?.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()
    }

    private func handleSilence() {
        if isTesting {
            stopTest()
            statusMessage = "No speech detected. Please try again."
            testResult = .failure
        }
    }

    private func compareResults() {
        let cleanTarget = testSentence.lowercased().trimmingCharacters(in: .punctuationCharacters)
        let cleanResult = transcribedText.lowercased().trimmingCharacters(in: .punctuationCharacters)

        let similarity = calculateSimilarity(of: cleanResult, with: cleanTarget)

        if similarity >= 0.9 {
            testResult = .success
            statusMessage = "✅ Microphone is working properly! (Similarity: \(String(format: "%.0f%%", similarity * 100)))"
        } else {
            testResult = .failure
            statusMessage = "⚠️ Couldn't recognize your voice correctly. Please try again. (Similarity: \(String(format: "%.0f%%", similarity * 100)))"
        }
    }

    private func calculateSimilarity(of string1: String, with string2: String) -> Double {
        let len1 = string1.count
        let len2 = string2.count
        guard len1 > 0, len2 > 0 else { return 0.0 }

        let maxLen = max(len1, len2)
        let distance = levenshteinDistance(from: string1, to: string2)

        return 1.0 - (Double(distance) / Double(maxLen))
    }

    private func levenshteinDistance(from s1: String, to s2: String) -> Int {
        let s1Arr = Array(s1)
        let s2Arr = Array(s2)
        var d = [[Int]](repeating: [Int](repeating: 0, count: s2Arr.count + 1), count: s1Arr.count + 1)

        for i in 0...s1Arr.count {
            d[i][0] = i
        }

        for j in 0...s2Arr.count {
            d[0][j] = j
        }

        for i in 1...s1Arr.count {
            for j in 1...s2Arr.count {
                let cost = s1Arr[i-1] == s2Arr[j-1] ? 0 : 1
                d[i][j] = min(d[i-1][j] + 1, d[i][j-1] + 1, d[i-1][j-1] + cost)
            }
        }

        return d[s1Arr.count][s2Arr.count]
    }
}
