# iMetrics

Native, local-first iPhone pre-purchase inspection app in development. **No validated hardware diagnostics or buyer reports are enabled.**

Open `iMetrics.xcodeproj`, choose the iMetrics scheme and an iOS 17+ destination. Use Product → Test for XCTest. Review signing before installing on an authorized phone.

- Debug on iPhone includes a [development inspection pilot](M1-Pilot.md). Home offers Quick and Full plans. Inspect includes consent, device details, safety preflight, up to 26 guided checks depending on model and plan, six display colors, touch capture, pause, retry and resume. Archive from Home to browse, search and review partial snapshots in Reports. PDF previews are marked development-only. Touch coverage always remains unverified. Simulator input is for UI development only.
- Replay the first-run tour from Settings → Welcome tour. After safety preflight, use Motion sensors for a five-second reading or Read device status for a battery, thermal and haptic capability snapshot. These development tools require physical hardware and never mark a check passed.
- Release keeps inspections unavailable pending validation. iPad has no diagnostic entry point.
- The earlier SwiftUI experiments live under `iMetricsTests/Legacy` outside the app target.

Read the [SRS](iMetrics_Software_Requirements_Specification.md) and [initial repository audit](M0-Audit.md) for requirements and the baseline.

## Interface preview

The development pilot uses original line illustrations and a pastel layout inspired by [Bogdan Nikitin’s mobile design for Nixtio](https://dribbble.com/shots/24175254-Mental-Health-Mobile-App). The dots show evaluated checks in the selected scope. A filled dot can represent a warning, failure or pass.

| Welcome | Safety details after scrolling |
|---|---|
| ![First launch](Docs/Preview/Welcome.png) | ![Final controls above dock](Docs/Preview/StopScrolled.png) |

| Home | Permission | Safety | Stopped | Dark mode |
|---|---|---|---|---|
| ![Home](Docs/Preview/Home.png) | ![Permission](Docs/Preview/Setup.png) | ![Preflight](Docs/Preview/Safety.png) | ![Safety stop](Docs/Preview/Stop.png) | ![Dark mode](Docs/Preview/DarkStop.png) |

| Compare models | Device details | Inspection | Guided checks |
|---|---|---|---|
| ![Profile](Docs/Preview/DeviceProfile.png) | ![Device](Docs/Preview/Device.png) | ![Overview](Docs/Preview/Overview.png) | ![Guides](Docs/Preview/Guides.png) |

Captured on iPhone 17e Simulator. The safety stop is a user-reported concern in a UI test. No hardware was evaluated.
