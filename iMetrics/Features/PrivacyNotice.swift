import SwiftUI

struct PrivacyNotice: View {
    var body: some View {
        List {
            Section("Your information") {
                Text("iMetrics has no account, ads or tracking. It does not send inspection data to the developer.")
            }
            if UIDevice.current.userInterfaceIdiom == .pad {
                Section("Viewing PDFs") {
                    Text("iMetrics opens the PDFs you select in Files. It keeps the open list in memory and does not upload the PDFs or save copies. Close PDF removes the document from the viewer. Your file provider manages the original.")
                }
            } else {
                Section("Manual buyer checklist") {
                    Text("Checklist answers stay in memory until you leave the checklist or close the app. Sharing sends a text copy to the destination you choose. Clearing answers does not remove those copies.")
                }
                #if DEBUG
                Section("What gets saved") {
                    Text("To resume and review an inspection, iMetrics saves your entries, consent, device model and software version, check outcomes, timestamps and touch grid coverage in protected app storage. Entries can include a price and inspection name.")
                    Text("Keep personal names, receipts, serial numbers, IMEIs and passwords out of your entries.")
                }
                Section("Optional checks") {
                    Text("Connectivity checks observe the current network route. If a test server is configured, you can request a separate internet check. The displayed server receives your IP address. No inspection data is attached.")
                    Text("The microphone check holds up to four seconds of audio in memory for playback. Leaving the check discards the recording. Only the response and time are retained.")
                    Text("Camera checks use temporary photos of objects. Photos are discarded after review. Only your answer and the time of the check are recorded.")
                    Text("Motion and device status previews do not save readings to your report. iOS handles authentication. iMetrics receives the result and never receives a face image, fingerprint or passcode from authentication.")
                    Text("Skip any check or stop the inspection. You can review app permissions in iPhone Settings.")
                }
                Section("Retention and deletion") {
                    Text("Inspections stay until you delete them. Use Home for the current inspection, Reports for an archive, or Settings → Delete all inspections.")
                    Text("Device backups may include app data. Copies you save to Files can sync through your chosen provider. Deleting an inspection does not erase existing backups or exported PDFs.")
                }
                Section("External websites") {
                    Text("Opening an external link connects you to that site. Its privacy policy applies to information you enter there. iMetrics does not attach inspection details to those links.")
                }
                #else
                Section("Device access") {
                    Text("The manual checklist does not access sensors, verify ownership or run automated diagnostics.")
                }
                #endif
            }
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}
