# iMetrics App Review checklist

Release offers manual checklists on iPhone and a PDF viewer on iPad. The staging backend is deployed. Production deployment, Apple configuration, privacy publication and physical validation remain outstanding. Recheck the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) against the signed archive and the final store listing.

## Store configuration

- Keep the app free to download. Local checklists and plain-text sharing require no sign-in. Premium adds formatted buyer-note PDFs. The iPad viewer offers no purchases.
- Confirm the publisher team and bundle ID before registering the app. The project currently uses `com.SwiftUI-Login.app.iMetrics`. Enable Sign in with Apple and In-App Purchase, obtain valid distribution signing assets and complete paid-app agreements, banking and tax setup.
- Create a non-consumable with ID `imetrics.premium.lifetime`. Set the India price to ₹99 in App Store Connect and confirm the actual storefront price. The app uses StoreKit’s localized display price. Submit the first in-app purchase with the app version and its review screenshot.
- Deploy the [account service](Server/README.md). The configured HTTPS endpoint is required for sign-in and new sales. Verify a fresh sign-in grants free access until slot 100. Sign-in is optional, so a buyer who chooses to buy without checking eligibility may pay. A purchase restores through Apple, independently of the promotional account.
- Verify the launch incentive with App Review. Explain how the free allocation works, how to test account deletion and how to test purchase and restoration, including after the first 100. Never bypass receipt verification or grant a production reviewer a fabricated purchase.
- Disclose the app-specific Apple user ID and linked account status for app functionality when the service is active. Verify the archive privacy report against the deployed backend and any infrastructure logs. Include deletion, revocation, backup retention, and the permanent aggregate promotion count in the hosted privacy policy.
- In Release, test Before purchase → owner consent → observations → Review notes → Share checklist. Open Premium & account for Apple sign-in, purchase, restore or deletion. Test cancellation, revoked credentials, pending payments, refunds, offline access and the share sheet on signed devices. Verify that no manual entry becomes a hardware pass.

## Release draft checks

- On a borrowed phone, leave saving off. Close and relaunch after answering a question. Confirm the checklist home contains no prior answers.
- On a personal phone, enable saving, answer a question and relaunch. Check that sharing from Home works offline and resuming requires fresh consent. Confirm the first unanswered question opens and previous answers are retained.
- Stop for safety, terminate and relaunch. Confirm only review and sharing are available for the stopped checklist. Delete notes and relaunch again. Confirm the other stage remains available with its own answers and safety state. When both drafts have been cleared, confirm Home offers a new checklist.
- Verify protected storage, backup exclusion, locked-device behavior and error recovery on a physical phone. Confirm clearing the checklist does not delete exported copies.

## Manual handover walkthrough

In a disposable review session, mark the seven Before purchase items Observed and open Before reset. Check that sharing is available and the two seller instructions are separate from observations. Go back, change any response to Not checked and verify the guide disappears. No actual sign-out, reset or purchase is required. After reset opens a separate record. The app cannot verify transfer or backup.

## Before enabling the inspection pilot in Release

- **Functionality (2.1, 4.2).** Ship a complete buyer journey, remove unfinished entries, check all three icon appearances on hardware and verify the experience on all supported device families. The target currently includes iPad. Verify the read-only PDF viewer in landscape, split-screen and with a keyboard on iPad. Give reviewers clear setup instructions, accessory requirements and a way to exercise the app without a seller’s private information.
- **Claims (2.3).** Describe the specific observations and limitations. Screenshots must match the shipping build. Do not imply official Apple approval, guaranteed ownership, complete fault detection or part authenticity. Keep skips, denials, missing equipment and simulator input unverified.
- **Public interfaces (2.5.1).** Check each adapter against the current SDK. Avoid private settings links, hidden hardware queries, fingerprinting and undocumented identifiers. A registry match only suggests an expected configuration. Never use identifiers to track a device.
- **Owner control (5.1).** Explain purpose before a system prompt. Keep unrelated checks available after a refusal. Require separate owner action for authentication. Use [biometric-only evaluation](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthenticationwithbiometrics) without collecting credentials. Restore monitoring and stop capture on cancel, dismissal, background and safety stops. Verify each on real devices, including system interruptions.
- **Permission strings.** Standard Debug supplies camera, microphone, motion, Face ID and Bluetooth descriptions. Managed Debug and internal QA add NFC and require NFC Tag Reading and Sign in with Apple. Before moving those features, include their descriptions in the shipping configuration. Validate entitlement provisioning, denial, restricted access and revocation. Keep recording indicators visible and avoid saving raw captures by default.
- **Privacy policy (5.1.1).** Publish a policy with the operator’s real contact details, data uses, sharing, retention, backups, deletion and revocation instructions. Link it from the app and App Store Connect. The local notice explains current behavior. A published policy link is still outstanding.
- **Privacy manifest.** The optional tour stores no preference. Release includes the manifest and excludes the diagnostic pilot. Re-audit all required-reason APIs, SDKs and data flows, generate the archive privacy report and reconcile it with [App Store privacy answers](https://developer.apple.com/app-store/app-privacy-details/).
- **Accessibility and trust.** Test large type, VoiceOver, Reduce Motion, Reduce Transparency, small displays and dark mode. Check that the user can pause, skip, revisit and delete without pressure. Count saved responses separately from evaluated checks. Verify that opening external resources never attaches inspection details to the URL.

## Evidence still needed

Record physical device model, iOS version, build, consent path, behavior on success, failure and cancellation, and cleanup for each adapter. Preserve only redacted QA evidence. A simulator run, unsigned build or capability flag cannot establish that hardware works or that App Review will approve the app.

## Reproducible archives

- Run `Tools/archive.sh internal --unsigned` to inspect an optimized pilot build on a Mac without distribution certificates. The internal configuration compiles the diagnostic pilot with its four permission strings. Confirm the display name is iMetrics QA.
- With valid Apple signing configured, `Tools/archive.sh internal` also exports an internal-only TestFlight package. Distribute only the exported internal package to authorized testers. Never upload the raw QA archive for public review. Internal exports set testFlightInternalTestingOnly. The script does not upload either build.
- Run `Tools/archive.sh release --unsigned` to inspect public packaging. The release gate reports missing service URLs and signing separately. An unsigned build cannot pass the distribution gate.
- Before signing, apply verified URLs with Tools/configure_services.py. Confirm the storefront price, current bundle identifier, agreements and Apple capabilities. Run `Tools/archive.sh release` for a signed archive. The checks do not replace physical QA or App Store Connect validation.
- Enter physical device evidence for QA-01 through QA-12 in the [device matrix](Docs/Store/DeviceQA.csv). Keep hardware features out of public builds until they meet the SRS. The [store draft](Docs/Store/Listing.md) reflects the manual checklist scope.
