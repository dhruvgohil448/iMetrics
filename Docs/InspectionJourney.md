# Inspection journey

The Debug pilot helps a buyer answer three questions at each step. What am I checking? What should I do next? What will be saved?

## Saving a manual checklist

Saving is off by default. On your own iPhone, enable Save progress on this iPhone before answering. Each response updates a protected, backup-excluded draft for that stage. From Review notes choose Done to return home. Choose the other stage to start a separate draft or view its saved notes. Both stages require their own saving choice. Deletion affects only the selected stage. When both drafts exist, Home initially shows Before purchase. Confirm permission and device identity again before continuing. A safety stop reopens for review only. Share before clearing the draft or resetting the device. Consent and Apple credentials are never stored in the draft.

### Returning to a saved checklist

Home puts the current draft first. Each filled segment represents a response, including a skip. The summary still counts skips as unchecked. A warning takes precedence over progress. A stopped draft opens in review only. The other stage shows its own saved summary or offers to start separately. The trash button asks for confirmation and names the selected stage.

## Interactive checklist

Use the lock in the Home toolbar for privacy and the profile icon for Premium and account settings. On Home, tap or swipe the phone to turn it over. Drag sideways to tilt it. Tap **Preview purchase checks** to see the checklist before entering any answers. Choose **Before purchase** to review ownership and condition or **After reset** to check activation and handover. The preview replaces the illustration and leaves the start buttons available. At accessibility text sizes and in compact landscape, Home prioritizes the controls and hides the drawing. This is a generic drawing and makes no claim about the inspected device. The artwork switches sides without rotation when Reduce Motion is on.

| Front | Back | Preview |
|---|---|---|
| ![Front](Preview/ChecklistHome.png) | ![Back](Preview/ChecklistBack.png) | ![Preview](Preview/ScopePreview.png) |

| Larger text | Saved draft | Filtered notes |
|---|---|---|
| ![Larger text](Preview/LargeHome.png) | ![Draft](Preview/SavedDraft.png) | ![Concerns](Preview/ConcernFilter.png) |

Each card uses the full width for instructions. The icon identifies the task and never indicates a result. See the activation step on [iPhone 17e](Preview/ReleaseActivationStep.png) and [iPhone Duo](Preview/DuoActivationStep.png).

Tap any numbered circle to review a question. The outline marks the current step. An eye means the buyer recorded an observation, a triangle marks a concern and a forward symbol marks a skip. The count includes all responses, including skips. None of these symbols verifies a component. Changing a response takes you to the next unanswered question. A critical concern opens review immediately.

Review notes groups concerns and unchecked items without changing exports. A skipped question is marked Skipped. A question with no answer is marked Unanswered. Editing a row returns to the selected filter. Text and PDF exports preserve both labels. Continue checklist opens the first unanswered question. After every question has a response, Revisit skipped check offers the first skip. Answering or skipping again returns to review. Sharing is always optional. A critical warning takes priority over Continue, and a safety stop locks all edits.

### Before reset

When every pre-purchase response is Observed, the review offers Before reset. It explains how to open a saved copy on another device and keeps backup, seller release and erase consent with the owner. The guide is read-only. Opening it or sharing notes records no completion. Text and PDF exports label the instructions as guidance. A concern, skip, unanswered question or safety stop removes the guide. After reset always starts a separate record.

The checklist follows Reduce Motion. The Debug simulator regression test forces that path while tapping back to an earlier answer. Test VoiceOver focus, swipe navigation and motion preferences on a physical device before release.

[View the checklist after two answers](Preview/ChecklistTrail.png)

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

## Full-screen checks

Choose **Display colors** and select a color. Inspect the visible panel, including the edges. Tap to return and record your observation. The app cannot inspect individual physical pixels for you.

Choose **Start touch check** and trace the 8 × 14 grid. Tap the arrow to move the controls to the opposite edge. White marks show recent touch samples. A filled cell means iOS delivered at least one sample there. Empty cells remain gaps, even between two visited cells. Pause to review or retry. System gestures can interrupt a trace, and camera cutouts and rounded corners are outside the usable panel.

![Simulator grid with four edge cells sampled and controls moved down](Preview/FullScreenGrid.png)
