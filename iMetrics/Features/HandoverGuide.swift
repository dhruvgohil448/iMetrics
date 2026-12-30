#if DEBUG
import SwiftUI

struct HandoverGuide: View {
    let session: Inspection
    @Environment(\.dismiss) private var dismiss
    @State private var preview: PilotPDF?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    InstrumentRow(title: "Keep a copy before any reset", symbol: "doc.on.doc",
                                  detail: "Erasing this phone removes the local inspection. Resolve concerns before payment. This guide cannot verify ownership or activation.",
                                  color: .orange).panel()
                    Text("With permission, save the report to storage the buyer controls. Open it on a different device and check the last page for the blank worksheet.")
                    Button {
                        preview = PilotPDF(session: session, at: Date())
                    } label: {
                        Label("Preview report and worksheet", systemImage: "doc.richtext")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.borderedProminent)
                    if session.simulator || PilotModel.device.simulator {
                        Text("Simulator previews cannot be exported.").font(.footnote)
                    }
                    steps("Before reset", Handover.before)
                    steps("After reset · separate record", Handover.after)
                    Text("Record these observations separately on the buyer’s copy. The report ID alone cannot identify this phone.")
                        .font(.footnote)
                }.pilotSheetContent()
            }
            .background(Theme.background)
            .navigationTitle("Handover guide").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close guide") { dismiss() } }
            .sheet(item: $preview) { DevelopmentPreview(pdf: $0) }
        }
    }

    private func steps(_ heading: String, _ steps: [Handover.Step]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(steps) { step in
                Divider()
                Text(step.title).font(.subheadline.bold())
                Text(step.instruction).font(.subheadline)
            }
        }.panel()
    }
}
#endif
