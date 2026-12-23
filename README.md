# iMetrics

Native, local-first iPhone pre-purchase inspection app in development. **No validated hardware diagnostics or buyer reports are enabled.**

Open `iMetrics.xcodeproj`, choose the iMetrics scheme and an iOS 17+ destination. Use Product → Test for XCTest. Review signing before installing on an authorized phone.

- Debug on iPhone includes a [development inspection pilot](M1-Pilot.md). Home offers Quick and Full plans. Inspect includes consent, device details, safety preflight, up to 26 guided checks depending on model and plan, six display colors, touch capture, pause, retry and resume. Archive from Home to browse, search and review partial snapshots in Reports. PDF previews are marked development-only. Touch coverage always remains unverified. Simulator input is for UI development only.
- After owner permission and safety preflight, **Device checks** shows eight tiles. Guided checks, Camera, Motion sensors, Biometric check, Display colors, Battery & device, Touch and Mic & speaker have separate entry points. The larger catalog includes planned items. A tile does not imply a verified hardware result.
- In Debug on a physical phone, choose **Camera** to compare near and far rear photos or review a front photo. Choose **Mic & speaker** to record a short phrase and listen back. Only buyer responses and timing enter the inspection. Both tools discard media on exit.
- Choose **Start guided checks** to see one question at a time. Pause at any point. Home shows the next question after a restart. Use **Guided checks → Skipped** to revisit a skip. Response counts include skips and are separate from evaluated hardware coverage.
- Replay the first-run tour from Settings → Welcome tour. After safety preflight, use Motion sensors for a five-second reading or Read device status for a battery, thermal and haptic capability snapshot. These development tools require physical hardware and never mark a check passed.
- Biometric check lets the owner check Face ID or Touch ID availability and explicitly start a biometric-only challenge. The result stays in the preview and cannot confirm ownership or buyer enrollment.
- Release keeps inspections unavailable pending validation. iPad opens read-only PDFs from Files and has no diagnostic entry point.
- On a physical iPhone in Debug, open Preview development PDF and review the copy before saving to Files with permission. The PDF omits the private name, asking price and buyer-entered device details. The document remains unsigned and development-only. Simulator previews cannot be exported through this flow.
- On iPad, use Open PDF (⌘O) and Close PDF (⌘W). The viewer keeps up to five documents open in memory and accepts unlocked PDFs up to 10 MB and 100 pages. The original stays in Files.
- App icons use the four-bar mark from BrandHeader. Regenerate all appearances on macOS with `swift Tools/RenderIcons.swift`.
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

| First question | Saved response and next question |
|---|---|
| ![Walkthrough](Docs/Preview/Walkthrough.png) | ![Progress](Docs/Preview/Progress.png) |

Captured on iPhone 17e Simulator. The safety stop is a user-reported concern in a UI test. No hardware was evaluated.

See the [App Review checklist](AppReview.md) for privacy, device testing and submission blockers.
