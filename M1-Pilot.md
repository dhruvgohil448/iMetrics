# M1 development pilot

The pilot is available only in Debug on iPhone. No validated adapter has shipped. A complete grid means every cell in the inset canvas received a direct touch. It says nothing about the rest of the screen, touch accuracy, panel authenticity or latent faults.

## Implementation map

| SRS | Pilot behavior |
|---|---|
| FR-01/02, UI-01–05 | PilotView and PilotModel support one local inspection, versioned owner permission, scope, purpose, buyer-entered model and capacity, optional price and currency, accessories, safety stop, rename, resume, archiving and deletion. Home, Inspect and Reports use a floating navigation bar. Preliminary identity mismatches and refused ownership evidence raise concerns. Positive preflight answers cannot resolve mandatory evidence requirements. Quick and Full are catalog selections. The pilot offers DS-01, DS-06 and the guided checks below. Model identifiers use uname on device. No personal device name or serial is read. |
| DS-07 pilot | Full adds an optional two-finger pinch to the touch grid. Direct contacts must start a contraction at least 60 points apart, close by at least 30% and both lift. Extra contacts or leaving the canvas invalidate that gesture. These thresholds are provisional. History and the development PDF include the peak simultaneous count and whether a pinch and release was observed. No touch identities or paths are stored. This does not add a verified result or a five-finger requirement. |
| FR-03/04, QA-02/08/09 | TouchSurface receives direct UIKit events and their coalesced samples. The 8 × 14 canvas sits inside safe areas and controls. No interpolation or predicted points. On retry, dots mark missed squares from the last nonempty compatible attempt on the selected display. Every retry starts at zero. A gap alone does not establish a fault. A resized canvas, cancelled touch or inactive scene interrupts capture. Serious or critical thermal state stops capture. The 90-second pilot timeout leaves the check unverified. |
| FR-03, §18 | InspectionStore serializes writes to one protected, atomically replaced JSON file in Application Support. Schema v2 migrates a v1 session in place. Attempt metadata includes the session, protocol, build and previous attempt. Archived sessions retain a fixed report ID, generation time and policy projection. The pending marker is saved before presenting the grid. Relaunch converts an unfinished attempt into one interruption with unknown duration. Only completed writes preserve cell indices. No raw touch stream is retained. |
| FR-05/06, QA-10/11 | The risk projection receives unverified DS-06 attempts, including complete grids. Safety stops override the ordinary pause verdict. PilotPDF renders the fixed snapshot in memory, marks each page as development-only and permits a reviewed Save to Files copy only for a consented device pilot on a physical phone. Simulator previews stay in-app. The iPad viewer marks imported PDFs unverified. The view lists attempt history and scope. |
| §20 | PilotTests exercise grid edges, recovery, deletion, unverified full coverage and PDF pagination. Simulator UI tests use isolated temporary stores. No UI test supplies a diagnostic pass. |

## Connectivity and returning from Settings

NW-01 and NW-03 use the Network framework to observe the current route without reading SSIDs, carrier information or account identifiers. A path change invalidates the pending request. Wi-Fi requires the trusted network selection in setup. Both checks remain unverified.

For a controlled physical-device test only, set the Debug scheme environment variable `IMETRICS_CONNECTIVITY_URL` to an operator-controlled HTTPS endpoint that returns HTTP 204 for HEAD. Use a public test path without identifiers, credentials, query, fragment or redirects. The app has no default endpoint. Only an explicit tap sends a request. The ephemeral session has an eight-second resource timeout. Wi-Fi checks disallow cellular fallback. Route observations do not prove which radio transmitted every packet.

Verify changing Settings during a request, returning through the app switcher, weak connectivity, airplane mode, server timeout, redirects, chargeable cellular data and cancellation. Confirm that the server receives no inspection data. Verify opt-in disclosure and retention before enabling a service in distribution.

## Native readings in Debug

