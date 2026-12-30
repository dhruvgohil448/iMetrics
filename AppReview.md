# iMetrics App Review checklist

The current Release build is a development placeholder. Do not submit it. Recheck the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) against the signed archive and the final store listing.

## Before enabling the inspection pilot in Release

- **Functionality (2.1, 4.2).** Ship a complete buyer journey, remove unfinished entries, check all three icon appearances on hardware and verify the experience on all supported device families. The target currently includes iPad. Verify the read-only PDF viewer in landscape, split-screen and with a keyboard on iPad. Give reviewers clear setup instructions, accessory requirements and a way to exercise the app without a seller’s private information.
- **Claims (2.3).** Describe the specific observations and limitations. Screenshots must match the shipping build. Do not imply official Apple approval, guaranteed ownership, complete fault detection or part authenticity. Keep skips, denials, missing equipment and simulator input unverified.
- **Public interfaces (2.5.1).** Check each adapter against the current SDK. Avoid private settings links, hidden hardware queries, fingerprinting and undocumented identifiers. A registry match only suggests an expected configuration. Never use identifiers to track a device.
- **Owner control (5.1).** Explain purpose before a system prompt. Keep unrelated checks available after a refusal. Require separate owner action for authentication. Use [biometric-only evaluation](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthenticationwithbiometrics) without collecting credentials. Restore monitoring and stop capture on cancel, dismissal, background and safety stops. Verify each on real devices, including system interruptions.
- **Permission strings.** Debug currently supplies camera, microphone, motion and Face ID descriptions. Before moving those features, include their descriptions in the shipping configuration. Add Bluetooth and NFC descriptions and applicable capabilities only with corresponding features. Validate entitlement provisioning, denial, restricted access and revocation. Keep recording indicators visible and avoid saving raw captures by default.
- **Privacy policy (5.1.1).** Publish a policy with the operator’s real contact details, data uses, sharing, retention, backups, deletion and revocation instructions. Link it from the app and App Store Connect. The local notice explains current behavior. A published policy link is still outstanding.
- **Privacy manifest.** The optional tour stores no preference. Release excludes the pilot and its manifest. Re-audit all required-reason APIs, SDKs and data flows, generate the archive privacy report and reconcile it with [App Store privacy answers](https://developer.apple.com/app-store/app-privacy-details/).
- **Accessibility and trust.** Test large type, VoiceOver, Reduce Motion, Reduce Transparency, small displays and dark mode. Check that the user can pause, skip, revisit and delete without pressure. Count saved responses separately from evaluated checks. Verify that opening external resources never attaches inspection details to the URL.

## Evidence still needed

Record physical device model, iOS version, build, consent path, behavior on success, failure and cancellation, and cleanup for each adapter. Preserve only redacted QA evidence. A simulator run, unsigned build or capability flag cannot establish that hardware works or that App Review will approve the app.
