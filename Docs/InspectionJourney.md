# Inspection journey

The Debug pilot helps a buyer answer three questions at each step. What am I checking? What should I do next? What will be saved?

## Current flow

| Starting point | Buyer action | Where the app returns |
|---|---|---|
| Launch | Start Quick or choose Full on Home | Setup. The optional Welcome tour is in Settings |
| Home | Choose a plan | Owner permission, purpose and optional details |
| Setup | Choose a trusted Wi-Fi network or second phone as available equipment | The same setup screen with the selections retained |
| Setup or Safety | Open Home or Reports, then tap Inspect or Continue setup | The same step with the same draft while the app remains open |
| Safety | Switch plans from Home | Owner permission again, retaining the entered details |
| Setup or Safety | Confirm Discard setup | Home, with the draft cleared |
| Safety | Report a hazard | Results, with active checks blocked |
| Safety | Confirm no danger observed | Saved inspection with the first question or review of an existing concern |
| Buying | Compare listing, ask for ownership evidence and inspect glass | Touch introduction. A warning opens review |
| My phone | Inspect front, back and frame | Touch introduction. The guide omits purchase identity questions |
| Opening questions | Open All checks, then Back to first checks | First unanswered question until other checks are recorded. Skips stay unverified |
| Touch after opening questions | Pause, finish or skip | Saved coverage remains unverified. Retry touch, check display colors or review results. Safety stops take priority |
| Inspect | Pause the walkthrough | Continue guided checks opens the first unanswered question. Revisit skips under Guided checks → Skipped |
| Device checks | Save a routine observation | The current page stays open. A warning or safety stop opens Results |
| Camera | Return after reviewing a lens | The picker starts on the next unreviewed physical lens. Main rear always starts with the near shot |
| Mic & speaker or Battery & device | Return after the first observation | The tile suggests the remaining tool. Capture and playback still require an explicit tap |
| Connectivity | Select Wi-Fi or Cellular, adjust Settings with permission, then return | The same sheet while the app remains open. It checks the route again and clears the old request |
| Connectivity | Save an observation | The saved message appears after the local write. Continue to cellular switches modes without closing the sheet |
| Buyer inspection | Open Handover guide below Review inspection plan | Review the pre-reset steps, then preview the report and separate manual worksheet. Return to the guide with Done |
| Reports | Inspect an archived report | Read-only report. Return to Inspect for the active session |
| Active inspection | Relaunch after interruption | Home → Resume inspection. Saved attempts remain available. An unfinished capture cannot earn a pass |

Setup is in memory until safety preflight creates the session. If iOS terminates the app in Settings, reopen the saved inspection and choose Connectivity. It selects the first available route without a recorded observation. It never repeats an internet request automatically.

## Next improvements

1. **Returning to hardware checks.** Test the suggested tool order on real devices with missing accessories, skipped checks and multiple camera configurations.
2. **Leaving for Settings.** Give each Settings guide a short path, a reminder of the original setting to restore and a return prompt. Never launch an undocumented Settings URL. Keep the pending question separate from a saved answer.
3. **Moving between displays.** Preserve the selected inspection across rotation and display changes. Stop captures when geometry changes and ask the buyer which display to retry. Never combine samples across displays.
4. **Handover.** Dry-run the worksheet on buyer-controlled storage with a second device. Verify that every item is visible and that buyers can distinguish blank fields from inspection outcomes. No electronic transfer of answers or automatic matching is implemented.

## Acceptance checks

- Verify setup, plan changes, draft discard, permission and safety stops on small phones, iPhone Duo and accessibility text sizes.
- Verify returning from Settings with unchanged, changed and unavailable routes, including after a timeout. A previous response must never be attributed to a new route.
- Verify no request on entry, on selection, after resume or on a simulator. Show the endpoint host before a deliberate request.
- Check the last action is reachable by scrolling and VoiceOver, including with Reduce Transparency enabled.
- Confirm that a failed write has a retry path, a skip stays unverified and stopping a test never automatically starts another.