After permission and safety preflight, open Motion sensors. Quick offers the accelerometer. Full also offers the gyroscope. [Core Motion](https://developer.apple.com/documentation/coremotion/cmmotionmanager) provides one raw stream at a time with a requested rate of 40 Hz for five seconds. The first 1.5 seconds establish a baseline. Movement is measured after two seconds. Sample rate uses unique sensor timestamps. Missing, slow, nonfinite or interrupted data cannot confirm a result. All retry thresholds are provisional. Movement feedback requires at least four consecutive readings spanning 100 ms, with no gap over 60 ms. The accelerometer compares the direction of gravity against the rest baseline while magnitude is between 0.8 and 1.2 g. The gyro compares angular velocity with the rest baseline. Peak axis changes are descriptive only. No motion result grants a hardware pass.

Physical verification for SN-01 and SN-02 remains pending. On a supported iPhone, record the device model, iOS version, sample count, achieved rate, axis changes, sustained duration and feedback for each trial. Check a stationary baseline, a slow tilt after the prompt, a slow turn around each axis, motion during the rest period and an interruption. Confirm a stationary trial prompts a retry, an interrupted trial stops capture and a new trial starts with fresh samples. Use a separate known-good reference before assessing thresholds.

Battery & device includes CT-04 and BT-07 in Debug on physical phones. For CT-04, compare two requested UIKit impacts 450 ms apart with the buyer’s observation. Check unavailable support, interruptions and abnormal rattling. For BT-07, test an unplugged baseline, charging, full, unknown state, timeout, cancellation and backgrounding. Confirm monitoring returns to its prior setting. The buyer identifies the cable since the battery state alone cannot establish the power source. Neither path grants a hardware pass.

Read device status samples UIDevice charge and power state, restores the previous monitoring setting, reads ProcessInfo thermal state and checks Core Haptics support. Unknown charge stays unknown. No haptic output or battery health measurement is implied. Both tools are ephemeral experiments, excluded from report counts and risk decisions.

On an authorized physical phone, compare still and tilted captures in each mode. Verify cancel, background, dismissal, thermal stop and user safety stop release the stream. Check unplugged and charging states against iOS and confirm monitoring is restored. Record model, OS, achieved rate and any interruptions before considering report integration. Bluetooth and NFC adapters still require implementation and physical QA.

### Camera and audio development checks

Open Device checks after consent and preflight on an authorized iPhone. The first request for a capability can show a system prompt. Start capture explicitly once permission is granted. Declining access leaves other checks available.

- Camera uses AVFoundation to select a physical device by position and lens. Check Ultra Wide in both plans and Telephoto in Full. Verify that a missing lens stays out of the picker, switching lenses discards the old photo and no digital crop is labeled as physical Telephoto. Compare near and far objects on the rear camera or review a front photo. Confirm that only the far review offers a clear rear response, that interrupted shots are discarded and that the camera indicator turns off after cancellation, timeout or backgrounding. Test permission denial, restrictions, a missing device, orientation and focus on real devices. The 2× crop alternative and video checks remain outstanding.
- Speaker (AU-01) uses three identical 250 ms, 500 Hz pulses separated by silence. Verify the built-in output route before and after playback. Test interruption, cancellation, route changes, muted volume and microphone denial. Digital amplitude does not establish acoustic loudness. Only the buyer observation is saved.
- Mic & speaker uses a four-second mono buffer in memory. Stay quiet for the first second, then speak a short non-private phrase. The meter fills 40 bars from completed 100 ms audio windows. Heights show relative digital signal levels after DC removal. They cannot measure environmental sound pressure. Reduce Motion disables bar and phase transitions. Playback progress follows the player sample position. Confirm on hardware that the meter stays flat in silence, reacts to speech and clears on interruption. Playback screening removes the DC offset from each 40 ms window when measuring energy. It compares the last three seconds against the first second’s upper-quartile noise level. Provisional thresholds require 400 ms above twice the noise level and a 0.001 RMS floor, including 120 ms continuously. Incomplete buffers, nonfinite or out-of-range samples and windows with at least 1% near-saturation trigger a retry. Sustained background sounds can still qualify for playback. The playback screen shows the input sample rate and total time above the noise threshold. These measurements stay in memory. Listen back at comfortable volume before recording an observation. The save action requires matching completed playback for microphone or speaker answers, except skips. Verify route changes, interruption, cancellation and permission denial on hardware. A combined observation cannot isolate a microphone fault or clear the standalone speaker criterion AU-01.
- Only a chosen answer enters the guided record. A clear response remains unverified. A quality concern requests investigation. Neither check can produce a hardware pass. Simulator does not initiate capture or record these observations. There is no saved media.

### BI-01 and BI-02 preview

After preflight, choose Biometric check and hand the phone to its owner. Check availability reads the system biometric type and readiness. Only the separate consent button starts a fresh [biometric-only policy](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthenticationwithbiometrics) challenge. It accepts no passcode fallback. Simulator cannot initiate the challenge. The preview keeps only temporary status in memory and cannot alter report coverage. BI-03 post-reset enrollment remains separate.

On physical Face ID and Touch ID phones, verify enrollment and availability with owner permission. Confirm that cancellation, app backgrounding, leaving the sheet and safety stops invalidate pending requests. Check the system prompt can return normally after temporary inactivity. Verify that any existing lockout or missing enrollment prompts follow-up without marking a hardware fault. Do not induce lockout or change enrollment for testing. Even a successful response confirms only this enrolled authentication attempt.

## Guided checks and screen inspection

The walkthrough uses the selected plan and the latest saved response per check. It advances after a successful write and resumes at the first unanswered question. A skip leaves the item unverified and available under Skipped. Repeating a response preserves the earlier record without increasing the number of distinct responses. Findings interrupt the sequence for review. A completed walkthrough says nothing about untested hardware.

| Scope | Available observations |
|---|---|
| Quick and Full | ID-01–09, PH-01–04, PH-06–07, BT-02, BT-05, NW-04 and eligible DS-03, DS-08, CT-01 and CT-02 |
| Full additions | ID-10, PH-05, PH-08, BT-03, ST-05 and eligible DS-02, DS-04 and CT-03 |
| Second phone selected on physical iPhone | AU-02, SN-05 and NW-05 in both plans, plus AU-03 in Full |
| Display exercises | DS-01 solid colors and DS-06 inset touch grid, plus DS-07 pinch in Full |

CT-01 records side and individual volume button responses, plus Home on registered models with that button. NW-05 records incoming and outgoing calls and SMS separately. Leave untested items unchecked. The app stores only predefined choices. Confirm that a partial response stays unverified, a reported concern prompts review, and a retry retains the original answers. Calls and messages require both owners’ consent and manual action outside the app.

Registry v3 covers 16 models including [iPhone Duo](https://support.apple.com/en-us/148588). The phone icon opens a comparison sheet using [Apple specifications](https://support.apple.com/en-us/108044) linked per model and [DeviceKit identifiers](https://github.com/devicekit/DeviceKit/blob/master/Source/Device.generated.swift). Comparing models leaves the inspection unchanged. A conflicting model or unlisted storage option prompts review.

On Duo, choose the inner or outer display before opening colors or touch. This is a user-selected label. The app keeps separate histories, color counts and retry chains for each panel. Switch panels only between checks. A change in the active canvas size interrupts capture. A clear color response leaves you on the current page. A warning opens Results. Neither panel can certify the other.

Only recognized physical devices meeting the profile’s OS minimum receive the True Tone guide. The Ring/Silent or Action button guide requires that specific control. Camera Control also requires a matching control in the profile. Positive observations for these three guides remain unverified.

The plan records missing accessories separately from faults. Snapshots preserve these reasons even if the accessory inventory changes later. Older snapshots without reasons show “No recorded reason”.

An answer can resolve only its specific manual criterion. Settings readings confirm that a value was recorded. No battery percentage is treated as a factory threshold. A seller claim cannot resolve ownership. External checks open the official site and require the buyer to record the result seen during this session. The app never receives an identifier from those sites. A recorded warning, refusal or confirmed restriction remains visible in history. A new attempt preserves the earlier record and its source.

The device details sheet accepts a limited list of models, an optional capacity, price and currency, and an accessory inventory. Buyer selections never override the runtime model registry. The private inspection name and asking price stay out of PDF previews. Scope review separates mandatory checks, planned checks and omitted items.

DS-01 shows white, gray, black, red, green and blue at the current brightness. Tap the pattern or use VoiceOver escape, then record the observation. Each answer is saved separately. A timeout or interruption stays unverified. A clean visual observation does not issue a hardware pass. Before presenting a pattern the store persists its color. If the app terminates before a response, reopening records an interrupted attempt once. Confirm actual screen coverage, interruptions, accessibility and appearance on real hardware.

## Physical validation pending

1. Use a consenting, safe iPhone. Check the signing team and install Debug from Xcode. Record OS, model, build, test time and test conditions without personal identifiers. Verify no unexpected prompts.
2. Confirm the stop path prevents capture after relaunch. Delete the stopped session from Home. Start a fresh session only under safe conditions.
3. On a known-good phone, trace the grid in portrait. Compare visited cells against the visible path. Lift a finger and resume elsewhere. Check that the gap stays outlined. Pause, inspect the gap map, retry and confirm that the previous attempt remains.
4. Repeat on a documented touch-fault device when safe. Never damage a phone to induce a fault. Compare three runs, including reserved edges, VoiceOver escape, accessibility text and landscape. Record unreachable cells and repeatability.
5. Background, rotate, interrupt and terminate mid-run in separate attempts. Check the prior records after each relaunch. Confirm a 90-second timeout cannot pass. Test thermal handling with controlled development state only. Never induce overheating.
6. Review the preview for the development label, check IDs, attempt dates, skipped and interrupted reasons, omissions and unresolved handover. Confirm deletion removes the local session. Verify Release has no pilot entry.

## Open gates

M0 needs signed physical installation and launch. M1 needs real-device evidence and review of reachable bounds, assistive exit, interruptions and timing. The pilot currently uses a main-actor feature model to coordinate UIKit and an actor for persistence. The production runner still needs isolated resource scheduling, validated observations, session-bound fixture rejection and a reviewed production consent process. Additional work includes complete per-component service records, model and regional validation, handover, optional evidence redaction, verified export and system sharing. Changes in app build, OS, simulator status or model prevent new attempts in an older session. Matching these fields cannot prove device identity. The pilot has no buyer-facing report facility. Hardware expansion follows physical DS-06 validation.

## Reproducing the simulator checks

Use the installed iPhone simulator name. The tests never substitute measurements into the app. The single-tap UI test exercises the UIKit input path and expects one cell followed by an unverified interruption.

```sh
xcodebuild -scheme iMetrics -destination 'platform=iOS Simulator,name=iPhone 17e' \
  -parallel-testing-enabled NO \
  -only-testing:iMetricsTests \
  -only-testing:iMetricsUITests/iMetricsUITests/testUnavailableInspection \
  -only-testing:iMetricsUITests/iMetricsUITests/testResumePilot \
  -only-testing:iMetricsUITests/iMetricsUITests/testArchivePilot \
  -only-testing:iMetricsUITests/iMetricsUITests/testDarkSafetyStop \
  -only-testing:iMetricsUITests/iMetricsUITests/testSafetyStop \
  -only-testing:iMetricsUITests/iMetricsUITests/testInterruptedColor \
  -only-testing:iMetricsUITests/iMetricsUITests/testColorReview \
  -only-testing:iMetricsUITests/iMetricsUITests/testWalkthroughResume \
  -only-testing:iMetricsUITests/iMetricsUITests/testGuidedObservation \
  -only-testing:iMetricsUITests/iMetricsUITests/testCheckGridAndCamera \
  -only-testing:iMetricsUITests/iMetricsUITests/testBiometryPreview \
  -only-testing:iMetricsUITests/iMetricsUITests/testWelcomeAndMotion \
  -only-testing:iMetricsUITests/iMetricsUITests/testDeviceProfile \
  -only-testing:iMetricsUITests/iMetricsUITests/testPlanAndDeviceDetails \
  -only-testing:iMetricsUITests/iMetricsUITests/testSampleAndPreview test
```

The two legacy brightness tests and one haptic test require hardware. Some legacy view construction tests access SwiftUI state outside a mounted view and emit warnings. They are initialization checks only. Use the UI tests for pilot interactions.

## Buyer handover pilot

Open **Handover guide** below the plan review in a buying session. The guide requires current consent and is withheld for safety stops, purchase blockers, identity mismatch or refused ownership evidence. It remains a planning aid. It cannot clear unresolved checks.

The last PDF page is a blank manual worksheet covering HO-01 through HO-06 and BI-03. Keep the buyer’s copy outside the phone. Before a real transfer, verify that the recipient can open the file independently. No erase, sign-out, credential collection, device linking or post-reset confirmation is performed by the app. The simulator remains preview-only.
