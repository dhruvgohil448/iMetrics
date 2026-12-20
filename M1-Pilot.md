# M1 development pilot

The pilot is available only in Debug on iPhone. No validated adapter has shipped. A complete grid means every cell in the inset canvas received a direct touch. It says nothing about the rest of the screen, touch accuracy, panel authenticity or latent faults.

## Implementation map

| SRS | Pilot behavior |
|---|---|
| FR-01/02, UI-01–05 | PilotView and PilotModel support one local inspection, versioned owner permission, scope, purpose, second phone, safety stop, rename, resume, archiving and deletion. Home, Inspect and Reports use native tabs. Preliminary identity mismatches and refused ownership evidence raise concerns. Positive preflight answers cannot resolve mandatory evidence requirements. Quick and Full are catalog selections. Only DS-06 has an interactive pilot. Model identifiers use uname on device. No personal device name or serial is read. |
| FR-03/04, QA-02/08/09 | TouchSurface receives direct UIKit events and their coalesced samples. The 8 × 14 canvas sits inside safe areas and controls. No interpolation or predicted points. A resized canvas, cancelled touch or inactive scene interrupts capture. Serious or critical thermal state stops capture. The 90-second pilot timeout leaves the check unverified. |
| FR-03, §18 | InspectionStore serializes writes to one protected, atomically replaced JSON file in Application Support. Schema v2 migrates a v1 session in place. Attempt metadata includes the session, protocol, build and previous attempt. Archived sessions retain a fixed report ID, generation time and policy projection. The pending marker is saved before presenting the grid. Relaunch converts an unfinished attempt into one interruption with unknown duration. Only completed writes preserve cell indices. No raw touch stream is retained. |
| FR-05/06, QA-10/11 | The risk projection receives unverified DS-06 attempts, including complete grids. Safety stops override the ordinary pause verdict. PilotPDF renders the fixed snapshot in memory, marks each page as development-only and offers no export or share action. The view lists attempt history and scope. |
| §20 | PilotTests exercise grid edges, recovery, deletion, unverified full coverage and PDF pagination. Simulator UI tests use isolated temporary stores. No UI test supplies a diagnostic pass. |

## Physical validation pending

1. Use a consenting, safe iPhone. Check the signing team and install Debug from Xcode. Record OS, model, build, test time and test conditions without personal identifiers. Verify no unexpected prompts.
2. Confirm the stop path prevents capture after relaunch. Delete the stopped session from Home. Start a fresh session only under safe conditions.
3. On a known-good phone, trace the grid in portrait. Compare visited cells against the visible path. Lift a finger and resume elsewhere. Check that the gap stays outlined. Pause, inspect the gap map, retry and confirm that the previous attempt remains.
4. Repeat on a documented touch-fault device when safe. Never damage a phone to induce a fault. Compare three runs, including reserved edges, VoiceOver escape, accessibility text and landscape. Record unreachable cells and repeatability.
5. Background, rotate, interrupt and terminate mid-run in separate attempts. Check the prior records after each relaunch. Confirm a 90-second timeout cannot pass. Test thermal handling with controlled development state only. Never induce overheating.
6. Review the preview for the development label, check IDs, attempt dates, skipped and interrupted reasons, omissions and unresolved handover. Confirm deletion removes the local session. Verify Release has no pilot entry.

## Open gates

M0 needs signed physical installation and launch. M1 needs real-device evidence and review of reachable bounds, assistive exit, interruptions and timing. The pilot currently uses a main-actor feature model to coordinate UIKit and an actor for persistence. The production runner still needs isolated resource scheduling, validated observations, session-bound fixture rejection and a reviewed production consent process. Additional work includes full ownership evidence, model confirmation, redaction, export and share. Changes in app build, OS, simulator status or model prevent new attempts in an older session. Matching these fields cannot prove device identity. The pilot has no buyer-facing report facility. Hardware expansion follows physical DS-06 validation.

## Reproducing the simulator checks

Use the installed iPhone simulator name. The tests never substitute measurements into the app. The single-tap UI test exercises the UIKit input path and expects one cell followed by an unverified interruption.

```sh
xcodebuild -scheme iMetrics -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO \
  -only-testing:iMetricsTests \
  -only-testing:iMetricsUITests/iMetricsUITests/testUnavailableInspection \
  -only-testing:iMetricsUITests/iMetricsUITests/testResumePilot \
  -only-testing:iMetricsUITests/iMetricsUITests/testArchivePilot \
  -only-testing:iMetricsUITests/iMetricsUITests/testDarkSafetyStop \
  -only-testing:iMetricsUITests/iMetricsUITests/testSafetyStop \
  -only-testing:iMetricsUITests/iMetricsUITests/testSampleAndPreview test
```

The two legacy brightness tests and one haptic test require hardware. Some legacy view construction tests access SwiftUI state outside a mounted view and emit warnings. They are initialization checks only. Use the UI tests for pilot interactions.
