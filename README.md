# iMetrics

Native, local-first iPhone pre-purchase inspection app in development. **No validated hardware diagnostics or buyer reports are enabled.**

Open `iMetrics.xcodeproj`, choose the iMetrics scheme and an iOS 17+ destination. Use Product → Test for XCTest. Review signing before installing on an authorized phone.

- Debug on iPhone includes a [development inspection pilot](M1-Pilot.md). Home offers Quick and Full plans. Inspect includes consent, safety preflight, DS-06 touch capture, pause, retry and resume. Archive from Home to browse, search and review partial snapshots in Reports. PDF previews are marked development-only. Touch coverage always remains unverified. Simulator input is for UI development only.
- Release keeps inspections unavailable pending validation. iPad has no diagnostic entry point.
- The earlier SwiftUI experiments live under `iMetricsTests/Legacy` outside the app target.

Read the [SRS](iMetrics_Software_Requirements_Specification.md) and [initial repository audit](M0-Audit.md) for requirements and the baseline.
