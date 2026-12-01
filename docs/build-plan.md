# Zusammen build plan

> **1.0 is the mixed plan decided November 30, 2026.** All seven features, plus Ask the Cook and PR #1's safety
> epic (report, block, delete everything; App Review 1.2 and 5.1.1(v)). See [reconcile-with-stage0.md](reconcile-with-stage0.md).

Phased milestones, 1.0 first (M0–M8). Each milestone becomes one or more roadmap items in the playbook's item format
(items.md) once Graham approves it; this file is the proposed shape. Acceptance criteria are written Given / When /
Then so each can map to a test in the PR's table. "Device check" means it needs a real iPhone (camera, CloudKit
sharing between two Apple Accounts, notifications).

**Already registered (do not create different values):** bundle ID `com.grahamdeno.zusammen`, iCloud container
`iCloud.com.grahamdeno.zusammen`, App Store Connect app "Zusammen: Family Recipes" (Apple ID 6841264968, SKU
`zusammen-ios`).

**Steps that can't be undone, still ahead:** App Group if it isn't already registered (⚠ M1, Graham's go), deploying
the CloudKit schema to Production (⚠ before TestFlight), any TestFlight upload (test build go). Each needs Graham's
go first.

---

## M0. Foundation

- XcodeGen `project.yml` (app, share extension placeholder, unit tests), iOS 26, iPhone only, portrait.
- Design tokens in Swift (`Color+Zusammen`, `Typography`), the primary/secondary button, back link, checklist row.
- Placeholder app icon (see design/logo-and-icon.md).
- `scripts/privacy_guard.py` with a self-test; `.github/workflows/build.yml` (guard, build, unit tests on a
  simulator, uploads nothing), added to the CLAUDE.md uploads table in the same PR.
- Contrast unit test over every token pair the app uses.

Acceptance:
- Given a fresh clone, when `xcodegen generate` and the documented `xcodebuild test` run, then the app builds and
  tests pass on an iPhone simulator.
- Given a file that adds `URLSession` outside `Services/WebImporter.swift`, when the guard runs, then CI fails.
- Given the token table, when the contrast test runs, then every pair used for text is ≥ 4.5:1 (large text ≥ 3:1),
  and forbidden pairs (gold or cream/white on gold as button text, gold text on cream, pine text on hearth) are
  not used anywhere.
- Given the app at AX5, when the placeholder Home opens, then nothing clips.

## M1. Family circle

⚠ The CloudKit container is already registered. Device testing still needs the App Group if it isn't already
  registered (Graham's go before creating it).

- Welcome, iCloud check, Create or join, Your name, Invite sent, Notifications (permission), Family, Invite,
  Settings (leave, about).
- `PersistenceController` with private and shared stores; `FamilySharing` (create share, accept, list participants,
  remove participant, leave).

Acceptance:
- Given iCloud is signed out, when the app opens, then the iCloud check explains in plain words how to turn it on,
  and nothing crashes.
- Given person A creates a family, when A sends an invite through Messages and B taps it, then B sees the family
  name and A in the Family screen (device check, two Apple Accounts).
- Given B leaves, when A opens Family, then B is shown as having left and B no longer sees the family.
- Given an invite was revoked, when it's opened, then it says the invite no longer works, and no recipes are shown.

## M2. Recipes

- Home (family row, "Shared with you", quiet cooking note slot), Search, Recipe, New recipe, Edit recipe, Make my
  version, Original card viewer.

Acceptance:
- Given A adds a recipe with ingredients, steps and a photo, when B opens Home, then the recipe appears with A's name
  (device check for sync; unit test for the repository).
- Given B opens A's recipe, when B looks for Edit, then text editing is not offered; B sees "Make my version"
  instead. Given B saves that copy, then it is a new recipe owned by B, with `adaptedFrom` pointing at A's recipe,
  and it shows A's name and the original title.
- Given A removes a recipe, then a confirm explains the consequence, and the recipe can be restored for 30 days.
- Given AX5 text and VoiceOver, when walking Home → Recipe → steps, then every element is reachable and labeled.

## M3. Import

- Import choice, Paste link, Web preview, Photograph card, Card review. Share extension from Safari.

Acceptance:
- Given a saved fixture page with schema.org `Recipe` JSON-LD (including `@graph` and `HowToSection`), when parsed,
  then title, ingredients and steps match the expected output (unit tests, at least 10 invented fixtures).
- Given a page with no recipe data, when imported, then the app says it couldn't read the page and offers paste or
  type, and keeps the link.
- Given a photo of an invented handwritten card, when recognized, then text appears for review, uncertain lines are
  marked with words and a dotted underline, and the original image is saved with the recipe.
- Given Safari is showing a recipe, when the person shares to Zusammen, then the app opens on Web preview with that
  URL (device check).

## M4. Plan and shop

- Plan (light), Build list, Shopping list, Edit item.

Acceptance:
- Given two recipes needing "2 cups flour" and "1 cup flour", when a list is built, then one line reads "Flour, 3
  cups" (unit test).
- Given "1 can tomatoes" and "1 cup tomatoes", then they stay separate lines (unit test).
- Given "scallions" and "green onions", then they are not merged (unit test).
- Given an item is checked, then it shows a checkmark and strike-through, stays on the list, and one tap unchecks it.
- Given a shared list, when A checks an item, then B's list updates (device check).

## M5. Step video

- Cook page, Record, Review take, Watch. Captions from on-device transcription.

Acceptance:
- Given step 3 is open, when recording, then the overlay shows "Step 3" and the short step text on the scrim, and the
  recorded clip stores that step snapshot.
- Given the clip is watched later, then the step info and captions appear as live text (scales with Dynamic Type,
  readable by VoiceOver), not burned into the video.
- Given camera or microphone permission is denied, then the page explains how to turn it on, in plain words.
- Given a call interrupts recording, then a draft is kept and the person can resume or retake.
- Given the phone is sideways, then the app asks to turn it upright and doesn't record landscape.
- Given Reduce Motion, then no decorative transitions run and the next clip never autoplays.
- Given a clip with speech, then captions are on by default and editable by the clip's author.

## M6. Cook along

- "I'm cooking this" from Recipe/Cook; Family cooking; Follow along; opt-in gentle notifications.

Acceptance:
- Given A starts cooking, when B opens Home, then B sees "A is making X, step n of N" and can follow along.
- Given A hasn't moved a step in 6 hours, then the note is gone (unit test for `CookLifetime`).
- Given B turned cook-along notifications off, then B gets none. No notification ever mentions missed days or counts.

## M6b. Safety and control (from PR #1, required for App Review)

- Report on any recipe, clip or volley; block a member; remove a member; delete my content; delete everything.

Acceptance:
- Given any recipe or clip, when "Report" is tapped, then a mail draft to the support address opens with no video
  attached unless the person chooses.
- Given "Delete everything" is confirmed, then all of my records are removed, I leave every family, and the app
  returns to first run (reviewed in full: deletes shared records).

---

## M7. Transcript to directions (in 1.0)

- Suggested directions screen; `DirectionDrafter` on Foundation Models.

Acceptance:
- Given a clip transcript that says "until the edges brown, about three minutes", when a suggestion is drafted, then
  the owner sees the current text and the suggestion side by side.
- Given the owner dismisses, then the step text is unchanged; given accept, then it changes and the clip stays.
- Given poor audio, then the suggestion says it's unsure and adds no new steps.
- Given a device without Apple Intelligence, then the feature is hidden (per decision T2), and nothing breaks.

## M8. Volley / Ask the Cook (in 1.0)

- I'm stuck, Waiting, Volley thread, Pick clips to keep.

Acceptance:
- Given A is stuck on step 3 and picks B, then B gets one clear notification about that step on that dish.
- Given the camera is refused, then A can still send a short text question, and B can answer in text or video.
- Given B replies with a clip, then A sees it in the thread with the same step overlay and captions.
- Given B never replies, then the volley quietly expires after 7 days; A's own takes stay reviewable until then.
- Given A picks two of three clips to keep, then those two appear under step 3's saved help, and the third is
  deleted.
- Status is always in words (Sent, Seen, Later, Declined).

### 1.0 gate

1.0 = M0–M8 (including M6b safety and M7–M8). Before the first TestFlight build: the App Store Connect record already
exists; ⚠ CloudKit schema deployed to Production still needs Graham's go; then a **test build** go. Run the
playbook's first-use audit and UI/UX audit, the accessibility checks in accessibility.md, and the core loop on two
devices with two Apple Accounts (including ask-the-cook / volley and an on-device transcript suggestion on a supported
phone).

---

## M9. Later

Fuller weekly plan; smarter ingredient matching (ask "is this the same?"); live shared shopping trip; multi-page
cards and other-language OCR; more than one family per person, "Kept close" recipes, and copying recipes across families; offline-first
polish; German UI (open question 9); export a clip to Photos with the step burned in.
