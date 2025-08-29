
import Foundation

// MARK: - Data Models
enum TestStatus: String {
    case notRun = "Not Run"
    case passed = "✅"
    case failed = "❌"
}

struct TestFeature: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let iconName: String
    let description: String
    var status: TestStatus = .notRun

    // Conformance to Hashable
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: TestFeature, rhs: TestFeature) -> Bool {
        lhs.id == rhs.id
    }
}
