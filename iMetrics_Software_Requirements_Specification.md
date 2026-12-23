# iMetrics
## Software Requirements Specification
**Independent iPhone diagnostics and pre-purchase verification**

Version 1.0 — Development baseline — 20 December 2026

### Product definition
A native iOS application that helps buyers inspect pre-owned and refurbished iPhones before payment. It combines on-device functional tests, guided observations, system Settings evidence, and ownership checks to identify purchase risks and produce an honest, shareable inspection report.

### Core product principles
- **Test the actual phone.** Automated diagnostics must execute on the device under inspection; a report from another device is not evidence for this device.
- **Evidence over claims.** Distinguish measured behavior, user observation, seller statements, system-screen evidence, and official external results.
- **Never imply certification.** A passing report means the listed checks passed under the recorded conditions, not that a phone is genuine, fraud-free, waterproof or free of latent defects.
- **Optimize for the purchase moment.** Prioritize high-risk problems before lengthy optional tests; work offline and without an account.

### Release scope and assumptions
| Phase | Scope |
|---|---|
| P0 — MVP | Native iPhone app, model capability registry, Quick and Full inspection, automated and guided tests, ownership checklist, persistent local session, risk summary, PDF export, accessibility. |
| P1 — expansion | Optional service-history evidence OCR, deeper test suite, optional cloud report integrity verification, buyer-side companion view, localized checklists. |
| P2 — research | macOS companion, dealer workflow, legitimate partner APIs, longitudinal device passport, iPad-specific inspection catalog. |

**Working decisions:** iMetrics is treated as the working project name; this is a greenfield requirements baseline, not an audit of the existing repository. Initial field validation targets iPhone 15 and 16 families; other iPhones are supported only after capability validation. iPad is an adaptive report viewer initially, not a certified iPad diagnostic suite. Minimum OS proposed: iOS 17; build against the installed supported Xcode SDK, with native modern glass styling on supported OS versions and a fallback elsewhere.

### Reading order
1. Workflow, requirements and design (sections 1–4)
2. Diagnostic catalog and test contracts (sections 5–14)
3. Risk, evidence, architecture and data (sections 15–18)
4. Quality, implementation and references (sections 19–22)

<!-- PAGE -->
# 1. Product workflow and success criteria
The buyer should be able to conduct an inspection with the seller present, without taking possession of credentials or personal media. Use the buyer's own trusted accessories when possible.

| Step | Experience and acceptance criteria |
|---|---|
| 1. Start | Select Inspect this device; explain consent and limitations; detect capabilities locally, then confirm claimed model, storage and asking price if desired. No login wall. |
| 2. Safety & ownership | First identify swelling, liquid exposure, ownership inconsistencies, carrier/management risks and seller refusal. If an unsafe condition is suspected, stop active tests. |
| 3. Quick inspection | Aim for 5–8 minutes of active testing, excluding installs, network, external lookups and handover. Cover critical display, biometrics, camera, audio, charging and essential identity checks. |
| 4. Full inspection | Aim for 20–30 minutes of active checks, excluding optional stability, official diagnostics and reset/setup. Expand tests by capability and available accessories. |
| 5. Review | Show failed, warning, blocked, skipped and unverified checks first, with next action. Allow retry without erasing prior evidence. |
| 6. Handover | Seller backs up and erases only with explicit consent. Buyer observes online setup, absence of unexpected Activation Lock/management, then repeats essential checks. Never automate erase. |
| 7. Export | Export a local PDF and share via system share sheet; save resume state. If an erase is planned, export to buyer-controlled storage first. |

### Functional requirements
- FR-01: New inspection, resume, rename and delete; one active session at a time; no account required for local workflow.
- FR-02: Generate ordered test plan from model, OS, chosen depth, capability flags and accessory availability; show why unavailable tests are excluded.
- FR-03: Run one interactive test at a time, preserve partial progress, support skip/retry with reasons, and persist each completed attempt atomically.
- FR-04: On interruption, stop resource acquisition and mark attempt interrupted; return to a safe instruction screen rather than auto-pass.
- FR-05: Capture only consented evidence; preview/redact before sharing. Never collect Apple Account passwords, passcodes or biometric templates.
- FR-06: Produce a report with coverage, findings, evidence source, time, test version and handover state; no green overall verdict when a critical check is unresolved.

### Product metrics (proposed targets; validate in pilot)
Measure median active time, completion/drop-off per check, percentage of critical checks resolved, permission denial recovery, false-pass and false-fail rates against known-fault devices, repeatability, export success, and buyer comprehension. Optimize for reliable decisions, not a high pass rate.

<!-- PAGE -->
# 2. Diagnostic engine: test execution contract
### Test types and sequencing
| Code | Meaning |
|---|---|
| A | Automated functional observation via documented public API; pass is scoped to the observable behavior. |
| G | Guided test with user confirmation; optional measured supporting signal (e.g., captured audio level). |
| M | Manual check of system Settings, physical condition or transaction; evidence may be entered or imported. |
| X | External verification requiring appropriate accessory, second device, authority or service; unavailable is unverified. |
| R | Research or deferred: not an MVP claim; prototype against SDK/model before enabling. |

Each catalog ID is stable. Q = Quick (also Full); F = Full; O = optional add-on after Full. An actual Quick plan can group several Q observations in one interaction. A priority policy separately marks critical checks in section 15. Times are indicative for field testing; never force results on timeout.

### Per-test lifecycle and outcomes
`queued → preparing → running → evaluating → recorded`; side paths: `permissionDenied`, `blocked`, `interrupted`, `timedOut`, `retryRequested`. A retry creates a new attempt with its own timestamp; preserve original result. No test is passed when its input is absent.

| Outcome | Rule |
|---|---|
| PASS | Defined observation/criterion satisfied; show evidence source. |
| FAIL | Reproducible observed failure under valid conditions, or confirmed adverse external result. |
| WARNING | Ambiguous finding, intermittent condition or service recommendation; show reason. |
| UNVERIFIED | Missing evidence, denied permission, skipped, timeout, no accessory, offline or conflicting evidence. |
| NOT APPLICABLE | Confirmed feature absence on model/region configuration; excluded from coverage denominator. |

### Runner rules
- Preflight dependencies (permission, accessory, network, available capacity, device temperature state); no repeated permission prompt loops. Provide Settings access only using supported navigation.
- Settle sensor samples after a short warm-up; timestamps use monotonic time for durations, UTC for report. Calibrate with known-good hardware; record protocol version and units. Any proposed numeric threshold is a pilot parameter, not an Apple tolerance.
- Serialize camera/microphone/audio-route tests; release capture sessions and observers on cancellation/background. Allow fast passive checks to overlap only if they do not affect measurements.
- Preserve prior screen brightness, app idle timer, audio routing and temporary preferences where the app controls them; prompt user to restore any Settings changes.
- Never label an untested hardware component “working.” Simulator/test fixtures are visibly marked development-only and cannot generate buyer reports.

