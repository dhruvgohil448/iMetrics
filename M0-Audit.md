# iMetrics repository audit and M0 status

20 December 2026 · SRS v1, §§1–22 · starting revision 749c71d

## Baseline

Xcode 27.3 (27C47), iOS SDK 27.3, Swift 5 language mode. The synchronized Xcode groups build the iMetrics app, hosted iMetricsTests and iMetricsUITests. The app targets iPhone and iPad. No external packages, backend or dependency manager were present. The original app built for a generic simulator. Building tests exposed main actor isolation errors in BatteryManagerTests and an invalid haptics playback callback. The repository includes personal Xcode settings. Signing team and bundle identifiers remain unchanged and need owner review before distribution.

The original TestManager listed 45 string-routed items. TestDetailView routed eight to six implementations. The remaining 37 displayed a temporary placeholder. TestFeature assigned transient UUIDs and stored three UI states. Relaunch lost the results. No catalog IDs, provenance, risk gates or retry history connected those screens to a buyer inspection.

| Prior implementation | SRS gap and disposition |
|---|---|
| BatteryHealthView / BatteryManager | Done marked three distinct checks passed without evidence. Unknown charge became −100%. Monitoring did not restore prior state. Removed the dismissal pass and normalized unknown in the test archive. BT-01/02/07/10 require separate protocols. |
| FlashlightTestView | A delay displayed success before confirmation. Unavailable torch could become failure. Removed those classifications. CA-10 still needs thermal, cancellation and evidence handling. |
| Brightness, volume | Manual toggles and system volume changes cannot establish luminance or physical button identity. DS-03/CT-01 need guided evidence, restoration and interruption handling. |
| Multi-touch | Touch visualization and timer lack DS-06 reachable coverage and DS-07 release criteria. |
| Microphone | Speech transcription differs from AU-04 capture, route checks and playback. Removed microphone and speech usage keys from the app. Restore only purpose-specific permission text with a validated adapter. |
| Tests | Mostly construction checks and templates. Existing tests did not prove sheet routing, safe cleanup, risk gates or hardware behavior. |

All previous experiments are in the test bundle only. The app has no legacy result path, fake adapter, permissions workflow, external service or hardware test entry point.

## M0 decisions and gaps

| Requirement | Implemented | Remaining |
|---|---|---|
| §§3–4, QA-12 | iOS 17 minimum across configurations for SwiftUI and planned SwiftData. DesignSystem/Theme uses adaptive SRS colors, contrast, spacing and geometry. Native NavigationStack, opaque content, semantic type and scrolling. | Verify iOS 17 runtime, supported glass behavior, VoiceOver, accessibility type, landscape and iPad. UI-01–12 and viewer navigation remain open. |
| FR-02, §§5–14, QA-07 | DiagnosticsCore/Catalog inventories all 95 IDs, names, depths and modes. Planning orders PH-09 and BT-11 first. Quick selects 50, Full 89, six optional omitted. Every entry has an unavailable reason. | Registry v1 is provisional for 15, Plus, Pro, Pro Max, 16 and 16 Plus. Validate aliases and expand per-variant capabilities, regional SIM, source dates, SE and 16 Pro. Add runtime discovery, Settings fallback and validated prerequisites. Unknown stays unresolved. |
| FR-03/04, QA-02/03/08/09 | Adapter collection handles thrown errors and cooperative cancellation with cleanup. DS-06 set rule requires nonempty complete coverage without interpolation. | M1 needs a serialized runner, actual UIKit samples, reserved zones, targeted retry, clocks, timeouts, background cancellation, resource stops and thermal preflight. No active adapter exists. |
| FR-06, §§15–18, QA-06/10 | RiskEngine projects ordered attempts into immutable versioned snapshots, checks evidence source, preserves conflicts, counts coverage and applies five ordered verdicts and all 27 default critical IDs. FoundationTests exercise each mandatory omission and gate. | Internal policy prototype assumes normalized inputs in chronological order. It cannot authenticate provenance or validate raw observations. Build a session-bound result store, reject fixtures and unavailable runs at ingestion, validate evidence per ID, add severity rules and snapshot metadata before export. |
| FR-01/05, QA-08/11 | No sensitive evidence collected. | M1 needs consent, atomic protected storage, migrations, resume, deletion, redaction, local PDF and share. M3 needs separate reset records. No automated erase or credential collection. |
| §§19–22, QA-01–12 | No private hardware queries or fabricated production results. | M2–M5 need public SDK review per adapter, known-good and known-fault devices, repeatability, performance, privacy and release sign-off. P1 backend deferred. |

## Verification

- iPhone 17 Simulator, iOS 27.3, Debug. Final xcresult recorded 13 passed, 3 skipped, 0 failed across the unit target and the unavailable-inspection UI smoke test. Two brightness writes returned an unchanged 0.5 on the initial run. Those tests now skip Simulator. Core Haptics skips when unsupported. No physical success is inferred.
- Generic iOS Release built with signing disabled. The built plist reports a minimum OS of 17.0 and no microphone or speech privacy keys. Release binary inspection found no legacy screen or fake adapter names.
- **M0 exit remains open.** Xcode listed no connected iPhone. A signed physical build and launch on an authorized phone remain required. Verify the unavailable state, absence of prompts and lack of results before starting field validation.

Reproduce with an installed simulator destination.

```sh
xcodebuild -scheme iMetrics -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO -only-testing:iMetricsTests -only-testing:iMetricsUITests/iMetricsUITests/testUnavailableInspection test
xcodebuild -scheme iMetrics -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```
