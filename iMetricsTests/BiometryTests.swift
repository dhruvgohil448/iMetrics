#if DEBUG
import XCTest
import LocalAuthentication
@testable import iMetrics

final class BiometryTests: XCTestCase {
    func testBiometricErrorsStayDistinct() {
        let cases: [(LAError.Code, BiometryState)] = [
            (.biometryNotAvailable, .unavailable), (.biometryLockout, .locked),
            (.biometryNotEnrolled, .notEnrolled), (.authenticationFailed, .noMatch),
            (.appCancel, .cancelled), (.systemCancel, .cancelled), (.userCancel, .cancelled),
            (.userFallback, .cancelled), (.passcodeNotSet, .noPasscode)
        ]
        for (code, expected) in cases {
            XCTAssertEqual(BiometryState.failure(NSError(domain: LAError.errorDomain, code: code.rawValue)), expected)
        }
        XCTAssertEqual(BiometryState.failure(nil), .unknown(nil))
        XCTAssertEqual(BiometryState.failure(NSError(domain: "other", code: -1)), .unknown(nil))
    }

    #if targetEnvironment(simulator)
    @MainActor func testSimulatorCannotAuthenticate() async {
        let reader = BiometryReader()
        reader.check()
        reader.authenticate()
        XCTAssertEqual(reader.state, .simulator)
    }
    #endif
}
#endif
