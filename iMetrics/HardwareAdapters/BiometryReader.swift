#if DEBUG
import LocalAuthentication
import Combine

enum BiometryState: Equatable {
    case idle, simulator, ready, evaluating, authenticated
    case unavailable, notEnrolled, locked, cancelled, noMatch, noPasscode, unknown(Int?)

    static func failure(_ error: NSError?) -> Self {
        guard let error, error.domain == LAError.errorDomain else { return .unknown(nil) }
        switch LAError.Code(rawValue: error.code) {
        case .biometryNotAvailable: return .unavailable
        case .biometryNotEnrolled: return .notEnrolled
        case .biometryLockout: return .locked
        case .userCancel, .systemCancel, .appCancel, .userFallback: return .cancelled
        case .authenticationFailed: return .noMatch
        case .passcodeNotSet: return .noPasscode
        default: return .unknown(error.code)
        }
    }

    var message: String {
        switch self {
        case .idle: return "Check availability before asking the owner to authenticate."
        case .simulator: return "Biometric checks require a physical iPhone."
        case .ready: return "Available. The owner can now try authentication."
        case .evaluating: return "Waiting for the owner to respond…"
        case .authenticated: return "iOS accepted an enrolled biometric for this attempt."
        case .unavailable: return "Biometrics unavailable. Ask the owner to review Settings."
        case .notEnrolled: return "No biometric enrolled. Authentication remains unverified."
        case .locked: return "Biometrics locked. Return the phone to its owner before retrying."
        case .cancelled: return "Authentication cancelled. No result recorded."
        case .noMatch: return "Authentication didn’t match. Confirm with the owner before retrying."
        case .noPasscode: return "A device passcode is required. Only the owner should set one."
        case .unknown(let code): return "Unable to verify biometrics." + (code.map { " iOS error \($0)." } ?? "")
        }
    }
}

@MainActor
final class BiometryReader: ObservableObject {
    @Published private(set) var state: BiometryState = .idle
    @Published private(set) var method = "Biometrics"
    private var current: LAContext?
    private var request: UUID?

    func check() {
        cancel()
        #if targetEnvironment(simulator)
        state = .simulator
        #else
        let context = LAContext()
        defer { context.invalidate() }
        _ = prepare(context)
        #endif
    }

    private func prepare(_ context: LAContext) -> Bool {
        context.localizedFallbackTitle = ""
        context.touchIDAuthenticationAllowableReuseDuration = 0
        var error: NSError?
        let available = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID: method = "Face ID"
        case .touchID: method = "Touch ID"
        default: method = "Biometrics"
        }
        state = available ? .ready : .failure(error)
        return available
    }

    func authenticate() {
        #if !targetEnvironment(simulator)
        guard state == .ready, current == nil else { return }
        let context = LAContext()
        guard prepare(context) else { context.invalidate(); return }
        let id = UUID()
        request = id
        current = context
        state = .evaluating
        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                               localizedReason: "Check biometric authentication for this inspection.") { [weak self] accepted, error in
            let outcome: BiometryState = accepted && error == nil ? .authenticated : .failure(error as NSError?)
            Task { @MainActor in
                guard let self, self.request == id else { return }
                self.current?.invalidate()
                self.current = nil
                self.request = nil
                self.state = outcome
            }
        }
        #endif
    }

    func cancel() {
        request = nil
        current?.invalidate()
        current = nil
        if state == .evaluating || state == .ready { state = .cancelled }
    }
}
#endif
