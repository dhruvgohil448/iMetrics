//
//  MicrophoneTestView.swift
//  iMetrics
//
//  Created by Cascade on 10/23/25.
//

import SwiftUI

struct MicrophoneTestView: View {
    @StateObject private var viewModel = MicrophoneTestViewModel()
    @Binding var isPresented: Bool
    @State private var showResultAlert = false

    var body: some View {
        VStack(spacing: 20) {
            Text("Microphone Test")
                .font(.largeTitle)
                .fontWeight(.bold)

            Spacer()

            VStack(spacing: 15) {
                Text("Please read the following sentence aloud:")
                    .font(.headline)

                Text(viewModel.testSentence)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.blue)
                    .multilineTextAlignment(.center)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(10)
            }
            .padding(.horizontal)

            if !viewModel.transcribedText.isEmpty {
                VStack {
                    Text("What we heard:")
                        .font(.headline)
                    Text(viewModel.transcribedText)
                        .font(.body)
                        .foregroundColor(.secondary)
                }
            }

            Text(viewModel.statusMessage)
                .font(.footnote)
                .foregroundColor(statusColor())
                .padding()

            Spacer()

            HStack(spacing: 20) {
                if viewModel.testResult == .pending && !viewModel.isTesting {
                    // Show Start Test button only before the test has run
                    Button(action: {
                        viewModel.startTest()
                    }) {
                        Text("Start Test")
                            .fontWeight(.bold)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    .disabled(!viewModel.hasPermission)
                }

                if viewModel.isTesting {
                    // Show Stop Test button only during the test
                    Button(action: {
                        viewModel.stopTest()
                    }) {
                        Text("Stop Test")
                            .fontWeight(.bold)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                }

                if viewModel.testResult == .failure {
                    // Show Retry button after the test is complete
                    Button(action: {
                        viewModel.resetTest()
                    }) {
                        Image(systemName: "arrow.counterclockwise")
                            .fontWeight(.bold)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                }
            }
            .padding(.horizontal)
        }
        .padding()
        .onAppear {
            // The view model already requests permissions on init.
        }
        .onChange(of: viewModel.testResult) { _, result in
            if result == .success {
                showResultAlert = true
            }
        }
        .alert("Test Passed", isPresented: $showResultAlert) {
            Button("OK", role: .cancel) {
                isPresented = false
            }
        } message: {
            Text("The microphone is working correctly.")
        }
    }

    private func statusColor() -> Color {
        switch viewModel.testResult {
        case .pending:
            return .primary
        case .success:
            return .green
        case .failure:
            return .red
        }
    }
}

struct MicrophoneTestView_Previews: PreviewProvider {
    static var previews: some View {
        MicrophoneTestView(isPresented: .constant(true))
    }
}
