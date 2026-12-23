import SwiftUI

@main
struct iMetricsApp: App {
    var body: some Scene {
        WindowGroup {
            if UIDevice.current.userInterfaceIdiom == .pad {
                ReportViewer()
            } else {
                #if DEBUG
                if UIDevice.current.userInterfaceIdiom == .phone {
                    PilotEntry()
                        #if targetEnvironment(simulator)
                        .preferredColorScheme(ProcessInfo.processInfo.environment["IMETRICS_DARK_TEST"] == "1" ? .dark : nil)
                        #endif
                } else {
                    ContentUnavailableView("No reports", systemImage: "doc.text", description: Text("Inspections require an iPhone."))
                }
                #else
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Theme.margin) {
                            #if targetEnvironment(simulator)
                            Label("Development only · Simulator", systemImage: "hammer")
                                .font(.subheadline)
                            #endif
                            InstrumentHero(art: .phone, eyebrow: "Device inspection", title: "Inspect this iPhone",
                                           detail: "Review a used phone before you pay.")
                            InstrumentRow(title: "Inspections unavailable", symbol: "pause.circle",
                                          detail: "Checks are awaiting validation. No tests have run and no report has been created.", color: .orange)
                                .panel()
                            Text("Before you begin").font(.title3.bold())
                            VStack(spacing: 12) {
                                InstrumentRow(title: "Get the owner’s permission", symbol: "person.badge.key",
                                              detail: "Only the owner should enter their credentials.")
                                Divider()
                                InstrumentRow(title: "Check for damage", symbol: "exclamationmark.triangle",
                                              detail: "If the phone is swollen or unusually hot, stop testing and charging. Seek service.", color: .red)
                            }.panel()
                            NavigationLink("Privacy") { PrivacyNotice() }.frame(minHeight: 44)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(Theme.margin)
                    }
                    .background(Theme.background)
                    .navigationTitle("iMetrics")
                }
                .tint(Theme.accent)
                #endif
            }
        }
    }
}
