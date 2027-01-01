# iMetrics

Native, local-first iPhone pre-purchase inspection app in development. **Manual checklists are available. Hardware diagnostics remain in the validation build.**

Open `iMetrics.xcodeproj`, choose the iMetrics scheme and an iOS 17+ destination. Use Product → Test for XCTest. Review signing before installing on an authorized phone.

- Debug on iPhone includes a [development inspection pilot](M1-Pilot.md). Home offers Quick and Full plans. Inspect includes consent, device details, safety preflight, up to 34 guided checks depending on model, plan and second phone availability, six display colors, touch capture, pause, retry and resume. Archive from Home to browse, search and review partial snapshots in Reports. PDF previews are marked development-only. Touch coverage always remains unverified. Simulator input is for UI development only.
- After permission and safety preflight, Buying starts with the listing, ownership evidence and front glass. My phone starts with the front, back and frame. Try touch next or open **All checks** for nine tools. Guided checks, Camera, Motion sensors, Biometric check, Display colors, Battery & device, Touch, Mic & speaker and Connectivity have separate entry points. The larger catalog includes planned items. A tile does not imply a verified hardware result.
- [Inspection journey](Docs/InspectionJourney.md) covers switching tabs, returning from Settings and resuming after interruptions. Setup drafts last until the app closes or the draft is discarded. Completed safety preflight creates a saved inspection.
- **Connectivity** shows Wi-Fi and cellular route observations on a physical iPhone. Select Trusted Wi-Fi during setup for the Wi-Fi check. Internet requests are optional and disabled without a configured test server. A route or response does not establish hardware health.
- In **Full inspection**, select a connected Bluetooth LE accessory or an NDEF test tag in Device details. Open **All checks → Connectivity → Accessories** on a physical iPhone. Bluetooth lists uniquely named, already connected BLE accessories offering the standard Battery Service. Select your own device to request a single battery level. NFC reads a known NDEF test tag. No tag contents, device names, identifiers or battery percentages enter the report. Saving records an unverified observation. The pilot does not test headset audio routing, pairing or payments.
- In Debug on a physical phone, choose **Camera** to compare near and far rear photos or review a front photo. Choose Ultra Wide when available. Full also offers physical Telephoto on supported phones. Choose **Mic & speaker** to record a short phrase and listen back, or select Speaker to play three low-level tones without microphone access. Only buyer responses and timing enter the inspection. Both tools discard media on exit.
- For earpiece, proximity, call and SMS guidance, select a second phone in Device & purchase details. Full also includes speakerphone. Place calls manually with consent. iMetrics never initiates or records calls.
- Choose **Start guided checks** to see one question at a time. Pause at any point. Home shows the next question after a restart. Use **Guided checks → Skipped** to revisit a skip. Response counts include skips and are separate from evaluated hardware coverage.
- Open the optional tour from Settings → Welcome tour. After safety preflight, use Motion sensors for a five-second reading or Read device status for a battery, thermal and haptic capability snapshot. These development tools require physical hardware and never mark a check passed.
- On an iPhone in Debug, open **Battery & device** to request two haptic taps or watch for wired charging. Select a cable and charger during setup. Start unplugged and off wireless power, then connect within 30 seconds. For a wireless check, choose Full and enable Wireless charging pad in Device details. Disconnect all cables and lift the phone off the pad before starting the timer. Place it on the pad when prompted. A change to charging or full opens buyer review. The power source, charging standard, wattage and hardware condition remain unverified.
- Biometric check lets the owner check Face ID or Touch ID availability and explicitly start a biometric-only challenge. The result stays in the preview and cannot confirm ownership or buyer enrollment.
- Release on iPhone provides separate before-purchase and post-reset manual checklists with free text sharing. Automated inspections remain disabled pending validation. Premium PDF export uses a one-time StoreKit purchase or the first 100 verified Apple accounts. See [account service setup](Server/README.md) and [store configuration](AppReview.md). iPad opens read-only PDFs from Files and has no diagnostic entry point.
- In eligible buying sessions, open **Handover guide** near the bottom of Inspect. The final PDF page is a blank manual worksheet for the buyer to keep outside the phone. The app cannot erase a device, establish continuity across a reset or mark handover as verified.
- On a physical iPhone in Debug, open Preview development PDF and review the copy before saving to Files with permission. The PDF omits the private name, asking price and buyer-entered device details. The document remains unsigned and development-only. Simulator previews cannot be exported through this flow.
- On iPad, use Open PDF (⌘O) and Close PDF (⌘W). The viewer keeps up to five documents open in memory and accepts unlocked PDFs up to 10 MB and 100 pages. The original stays in Files.
- App icons use the four-bar mark from BrandHeader. Regenerate all appearances on macOS with `swift Tools/RenderIcons.swift`.
- The earlier SwiftUI experiments live under `iMetricsTests/Legacy` outside the app target.

Read the [SRS](iMetrics_Software_Requirements_Specification.md) and [initial repository audit](M0-Audit.md) for requirements and the baseline.

## Debug signing on another Mac

Choose an iPhone Simulator destination to build without a device profile. For a physical iPhone, use a development team with access to the app identifier, Sign in with Apple and NFC Tag Reading. If Xcode reports a PLA update, the team's Account Holder must first review and accept the updated agreement at [Apple Developer](https://developer.apple.com/account/).

Create `Config/DebugSigning.local.xcconfig` on your Mac. Git ignores this file. Replace the placeholder with your Apple Developer team ID.

```xcconfig
DEVELOPMENT_TEAM = YOURTEAMID
```

The default bundle ID is `com.SwiftUI-Login.app.iMetrics`. Only if your team uses a separate registered development identifier, add `IMETRICS_DEBUG_BUNDLE_ID = your.registered.identifier` to the same file. That identifier needs its own capabilities and matching account service configuration. The test targets inherit the override. Release signing stays separate.

In Xcode, confirm your Apple account belongs to the selected team, select the connected iPhone and keep automatic signing enabled. Build again so Xcode can request the [development profile](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile). Never commit private keys or profiles.

## Release checklist

| Start | Activation | Concern review |
|---|---|---|
| ![Choose a manual checklist](Docs/Preview/ReleaseChecklistHome.png) | ![Review activation](Docs/Preview/ReleaseActivation.png) | ![Review before sharing](Docs/Preview/ReleaseActivationReview.png) |

See the [release checks](AppReview.md), [store listing draft](Docs/Store/Listing.md) and [physical QA matrix](Docs/Store/DeviceQA.csv). The account service requires deployment before Apple sign-in or new purchases can be used.

## Diagnostic pilot preview

The development pilot uses original line illustrations and a pastel layout inspired by [Bogdan Nikitin’s mobile design for Nixtio](https://dribbble.com/shots/24175254-Mental-Health-Mobile-App). The dots show evaluated checks in the selected scope. A filled dot can represent a warning, failure or pass.

| First buyer question | Touch after a skipped question |
|---|---|
| ![Compare the listing](Docs/Preview/FirstQuestion.png) | ![Touch instructions and skip count](Docs/Preview/TouchIntro.png) |

| Duo landscape · Resume an inspection | Duo landscape · Choose a check |
|---|---|
| ![Active plan and coverage](Docs/Preview/DuoLandscapeLeftActiveHome.png) | ![Scrollable checks above the dock](Docs/Preview/DuoLandscapeGrid.png) |

| Welcome | Safety details after scrolling |
|---|---|
| ![Optional tour](Docs/Preview/Welcome.png) | ![Final controls above dock](Docs/Preview/StopScrolled.png) |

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
