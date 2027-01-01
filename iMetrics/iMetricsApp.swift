import SwiftUI

@main
struct iMetricsApp: App {
    #if !DEBUG
    @StateObject private var premium = PremiumAccess()
    #endif
    var body: some Scene {
        WindowGroup {
            if UIDevice.current.userInterfaceIdiom == .pad {
                ReportViewer()
            } else {
                #if DEBUG
                if UIDevice.current.userInterfaceIdiom == .phone {
                    PilotView()
                        #if targetEnvironment(simulator)
                        .preferredColorScheme(ProcessInfo.processInfo.environment["IMETRICS_DARK_TEST"] == "1" ? .dark : nil)
                        #endif
                } else {
                    ContentUnavailableView("No reports", systemImage: "doc.text", description: Text("Inspections require an iPhone."))
                }
                #else
                NavigationStack { BuyerChecklistView(access: premium) }
                    .task { await premium.observe() }
                #endif
            }
        }
    }
}