<!-- PAGE -->
# 3. Visual direction and design system
The visual direction is premium, restrained, native iOS: a technical inspection instrument that feels understandable to a non-technical buyer. The Dribbble galleries were reviewed for high-level inspiration, not for duplication of third-party screens or assets.

| Observed design reference | Translation into iMetrics |
|---|---|
| Egor Finko — [Dynamic Island with a live practice visualisation](https://dribbble.com/shots/27618798-Dynamic-Island-with-a-live-practice-visualisation) | A compact, meaningful ongoing-test timer and stage indicator; only use Live Activities when duration and lifecycle justify them. |
| Alona Yakovlieva — [Car Companion App — iOS 26/27 Native Interface Concept](https://dribbble.com/shots/27677673-Car-Companion-App-iOS-26-27-Native-Interface-Concept) | Dark instrument-like surfaces, device-centric summary, concise diagnostics metrics; give failures priority over decorative graphs. |
| Nixtio — [Finance Mobile App — Digital Wallet UI](https://dribbble.com/shots/27186662-Finance-Mobile-App-Digital-Wallet-UI) | High-contrast primary summary, strong numeric hierarchy and clear primary action. |
| Phenomenon Studio — [PulseBuddy](https://dribbble.com/shots/27260478-Mobile-App-Design-for-Diabetes-Tracking-PulseBuddy) | Calm metric cards and trend context; adapt to battery and sensor traces without borrowing its layout. |
| White Label — [Tempo, SwiftUI liquid-glass prototype](https://dribbble.com/shots/26857361-Tempo-iOS-Home-UI-SwiftUI-prototype-with-liquid-glass-cards) | Selective glass navigation/controls and stacked content hierarchy; avoid glass over data-heavy surfaces. |

### Proposed design tokens
| Element | Requirement |
|---|---|
| Color | Light: #F4F6F8 background, #FFFFFF surface, #17212B ink. Dark: #0B1018 background, #161E29 surface, #F0F4F8 ink. Blue #176FE5 accent; use semantic system colors for status with a text/icon equivalent. |
| Typography | Native SF system type: large title 34 pt, page title 28 pt, section 20 pt, body 17 pt, secondary 13–15 pt; semantic Dynamic Type styles, not fixed-size-only text. Monospaced digits for measurements. |
| Geometry | 8 pt spacing grid; 16–24 pt margins; 16–24 pt content corners; minimum 44 × 44 pt targets. Use system safe areas, standard navigation and sheets. |
| Material | Native Liquid Glass where SDK/OS support it; prefer system navigation and controls. Older OS fallback: system materials and opaque surfaces. Respect Reduce Transparency and Increase Contrast. |
| Motion | 200–350 ms suggested transitions; subtle haptics at confirmed milestones, no celebratory effect on safety results; Reduce Motion fallback. Diagnostic test canvases have no ornamental animation. |

<!-- PAGE -->
# 4. Screen specifications
Use original components, native SwiftUI navigation and SF Symbols. A compact tab structure is Home, Inspect, Reports; Settings is reachable from Home. The inspection runner is full screen with clear cancel/pause access.

| Screen ID / name | Required content and interactions |
|---|---|
| UI-01 Welcome / consent | One sentence value proposition, privacy scope, seller permission, Start; no permission prompts before need. |
| UI-02 Home | Current-device summary (model label from registry or confirmed input), quick/full entry, resume card, latest report, settings. Avoid fabricated condition score. |
| UI-03 New inspection | Device identity confirmation, purpose (buying/own device), optional price/currency, accessories checklist, Quick/Full selection, estimated active time. |
| UI-04 Risk preflight | Safety questions, identity mismatch/ownership checks, incomplete-state explanations; pause active testing for safety. |
| UI-05 Inspection overview | Progress by tested/eligible, stage list with icons and status, next action, remaining test count, skip/retry availability. |
| UI-06 Test runner | One instruction, prerequisites, live measurement if meaningful, visible test canvas, result/skip/retry; include timeout and permission states. |
| UI-07 Manual evidence | Settings navigation steps, explain what evidence means, entered value and optional image/PDF picker, preview/redaction, source and date. |
| UI-08 Results | Purchase risk verdict, coverage, critical unresolved items, categories and recommendations. Separate automated from user-reported/external findings. |
| UI-09 Detail / evidence | Test definition, attempt history, expected vs observed, measurement/unit, conditions, evidence origin, limitation, retest control. |
| UI-10 Handover | Pre-erase export, seller-controlled checklist, online activation confirmation and post-reset essentials; clear distinction between pre- and post-reset states. |
| UI-11 Reports | Local session history, search by date/model (not raw IMEI), filter risk, read/open/share/delete; show partial and stale reports. |
| UI-12 Settings / help | Privacy controls, delete/export data, accessibility help, test catalog version, technical limits, legal/about, official support links. |

### Responsive and interaction requirements
Small phones (including older SE-style screens): single column, scrollable content, persistent bottom primary action only when it does not obscure content. Large phones: same hierarchy, more breathing room; no essential action next to the Dynamic Island. iPad: NavigationSplitView for report list/detail, landscape support; do not run iPhone-only tests. Support portrait/landscape where test permits, VoiceOver descriptions, Dynamic Type, keyboard navigation on iPad, differentiation without color, reduced motion, high contrast and reduced transparency. For full-screen display/touch tests, temporarily isolate chrome and provide an accessible exit.

<!-- PAGE -->
# 5. Device capability registry and test plan
Maintain a versioned registry of model identifiers and expected hardware capabilities. Do not infer physical model from the device name (user-editable). Public APIs and OS capability discovery take precedence over a static assumption; model identifier mapping is a maintained lookup, not definitive device identity. Ask user to confirm model in Settings if mapping is unavailable.

| Family (initial examples) | Model-aware checks |
|---|---|
| iPhone SE / older Touch ID | Home button and Touch ID; Lightning path; LCD-specific visual expectations; no Face ID/Dynamic Island. Validate each supported generation and OS. |
| iPhone 11–14 families | Vary by model: Lightning, Face ID, available lens set, OLED vs LCD, refresh rates, MagSafe and Dynamic Island availability. |
| iPhone 15 / Plus | USB-C, OLED, 60 Hz, Face ID, Dynamic Island, 0.5× and 1× physical lenses; 2× crop; ring/silent switch. USB 2 data expectation. |
| iPhone 15 Pro / Pro Max | Action button, USB-C, additional telephoto capabilities, ProMotion and other model-specific features; use actual registry entries. |
| iPhone 16 / Plus | USB-C, OLED, 60 Hz, Face ID, Dynamic Island, Action button and Camera Control, macro with ultra-wide; 2× crop; USB 2 data expectation. |
| Other iPhone variants | Resolve exact variant, including regional SIM type; never inherit all features from similarly named models. Unknown hardware stays unverified until registry entry is validated. |

### Registry fields and validation
`modelKey`, `marketingName`, `identifierAliases`, `minOS`, `displayTechnology`, `maxRefreshHz`, `biometryKind`, `physicalLenses`, `cameraModes`, `connector`, `dataCapabilities`, `controls`, `wirelessFeatures`, `simRegions`, `registryVersion`, `source`, `lastVerifiedAt`. Each rule declares applicability, dependency and priority. Use explicit unknown capability state (not false). For a feature like NFC, distinguish installed hardware, policy entitlement, API support and available accessory.

### Pre-test conditions
- Seller agrees to install/run the app and use own credentials when Settings or biometric authentication requires them. If it cannot be installed, use an exportable manual checklist on the buyer device and mark automation unavailable.
- Known-good cable/charger, trusted Wi-Fi or hotspot, second phone, optionally Bluetooth accessory/NFC tag/MagSafe charger/Mac. Confirm safe temperature and sufficient storage for media tests.
- Never test Emergency SOS or actual emergency satellite/crash-detection services, water resistance or internals through dangerous actions. Never open, pry, overheat or intentionally drain the device.
- P0 enables only Q/F items implemented and validated on known-good and known-fault test devices; unreleased items stay explicitly unavailable, not mocked as passed.

<!-- PAGE -->
# 6. Diagnostic catalog — identity and purchase safety
These are not automated IMEI, repair, ownership or warranty APIs. Every check must retain provenance and distinguish buyer observation from seller declaration. For external pages, availability varies by jurisdiction; do not scrape or bypass access controls.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| ID-01 Model / OS | Compare confirmed Settings > General > About model name, capacity and iOS version against seller’s claim. Match = pass on consistency only; conflict = warning/fail as established. | M / Q |
| ID-02 Serial | Buyer views Settings serial; compare with invoice/box when provided. Matching identifiers do not prove originality. Mask all but last four by default. | M / Q |
| ID-03 IMEI(s) | Buyer views About or *#06# and compares each applicable identifier with invoice/box. Do not extract automatically or store raw by default. | M / Q |
| ID-04 Ownership evidence | Ask for credible purchase receipt and lawful transfer evidence. Record evidence presence and matching device; no ID photos or sensitive seller details by default. | M / Q |
| ID-05 Apple coverage | Buyer uses [Apple Check Coverage](https://checkcoverage.apple.com/); record returned status/date. Valid coverage is not proof of originality or ownership. Offline = unverified. | X / Q |
| ID-06 Lost/stolen status | In India use [Sanchar Saathi](https://sancharsaathi.gov.in/) / available CEIR/KYM process with consent. Flag reported blocked/lost or mismatch; clean lookup is time-bound, not global proof. | X / Q |
| ID-07 Parts history | Settings > General > About > Parts and Service History if available; log exact status per component (e.g. Genuine, Used, Unknown, Finish Repair). Absence does not prove factory original. | M / Q |
| ID-08 Carrier restrictions | Compare About > Carrier Lock with buyer's required carrier; an explicit restriction incompatible with buyer needs = fail for that need, not necessarily a defect. | M / Q |
| ID-09 Management | Check Settings > General > VPN & Device Management for unexpected supervision/profile. No profile shown does not rule out post-reset enrollment. | M / Q |
| ID-10 Repair declaration | Record seller's claim (screen, battery, camera, board, back glass, liquid/impact repair); conflicts with evidence are warnings requiring resolution. | M / F |

<!-- PAGE -->
# 7. Diagnostic catalog — physical condition
Use good lighting and remove the case only with permission. Descriptions and photos from a second device unlock physical evidence; a phone cannot photograph its own exterior comprehensively. Do not imply water resistance from visual checks.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| PH-01 Front glass | Tilt in bright light; no undisclosed crack, chip, deep scratch or lifted glass. Record cosmetic grade separately from functionality. | G / Q |
| PH-02 Rear glass | Inspect surface, corners and camera island; document marks/cracks with consent. | G / Q |
| PH-03 Frame and corners | Inspect bends, dents, impact marks and uniform seams; record location and severity. | G / Q |
| PH-04 Display seating | Check edge gaps, uneven fit, lifting and glue residue; no prying. Suggest professional review if abnormal. | G / Q |
| PH-05 Screws | Inspect visible bottom screws for missing heads or tool marks; suspected opening ≠ proven repair. | G / F |
| PH-06 Camera lenses | Check chips, scratches, fogging and visible dust; compare with camera-image checks. | G / Q |
| PH-07 Port / tray | Visual check USB-C or Lightning port and SIM tray if applicable; corrosion or bent parts = warning/fail after review; no sharp tools. | G / Q |
| PH-08 Liquid indication | If accessible and supported, check liquid contact indicator against model guidance. Red suggests contact; absence/no access does not rule out liquid ingress. | G / F |
| PH-09 Swelling / heat | Bulging, unusual smell, severe heat or apparent damage: STOP charging and testing. Refer to qualified service. No active stress permitted. | G / Q |

### Cosmetic assessment
Record surface, defect type, location, severity (minor/noticeable/major), optional photo and note. Do not calculate an arbitrary cosmetic grade from hardware pass count. A user-confirmed grading rubric can define acceptable cosmetic condition for the asking price later. Any suspected safety issue overrides all normal testing.

<!-- PAGE -->
# 8. Diagnostic catalog — display and touch
Use a full-screen UIKit-backed touch surface where necessary, with SwiftUI presentation. Hide glass, safe effects, guides and status elements during visual pattern evaluation. Restore brightness when leaving; do not force duration or high brightness if device is hot.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| DS-01 Solid color display | Render white, gray, black, red, green and blue individually at usable brightness. User confirms no visible lines, stuck pixels, tint or patches per color; each observation is retained. | G / Q |
| DS-02 Burn-in / uniformity | On gray/white, inspect keyboard/status bar ghosts, flicker and uneven tint. User observation; no automatic OLED defect detection from a screenshot. | G / F |
| DS-03 Brightness control | Move from low to moderate/high then back; user observes response and abnormal flicker. UIScreen brightness setting is not measured luminance. | G / Q |
| DS-04 True Tone | Guided Settings toggle where offered; observe effect and restore. Missing setting merits review; presence does not prove originality. | M / F |
| DS-05 Auto-brightness | Guided ambient-light change with setting enabled; observe whether response occurs. App does not read a privileged lux sensor. | G / F |
| DS-06 Touch coverage | Use an adaptive grid (pilot: 8 × 14) and actual/coalesced touch samples; never interpolate across missing events. Require 100% of reachable cells visited; highlight gaps for a targeted retry. Exclude reserved OS gesture zones; timeout alone remains unverified. | A / Q |
| DS-07 Multi-touch | Ask for two- and optionally five-finger interaction; record concurrent tracked touches, require target count only where model supports it; verify pinch and release. | A / F |
| DS-08 Drag / typing | Trace horizontal, vertical and diagonal paths; check repeated taps and keyboard/scroll interaction. User confirms no ghost touch or frequent dropout. | G / Q |
| DS-09 Island / status UI | On supported models, demonstrate timer or playback Live Activity, tap/long-press behavior where relevant; no claim to diagnose sensor cutout. | G / F |
| DS-10 Refresh behavior | Observe OS-reported maximum frame capability and animation smoothness on applicable display; not proof of physical Hz/ProMotion, absence on 60 Hz models normal. | G / F |

<!-- PAGE -->
# 9. Diagnostic catalog — cameras and illumination
Use AVFoundation with camera authorization and actual device discovery. A logical virtual camera may switch lenses or crop; do not claim that every zoom setting is a physical sensor. Test each supported physical rear camera separately where public capture APIs permit; otherwise guide native Camera testing.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| CA-01 Main rear | Capture fresh near and far subjects; capture completes, nonempty frame, user checks focus, color and clarity. | G / Q |
| CA-02 Ultra-wide | Discover supported ultra-wide device; capture wide scene and inspect corner blur, spots, fogging (normal lens distortion is not a fault). | G / Q |
| CA-03 Telephoto / crop | For physical telephoto, capture via available device; otherwise confirm 2× crop only if model supports it. User checks detail; no false absent-lens failure. | G / F |
| CA-04 Front camera | Capture fresh image with consent; preview and confirm focus, color and quality. Do not retain seller's face by default. | G / Q |
| CA-05 Autofocus | Use near/far targets, monitor focus adjustment where supported and user confirmation; fixed-focus cameras use a model-appropriate expectation. | G / F |
| CA-06 High-resolution / macro | Inspect native capture dimensions and macro switch on supported devices/modes. Validate selected mode and lighting; do not require 48 MP in every capture. | G / F |
| CA-07 Rear video | Record 5–10 s in supported format, verify file playable, expected resolution/frame-rate configuration and duration; user checks sound and stability. | G / Q |
| CA-08 Front video | Record and replay short clip, verify image and audio with permission; compare with AE/microphone behavior where available. | G / F |
| CA-09 Mode / quality | Guided Portrait, Night, slow-motion, Cinematic, Action or spatial modes if available; user confirms behavior in suitable scenes. | G / F |
| CA-10 Flash / torch / spots | Check torch availability/on-off, supported flash capture and blank matte wall for persistent spots. Stop if torch unavailable due to temperature. | G / F |

Use tightly scoped test media in app temporary storage and remove after evaluation unless user opts to save redacted evidence. Capture failures due to camera use by another process, permission or thermal pressure remain unverified; repeat under valid conditions.

<!-- PAGE -->
# 10. Diagnostic catalog — audio, biometrics and calls
Audio output and microphone signals are heavily influenced by route, volume, acoustic environment and accessory configuration. A simple waveform or level can establish capture presence, not each microphone's hardware health. No unsafe high-volume tests or recording of private conversations.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| AU-01 Playback | Play low-volume speech or calibrated short pattern over built-in route; user confirms audibility, clarity and no distortion. Record actual route. | G / Q |
| AU-02 Earpiece | Guided real call with consenting second phone, normal volume; both sides confirm intelligibility. No call recording. | X / Q |
| AU-03 Speakerphone | Switch during consenting call; confirm clear two-way speech. Record network context. | X / F |
| AU-04 Mic capture | AVAudioEngine/AVAudioRecorder records 3–5 s spoken test; valid audio frames above noise floor plus user playback confirmation. Silence/route mismatch triggers retry. | G / Q |
| AU-05 Front video mic | Review test clip audio in front-camera mode; audible and intelligible. Cannot guarantee separate physical mic selection. | G / F |
| AU-06 Rear video mic | Review rear clip audio; no obvious dropouts, muffling or distortion; actual routing may vary. | G / F |
| AU-07 Accessory route | Pair known-good earphones, verify routed playback, optional mic and reconnection; disconnect afterward with consent. | X / F |
| BI-01 Biometry availability | LAContext.canEvaluatePolicy for deviceOwnerAuthenticationWithBiometrics; record biometry type, not-enrolled/lockout/underlying error; pass only availability observation. | A / Q |
| BI-02 Biometry challenge | Seller runs biometric-only LAContext evaluation with consent; success demonstrates enrolled biometric auth in this session, not sensor provenance. No passcode fallback counted. | A / Q |
| BI-03 Post-reset enrollment | Buyer enrolls own Face ID/Touch ID after seller reset; successful unlock and repeat challenge where feasible. Pre-reset success is not buyer enrollment proof. | M / Q |

Do not reveal or retain biometric identifiers, images used for authentication, passcodes or account credentials. A failed/locked-out or not-enrolled biometric state needs follow-up before purchase, not an automatic hardware conclusion.

<!-- PAGE -->
# 11. Diagnostic catalog — sensors, controls and haptics
Core Motion, CoreLocation, UIDevice notifications, UIKit and Core Haptics provide observable behavior, not factory calibration or privileged system health. Sensor values must be sampled in a defined pose/movement and calibrated in pilot. Do not assume a stationary device signals failure.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| SN-01 Accelerometer | Sample at target 30–50 Hz for 3–5 s; stationary magnitude plausible relative to 1 g, tilt causes expected axis change. Pilot tolerances; record achieved rate. | A / Q |
| SN-02 Gyroscope | Observe stable near-zero at rest and changing angular velocity during user rotation; reject missing/nonfinite samples, retry if no movement. | A / F |
| SN-03 Magnetometer / compass | Away from magnets, compare directional movement and accuracy status. Core Motion/CoreLocation heading may be unavailable or uncalibrated. | G / F |
| SN-04 GPS / location | With permission outdoors, obtain fresh location and horizontalAccuracy ≥ 0; user verifies plausible position. No location stored by default; timeout/indoor uncertainty ≠ defect. | G / F |
| SN-05 Proximity | During known supported call or enabled UIDevice monitoring, cover/uncover sensor; observe expected near/far or display blanking. Restore monitoring afterward. | G / Q |
| SN-06 Rotation / wake | Guided orientation and tap/raise-to-wake behavior using model Settings and lock state; verify expected response, restore settings. | G / F |
| SN-07 Barometer | Where CMAltimeter supports relative altitude/pressure and permission, observe finite readings and changes if safely available; no absolute calibration claim. | A / O |
| CT-01 Side / volume / home | Guided lock/wake, volume change, Home where applicable; record each separate control. Public app cannot generally intercept every physical button. | G / Q |
| CT-02 Silent / Action | Check physical switch or configured Action button, as appropriate; user confirms resulting state/action; restore settings. | G / Q |
| CT-03 Camera Control | On equipped models test launch/capture, light press/swipe and Settings options. Remove obstructing case; unsupported control = N/A. | G / F |
| CT-04 Haptics | Play supported Core Haptics or system feedback; user confirms feel/no abnormal rattling; a playback call is not proof vibration occurred. | G / Q |

<!-- PAGE -->
# 12. Diagnostic catalog — connectivity
Separate radio availability from actual network data transfer. NWPathMonitor reports path properties, not RF strength or modem health. Use a small, controlled HTTPS endpoint or known network; no unlimited speed tests. Explain network prerequisites before judging failure.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| NW-01 Wi-Fi link | Connect trusted access point; path indicates Wi-Fi and small HTTPS request completes when requested. Timeout/offline server = unresolved. | A / Q |
| NW-02 Wi-Fi reconnect | User disconnects/reconnects with consent; path returns and controlled request works. Does not verify all bands/channels. | G / F |
| NW-03 Cellular data | Turn Wi-Fi off manually; path indicates cellular and small request succeeds. Record conditions, not carrier account data. | G / Q |
| NW-04 SIM / eSIM | Confirm exact regional model and buyer carrier support; test own SIM if allowed, optional eSIM if already provisioned. Do not enroll paid plans. | M / Q |
| NW-05 Calls / SMS | Place/receive calls and send/receive test SMS using consenting second device. Separate outcomes; never automatically send from app. | X / Q |
| NW-06 4G / 5G | User observes network service in area with compatible plan/coverage; optional network type if public API reports it. No guarantee of modem band coverage. | M / F |
| NW-07 Bluetooth | Discover known BLE peripheral using CoreBluetooth when applicable; connect/test data for BLE; separately guide headset audio route. Unknown devices excluded. | X / F |
| NW-08 Hotspot | With carrier support, connect buyer device to personal hotspot and load test page; unavailability due plan remains unverified. | X / F |
| NW-09 AirDrop | Transfer non-private test image to/from buyer device with consent using system share sheet; confirm both directions manually. | X / F |
| NW-10 NFC | Use known compatible NFC tag with Core NFC session and entitlement; successful read confirms tested tag protocol only. No payment credentials. | X / F |
| NW-11 UWB / Find My | Optional compatible accessory/authorized ecosystem workflow; confirm only tested function. Never track seller or access private Find My data. | X / O |

<!-- PAGE -->
# 13. Diagnostic catalog — battery, charging and ports
UIDevice battery monitoring exposes battery level and charging state, not guaranteed cycle count, serial, original capacity, condition or wattage. System Settings evidence is necessary for maximum capacity and cycles when supported. No unsupported or private APIs.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| BT-01 Charge level | Enable battery monitoring; record batteryLevel 0–1 converted to % when valid; unknown value = unverified. Restore monitoring afterward. | A / Q |
| BT-02 Maximum capacity | Guide Settings > Battery > Battery Health (label may vary); enter observed %, optional screenshot after redaction. Record seller claim separately. | M / Q |
| BT-03 Cycle count | Read Settings value where model/iOS supports it; validate nonnegative integer. Unknown = unverified, not zero. | M / F |
| BT-04 Battery dates | Where available record manufacture and first-use dates; inconsistent sequence or seller history prompts review, not automatic fraud claim. | M / F |
| BT-05 Service / part warning | Record exact battery service, unknown part, unable-to-verify or Finish Repair status. Warning/critical review per policy. | M / Q |
| BT-06 Ordinary-use behavior | Observe battery percentage before/after routine mixed use, sudden drops/shutdowns or unusual heating; no health estimate from short consumption. | G / F |
| BT-07 Wired charging | Connect known-good charger/cable; state changes to charging/full when expected. Account for charge limits, optimized charging and full battery. | G / Q |
| BT-08 Connection stability | Observe charge state for bounded 30–60 s; gently reconnect normally. Intermittence after alternate known-good cable = warning/fail. Never wiggle aggressively. | G / F |
| BT-09 USB data | Buyer Mac sees unlocked device in Finder using trusted data cable; seller controls Trust/passcode. Confirm enumeration and stable reconnection; no sync/backup. | X / F |
| BT-10 Wireless charging | Test MagSafe/Qi/Qi2 with compatible pad where supported. Confirm observed charging; UIDevice cannot identify precise wireless method or wattage. | X / F |
| BT-11 Thermal state | ProcessInfo.thermalState sampled before/during tests; elevated state = caution/stop per runner policy; no Celsius or internal thermal-sensor claim. | A / Q |
| BT-12 Mac comparison | Optional authorized tool reads available battery values; compare actual readings/date and investigate discrepancies. Not proof of originality. | X / O |

<!-- PAGE -->
# 14. Diagnostic catalog — stability, official checks and handover
Stability checks indicate only observed behavior during a bounded session. Avoid intentional thermal stress. Stop when serious/critical thermal state, low battery, abnormal heat, swelling or repeated crashes occur; no endurance or guaranteed device lifetime claim.

| ID / check | Procedure and acceptance criteria | Type / depth |
|---|---|---|
| ST-01 Storage available | Query documented volume capacity where supported; record available storage with units. Compare capacity claims with Settings separately. Do not fill device disk. | A / F |
| ST-02 Short workload | Run bounded CPU/graphics exercise (target 5–10 s), record completion/time and thermal state. No fail based on cross-model benchmark until validated. | A / F |
| ST-03 Mixed usage | Optional 10–20 min normal camera/playback/network use, record interruption, shutdown, thermal state and battery delta; no deliberate overheating. | G / O |
| ST-04 Restart / boot | With owner approval, restart normally and repeat essential checks. Resume session from storage. No forced restart unless appropriate troubleshooting. | M / O |
| ST-05 Panic logs | Owner opens Analytics Data in Settings and notes repeated recent panic-full entries. Do not parse all logs or diagnose board from keywords; missing logs after reset prove nothing. | M / F |
| ST-06 Official diagnostics | Open [Apple Self Service Repair](https://support.apple.com/self-service-repair) on a second device when offered; owner follows current instructions. Capture actual suite outcomes/date or mark unverified. | X / O |
| HO-01 Seller release | Seller authorizes transfer and independently signs out/turns off Find My, after backup. Do not ask for credentials or disable security without owner action. | M / Q |
| HO-02 Erase consent | Export before erase, then seller initiates Settings erase after backup/approval. No destructive automatic workflow. | M / Q |
| HO-03 Online activation | Buyer observes setup with connectivity; no previous owner Apple Account requirement or unexpected Activation Lock. If present, stop purchase. | M / Q |
| HO-04 Remote management | During setup, observe unexpected Remote Management/org enrollment. If unresolved, pause payment. | M / Q |
| HO-05 Post-reset retest | Confirm actual device identity, buyer biometry, calls/data, Wi-Fi, display, camera and charging; repeat on-device tests where feasible. | M / Q |
| HO-06 Transaction record | Buyer verifies disclosed condition, agreed price, invoice/receipt, return/testing window and seller handover. Do not store sensitive paperwork by default. | M / Q |

A pre-reset report and post-reset handover confirmation must remain distinct: erasing the inspected device deletes its local app/session. Export the pre-reset report to buyer storage and use a separate companion/manual record after reset. Never infer continuity from a report ID alone.

<!-- PAGE -->
# 15. Risk engine and decision rules
Do not present an opaque health percentage or likelihood of fraud. Report observed outcomes, coverage and a transparent recommendation. Every verdict includes its triggering test IDs, evidence source, reason and next action. Risk rules are versioned and deterministic; user cannot override a critical failure by changing cosmetic grade.

| Rule order | Verdict / behavior |
|---|---|
| 1. Safety stop | PH-09 detects suspected damage, severe abnormal heat, or serious/critical thermal state during active tests: stop resources immediately; display stop testing/seek service. Do not continue until safe conditions are established. |
| 2. Do not proceed | Confirmed lost/stolen/blocked device, unresolved Activation Lock or unexpected organization enrollment, incompatible carrier restriction for buyer, or confirmed major function failure (e.g., defective touch, required biometrics, repeated shutdown). |
| 3. Pause / investigate | Critical checks missing, refused, conflicting or ambiguous, suspected damage, unknown/unfinished component repair, unexplained ownership/identity inconsistency, repeated panic reports, serious battery warning. State what would resolve it. |
| 4. Review / negotiate | Critical checks resolved without blockers but noncritical failures, disclosed repairs, cosmetic damage, lower observed battery capacity or accessory tests remain. Show cost/risk context without unverified price estimates. |
| 5. No issue found in tested scope | All applicable critical items passed with their required evidence, handover confirmed, no unresolved adverse findings. Clearly list remaining optional/unverified results. Never label certified genuine. |

### Critical check policy (default buyer profile)
Critical: ID-01–04, ID-06–09, PH-09, DS-01/06/08, CA-01/04, AU-02/04, BI-02 when applicable, NW-03/04/05, BT-05/07, HO-01–05. Seller-declared-only evidence cannot resolve ownership, lost/stolen or Activation Lock. Official lookup unavailable = unresolved; user can still save a partial report. Configure additional critical checks according to buyer needs without silently downgrading mandatory safety/ownership checks. A confirmed documented replacement can be acceptable but is never represented as “all original.”

### Coverage and recommendation example (illustrative)
65 eligible planned checks, 48 pass, 3 fail, 4 warning, 10 unverified. Coverage = (pass + fail + warning) / eligible = 55 / 65 = 84.6% (not probability of health). If one of the 10 unverified checks is online activation, verdict is **Pause: do not pay until activation is verified**, even if every automated result passed. Not-applicable checks are excluded; optional checks not chosen are listed separately. Track count of model-applicable tests not selected in report scope so a Quick report cannot look equivalent to Full.

### Acceptance conditions
Given a critical failed result, verdict cannot be green. Given inconsistent evidence, show both attempts and required follow-up. Given permission denial, the test result is unverified, not fail. Given a required check is N/A only because a model feature is genuinely absent, no penalty. Report generation uses a fixed snapshot and version of rules; reinspection generates a new snapshot.

<!-- PAGE -->
# 16. Evidence and reporting requirements
### Evidence model and source levels
| Source | Meaning / limitations |
|---|---|
| APP_OBSERVED | Public-API output or deterministic in-app counter, with actual device, protocol, context and time. Confirms only objective measured condition. |
| BUYER_OBSERVED | User judgment from guided testing or physical observation; potentially mistaken or manipulated. |
| SETTINGS_OBSERVED | Buyer-confirmed value or user-imported redacted screenshot of Settings; provenance is not cryptographically authenticated. OCR is extraction only. |
| EXTERNAL_OBSERVED | Buyer-entered result from official lookup, service or accessory; preserve provider, date and exact status; no unsupported official integration claim. |
| SELLER_DECLARED | Claim only; retain separately as unverified unless independently supported. |

### Report content and interaction
- Header: report UUID, test start/end timestamp with timezone, app version, OS/model, plan/version, masked identifier if authorized, source and inspection context (before or after handover).
- Executive summary: risk verdict and next steps, required checks unresolved, per-category results, coverage and selected plan. State observed limitations prominently.
- Detailed results: one row per test ID, title, attempt status, method, measured value/unit if present, user observation, source, reason, timestamp and optional redacted evidence. Include N/A and unverified reasons; no hidden fail rows.
- Physical condition and repair evidence: separate from automated functionality. Warranty/coverage and price are user-entered or time-bounded external evidence.
- Export PDF via local PDF generation (UIKit/UIGraphicsPDFRenderer or equivalent reviewed implementation); support system share sheet, accessible on-device equivalent and export error/retry. Report preview lets buyer remove optional evidence/identifiers before sharing.
- Export before erase to buyer-controlled Files/device. Exported files remain outside app after app deletion; explain this to user. Report cannot automatically link to a post-reset inspection without buyer confirmation.

### P1 — report integrity and device passport
Optional backend creates a signed report digest, random public token/QR and expiration/revocation. QR page displays exact signed snapshot, issued time and clear scope; signing proves snapshot integrity, not hardware authenticity, truthful observations or continued device condition. Revoke and expire links; never make identifiers or personal media public. Use Apple App Attest only as a server-side app-instance integrity signal where supported, not a device-ownership/IMEI proof. An offline PDF without server signature is marked locally generated, not tamper-proof.

<!-- PAGE -->
# 17. System architecture and native technology
**Recommendation: build local-first SwiftUI before introducing FastAPI.** Start with versioned data models and protocols; hardware-specific code must run on physical devices. A backend is not required to make the MVP diagnostic tests work.

| Layer/module | Responsibilities |
|---|---|
| AppShell / DesignSystem | Navigation, theme tokens, native materials, accessibility, shared controls, capability-based feature flags. |
| Features / Inspect | New session, scope selection, preflight, grouped test steps, resume, results and handover. |
| DiagnosticsCore | TestDefinition registry, plan builder, TestRunner actor/state machine, result evaluation, cancellation/time limits and resource coordination. |
| HardwareAdapters | Abstracted DisplayTouch, Camera, Audio, Biometry, Motion, Location, Network, Battery, Bluetooth, NFC and UIKit bridges; inject mocks for unit/UI test only. |
| Evidence / RiskEngine | Data validation/redaction, attempt provenance, deterministic policy evaluation, immutable report snapshot. |
| Persistence / Export | SwiftData (iOS 17+) or compatible local persistence selected by deployment target; atomic writes, migrations, protected files, PDF generation. |
| Backend (P1) | FastAPI, PostgreSQL, encrypted object storage only if report sharing/evidence sync is opted in; signed receipt/QR, deletion/revocation, optional account auth. |

### Public framework mapping
| Requirement | Framework / strategy |
|---|---|
| Touch, screen, device battery | SwiftUI + UIKit/UITouch, UIScreen, UIDevice battery monitoring; guide visual checks. |
| Camera and voice | AVFoundation and AVAudioEngine/AVAudioSession; capture only consented test content; validate configured capture settings and the actual audio route. |
| Biometrics, motion, location | LocalAuthentication, CoreMotion, CoreLocation; handle availability and authorization explicitly. |
| Connectivity | Network (NWPathMonitor), URLSession, CoreBluetooth, CoreNFC (appropriate entitlement), ShareLink; native system workflows for calls/SIM. |
| Haptics, thermal, reports | Core Haptics, ProcessInfo thermalState, UIKit PDF rendering, FileManager with data protection. |

**Architecture boundaries:** `View → Feature model → Runner → Adapter → Observation → Evaluation → Result store → Risk engine → Report snapshot`. UI cannot directly mark an automatic result passed. All production adapters use public APIs only. Never ship jailbreak tools, private IOKit device queries, hidden diagnostic APIs, MDM profiles or unsupported identifier extraction. Hide experimental capabilities behind development-only flags and validate SDK availability with compile-time guards.

<!-- PAGE -->
# 18. Data contracts and backend integration
Suggested persistent entities (UUID keys unless noted). Use typed enums and units; keep async work outside main actor except UI mutation. Store evidence as opaque references; do not stringify entire logs or hardware payloads into analytics.

| Entity | Core fields |
|---|---|
| InspectionSession | id, modelKey, osVersion, capabilityRegistryVersion, appBuild, planType, createdAt, updatedAt, phase, status, consentVersion, optional askingPrice/currency, masked identity, handoverState. |
| TestDefinition | stable testId, definitionVersion, name, category, mode, depth, severity, applicability predicate, prerequisites, timeout, evaluationRuleId, privacyClass, instructionKey. |
| TestAttempt | id, sessionId, testId, definitionVersion, startedAt, finishedAt, durationMs, outcome, reasonCode, observations, evidenceIds, conditions, source, retryOf, appBuild. |
| Observation | key, typed value, unit, sampleCount, observedAt, method, confidenceQualifier, conditions. Omit raw streams unless explicitly required and consented. |
| EvidenceItem | id, sessionId, source, mediaType, localProtectedPath or redacted value, createdAt, hash, consent, retentionPolicy, redactionState. |
| RulePolicy | policyVersion, requiredTestIds, severity mapping, decision logic. Store policy with each snapshot for reproducibility. |
| ReportSnapshot | id, sessionId, generatedAt, scope, verdict, reasons, coverageNumerator/Denominator, attemptIds, policyVersion, redactionProfile, contentDigest; optional signed token. |

### Test adapter contract (conceptual)
`supports(capabilities) → available/absent/unknown`; `prepare(context) → ready/blocked`; `execute(context) → async observations or error`; `evaluate(observations, rule) → typed outcome`; `cleanup()` always runs. Separate observed value from classification. Persist before advancing. Unit tests use fake adapters and controlled clocks; hardware result fixtures cannot enter production reports.

### Optional P1 API (subject to review)
| Endpoint | Requirement |
|---|---|
| POST /v1/reports | Auth/opt-in, validate schema/version and payload size, idempotency key, store minimal redacted immutable snapshot and digest. Return report ID and signature. |
| GET /v1/reports/{id} | Owner-only authenticated access; enforce object-level authorization and audit. |
| POST /v1/reports/{id}/share | Owner creates limited-expiry opaque share token; revocable and rate-limited. |
| GET /v1/verify/{token} | Return redacted snapshot and integrity status; no public raw identifiers, enforce expiry/revocation. |
| DELETE /v1/reports/{id} | Authorized deletion; revoke sharing, purge evidence under published retention process. |

Only send redacted opted-in payloads over TLS. Local inspections and export must work with no backend. Retry sync with bounded backoff and user-visible state; never block local test completion on network errors.

<!-- PAGE -->
# 19. Non-functional, privacy and optimization requirements
| Area | Proposed acceptance target for release |
|---|---|
| Responsiveness | On baseline real device, cold launch to usable Home p95 ≤ 2.5 s; local interactions p95 ≤ 150 ms measured by signposts. Treat as target, benchmark under defined conditions. |
| Test timing | Quick 5–8 min active median; Full 20–30 min active median, excluding external steps, reset and optional stability. Group color/touch, camera/photo-video, audio and network checks to avoid repeated setup. |
| Resource use | One capture session at a time; sample motion ≤ 50 Hz unless proven needed; bounded buffers; stop observers immediately on exit/background; no persistent camera/mic/location monitoring. |
| Thermal & battery | Prefer nominal/fair thermal state; pause heavy tests at serious, stop active workload at critical or unsafe observations. No deliberately induced overheating, battery drain or background stress. |
| Offline resilience | Local evidence/runner/report available offline; network-only checks degrade to unverified. Save each attempt and resume after termination or OS interruption. |
| Storage | Cap temporary clips (target ≤ 15 s each in normal profile) and sample buffers; delete on completion/cancel by default, warn for low disk. Keep reports small unless media explicitly retained. |
| Reliability | Zero false-pass outcomes in known blocked/denied/missing-evidence fixtures; zero open critical crashes or report loss bugs. Test interrupted attempts and migration on all supported OS families. |
| Accessibility | VoiceOver, large accessibility fonts, minimum target sizes, accessible status labels, non-color encoding, high contrast, motion/transparency alternatives; verify on small and large screens. |

### Permission and privacy requirements
Camera: fresh test media only; Microphone: short spoken test only; Location: When In Use and approximate where sufficient, do not persist coordinates by default; Bluetooth: known peripheral only; Face ID usage description: functional challenge only; NFC tags: entitlement plus user-started session if supported. Request just in time; explain reason, handle denied/restricted, offer skip and supported Settings route. Avoid Contacts, SMS, photo-library-wide and background location permission. Use system picker for optional evidence.

Local-only by default; no ads, tracking or fingerprinting SDK. Protect sensitive local files with iOS Data Protection and credentials with Keychain where relevant. Redact serial/IMEI, receipts, seller name and faces before export. Do not store seller passcodes, Apple Account credentials, full device identifiers or private logs. Offer delete-all and per-report deletion. No raw identifiers in crash analytics; opt-in diagnostics minimal. Review App Store privacy disclosures, usage descriptions, required-reason API privacy manifest and retention policy before submission. Do not claim Apple authorization, warranty or official certification. No public-app proof of internal board history, water resistance, component serial authenticity, exact battery wattage or storage endurance.

<!-- PAGE -->
# 20. Verification strategy and acceptance test matrix
Real hardware validation is mandatory. Simulator covers views, mocked states and deterministic logic, not hardware conclusions. Build a small consented lab: known-good iPhone 15/16, older supported device, Pro variant, and devices with known faults or documented repairs where safely available. Compare functional results with qualified technician/official results when possible; do not simulate defects by damaging phones.

| QA ID | Scenario / release acceptance |
|---|---|
| QA-01 | Known-good hardware: applicable tests reach expected observation consistently; no unsupported features misclassified. Compare three repeated sessions under equivalent conditions. |
| QA-02 | Known touch dead zone: DS-06 highlights missing reachable cells; retest preserves prior attempt. Verify edge exclusions and assistive exit. |
| QA-03 | Camera or mic denied/restricted: no crash or pass; show unverified and permission explanation; other independent tests continue. |
| QA-04 | Face ID locked/no enrollment: record exact normalized state; no passcode success interpreted as biometric pass. |
| QA-05 | Wi-Fi endpoint offline, weak signal, no SIM or BLE accessory: report unverified with reason; retry with known conditions, not automatic hardware fault. |
| QA-06 | Missing parts-history/cycle count, conflicting seller claim, reported blocked IMEI, Activation Lock or Remote Management: distinct evidence states and correct risk gate. |
| QA-07 | iPhone SE vs 15 vs 16 vs Pro: correct model registry, switch/Action/Camera Control/lens/Touch ID/connector selection; unknown model remains unknown. |
| QA-08 | App killed mid-test, backgrounded, incoming call, session interruption: resource cleanup, persisted completed attempt and resumable unfinished state. |
| QA-09 | Serious/critical simulated thermal state and unsafe physical observation: heavy suite paused/stopped; no continued workload or normal verdict. |
| QA-10 | Report with critical fail plus high coverage remains blocked; missing required ownership remains pause; N/A excluded, selected scope and optional omissions visible. |
| QA-11 | Report export, redaction, erase handoff and local deletion: PDF opens with all findings; identifiers masked, no private content, exported copy survives on buyer storage. |
| QA-12 | Light/dark, small phone, iPad viewer, accessibility fonts and VoiceOver: no clipping, no hidden action, readable labels and correct glass fallback. |

### Measurement and tuning discipline
For each automated test define known-good/known-fault comparison, sample interval, units, warmup, validity rule and retry policy. Measure false-pass/false-fail/unverified rates separately. Do not ship numerical quality thresholds until validated across relevant models and conditions; keep versioned configuration and regression fixtures. Run instruments for CPU, memory, energy, leaks, startup and UI stalls on baseline hardware. Document failures and limitations honestly.

<!-- PAGE -->
# 21. Implementation plan and definition of done
The following sprint sequence is a proposed order, not a committed delivery estimate. A two-person team can split native iOS and product/QA/backend responsibilities; if only one developer is available, complete each vertical slice before expansion.

| Milestone | Deliverables and exit gate |
|---|---|
| M0 — foundation | Xcode project/targets, local repository review, decision on deployment target, capability registry prototype, native design tokens, report/risk domain models. Exit: builds on real iPhone and simulator. |
| M1 — vertical slice | Home → consent → plan → DS-06 touch test → persisted attempt → result → PDF. Include skip, retry, interruption, fixture rejection. Exit: first end-to-end real-device inspection. |
| M2 — core adapters | Battery state, thermal state, biometric availability/challenge, basic camera/audio, connectivity and motion. Exit: each adapter has public-API proof, availability/error handling and real-device QA. |
| M3 — guided purchase | Physical, identity/parts/battery Settings, external checks, controls, model scripts, ownership and pre-/post-reset flow. Exit: seller/buyer dry run completed without data loss. |
| M4 — full workflow | Expand validated Full tests, capability-aware plan, risk gates, evidence redaction, accessibility, polish, exports and regression QA. Exit: metrics and release matrix reviewed; no fabricated results. |
| M5 — TestFlight / release | Pilot with consenting buyers/dealers, revise timing and thresholds, privacy review, App Store copy/screenshots, crash and feedback triage. Exit: signed-off P0 test list and coverage limitations. |
| M6 — optional P1/P2 | Only after pilot: OCR with explicit confirmation, share verification, optional backend, macOS companion investigation and dealer workflow; validate demand and cost first. |

### First work items for Codex / Xcode
- Inspect existing iMetrics repository, build and document current targets/dependencies; do not overwrite working code or assume its architecture. Identify SDK and deployment target.
- Establish `DiagnosticsCore`, typed definitions/outcomes, plan builder and fake adapters; write rule-engine unit tests for all risk-gate scenarios before adding UI.
- Implement touch test as first real adapter using a deterministic reachable-grid rule. Build original design primitives and the inspection runner with no mocked production pass states.
- Validate on physical hardware; instrument performance and document expected observations before implementing additional adapters. Implement report and persistence early to catch interruption and reset risks.

### Definition of done per feature
Requirement ID linked to code and QA; implemented via approved public APIs; capability/permission/timeout/cancellation handling; real-device evidence; accessibility; no misleading claims; tested persistence and report rendering; resource cleanup; privacy disclosure; documented limitation and reviewer sign-off. No “100% genuine” or “Apple certified” language unless a separately authorized and verified basis exists.

<!-- PAGE -->
# 22. Reference register and unresolved decisions
### Design references reviewed for this specification
- [Dribbble: iOS 27 design gallery](https://dribbble.com/tags/ios27) and [Dribbble: iOS app design gallery](https://dribbble.com/tags/ios-app-design), viewed 20 December 2026. See specific concepts in section 3. These are aesthetic inspirations, not official platform specifications or licensed UI assets.

### Internal product sources
- Previous iPhone 15 Pre-Purchase Inspection Report (8 pages): identity, physical condition, battery, display, cameras, audio, networking, charging, Mac/official diagnostics and handover.
- Previous iPhone 16 Pre-Purchase Inspection Report (9 pages): model-specific controls, macro, network capabilities, ownership and complete handover checklist. These two existing inspection reports were reviewed and converted into the catalog; purchase-specific price assumptions were excluded.

### Apple developer references for implementation review
The references below are official entry points, not a claim that every API or regional service is currently available for every model. Validate specific signatures, entitlements, availability and restrictions in the installed SDK and official documentation before enabling each test.
- [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) — design, accessibility, native controls and materials.
- [App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) — public APIs, truthful claims and privacy.
- [SwiftUI](https://developer.apple.com/documentation/swiftui), [UIKit](https://developer.apple.com/documentation/uikit), [AVFoundation](https://developer.apple.com/documentation/avfoundation), [LocalAuthentication](https://developer.apple.com/documentation/localauthentication).
- [Core Motion](https://developer.apple.com/documentation/coremotion), [Core Location](https://developer.apple.com/documentation/corelocation), [Network](https://developer.apple.com/documentation/network), [Core Bluetooth](https://developer.apple.com/documentation/corebluetooth), [Core NFC](https://developer.apple.com/documentation/corenfc), [Core Haptics](https://developer.apple.com/documentation/corehaptics).
- [Apple Support](https://support.apple.com/) — current model-specific specs, battery health, parts history, Activation Lock and supported official diagnostic processes. External lookup availability and Apple documentation contents were not independently live-verified for this specification.

### Decisions to validate before release
| Decision | Proposed baseline / validation needed |
|---|---|
| Supported models and OS | iPhone 15/16 as first validated families; iOS 17 minimum proposed. Check actual SDK, real-device results and demand before final list. |
| Timing and validity | Pilot Quick/Full duration and each threshold; determine required accessories and test coverage. |
| Evidence and business model | Local report free of account dependency; choose pricing, retention and optional sharing only after buyer/dealer research. |
| Official integration | No claimed Apple diagnostic API access or official authorization; obtain written permission and supported integration terms if pursuing partners. |

**Release standard:** the product is useful precisely because it clearly identifies what is working, what is not working, and what has not been verified.
