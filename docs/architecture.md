# Zusammen architecture

Recommended stack and structure for the first build. Anything marked **Decision** needs Graham (or Opus with
Graham's go) before code depends on it.

## Summary

| Area | Recommendation |
|---|---|
| UI | SwiftUI, iOS 26, iPhone only, portrait. XcodeGen `project.yml` (matches grahamdeno/lineation and helddear) |
| Language | Swift 6 language mode where practical; Swift Concurrency throughout |
| Local store + sync | **Core Data with `NSPersistentCloudKitContainer`**: a private store and a shared store |
| Family circle | **CloudKit sharing (`CKShare`)**: one share per family, rooted at the `Family` record |
| Identity | The person's iCloud account (CloudKit user record ID). No separate account or password |
| Video | AVFoundation (`AVCaptureSession`, `AVCaptureMovieFileOutput` or `AVAssetWriter`), HEVC, portrait 1080×1920 |
| OCR | VisionKit / Vision text recognition (`.accurate`, handwriting-capable), on device |
| Transcripts and captions | Speech framework, on-device (`SpeechAnalyzer` + `SpeechTranscriber` on iOS 26) |
| Transcript to directions | Apple **Foundation Models** framework (on-device) in 1.0, where available. Hidden on phones that can't run it. **No cloud AI** |
| Web import | In-app fetch of the URL the person gave, parse schema.org `Recipe` JSON-LD, then microdata, then a readable-text fallback. No third-party parser by default |
| Share Sheet import | A Share extension that hands the URL to the app through the App Group |
| Notifications | CloudKit database subscriptions (silent push) on the shared database, then a local notification when the change is for this person |
| Analytics, crash reporting | None. MetricKit on-device diagnostics only if needed, never sent anywhere without Graham's go |
| Third-party packages | None by default. Each one needs Graham's go by name |

## Why Core Data and not SwiftData

Graham's other apps use SwiftData. Zusammen can't, for now: SwiftData's CloudKit sync only uses the private
database, and a family circle needs the **shared** database and `CKShare`. `NSPersistentCloudKitContainer` supports
both (`share(_:to:)`, `acceptShareInvitations(from:into:)`, `fetchParticipants`, a shared persistent store). Wrap Core
Data behind small repository types in `Store/` so views see plain value types, and so a later move to SwiftData (if
Apple adds shared-database support) touches only `Store/`.

Core Data + CloudKit model rules to follow from day one: every attribute optional or defaulted, no unique constraints,
every relationship optional with an inverse, no `Deny` delete rules. Initialize the schema in the Development
environment only; deploying the schema to Production is a step that can't be undone and needs Graham's go.

## Modules

```
App/Zusammen/App        ZusammenApp, AppModel, scene and share-acceptance handling
App/Zusammen/Design     Color+Zusammen, Typography, Components, Motion (reads Reduce Motion)
App/Zusammen/Domain     Pure Swift, unit tested:
                          IngredientParser, UnitMath, ShoppingMerge,
                          RecipeJSONLD (web parsing), OCRLineScoring,
                          CookLifetime (expiry), VolleyState, StepOverlay
App/Zusammen/Store      PersistenceController (private + shared stores), repositories,
                          FamilySharing (CKShare create/accept/revoke/leave), Migrations
App/Zusammen/Services   Camera, ClipRecorder, ClipExporter, CardScanner (VisionKit),
                          TextRecognizer (Vision), Transcriber (Speech), DirectionDrafter
                          (Foundation Models), WebImporter (URLSession), Notifier
App/Zusammen/Features   Onboarding, Home, Recipe, Import, Plan, Shop, Cook, Record, Watch,
                          Suggestions, CookAlong, Volley, Family, Settings
App/ZusammenShare       Share extension: accepts a URL from Safari, writes it to the App Group, opens the app
App/ZusammenTests       Unit tests for Domain and Store (in-memory store)
App/ZusammenUITests     Core-loop UI test and accessibility audits (later milestone)
scripts/privacy_guard.py
```

## Sharing and privacy model

- **Decided November 30, 2026:** one family per person in 1.0, one `CKShare` per family. Several groups per person,
  "Kept close" recipes and PR #1's hybrid zones (each cook's recipes shared read-only, plus a group space for
  questions) move to later.
- **One family = one `CKShare`.** The person who creates the family owns the share. `Family` is the root object;
  recipes, steps, clips, shopping lists, cooks and volleys are related to it, so they live in the share's zone.
- **Joining.** The owner invites through the system share flow (`UICloudSharingController` or a `ShareLink` with
  the share URL), usually through Messages. The invitee taps the link and the app accepts it
  (`userDidAcceptCloudKitShareWith`). Participants need write access on the family share so they can add their own
  recipes, adaptations, clips and questions; only the share owner can add or remove people. They are read-only on
  others' recipes (see below). Share links should require the invitee to be explicitly added (not "anyone with the
  link") where practical; **Decision** in open questions on link versus code.
- **Short codes** (from the original screen list) aren't something CloudKit provides on its own; they would need a
  server. Recommend links only in 1.0.
- **Leaving.** A participant leaves by removing themselves from the share. Their recipes stay with the family (the
  spec's rule), so recipes are owned by the family zone, with an `addedBy` member reference for attribution.
- **Revoking.** The owner removes a participant; their device loses access to the shared zone.
- **What's private to one person** (private store, not shared): drafts not yet saved, personal shopping list (if
  open question 7 says lists are personal), notification preferences, recently viewed.
- **Who can change what (decided December 1, 2026).** Only the person who added a recipe (`addedBy`) can edit its
  text (title, note, ingredients, steps) or remove it. Everyone else is read-only on that recipe's text. To change
  the wording they use "Make my version," which creates a new recipe they own, with `adaptedFrom` pointing at the
  original and credit to that recipe and its adder. Anyone can still add a clip, ask a question, or start a volley
  on the original. CloudKit permissions are per participant for the whole share, not per record, so the family share
  stays writable for new records the person owns. The Store rejects any write to another member's recipe text, so
  participants are read-only on others' recipes. CloudKit-enforced per-recipe shares (PR #1's hybrid zones) stay
  later.
- **Media** (photos, card images, clips) are stored as external binary data, which syncs as CloudKit assets. They
  count against the **share owner's** iCloud storage; say so in plain words in the Family screen and in the
  invite flow.
- **Network surface.** The app talks only to CloudKit (through Apple frameworks) and to a web page the person asked to
  import. Nothing else. `scripts/privacy_guard.py` fails CI if `URLSession`, `WKWebView` or a network API appears
  outside `Services/WebImporter.swift`, or if a package dependency appears in `project.yml` without an allow-list
  entry Graham approved.
- **On-device processing.** OCR, transcription and direction drafting run on the device. Recipe text, video and
  names never go to a third-party service unless Graham approves a server option (see decisions).
- **Teens and children.** Uses Apple's account rules. The app asks for nothing about age and stores nothing beyond
  what the family enters. App Store age rating and the Kids category are Stage 3 questions.

## Video pipeline

1. **Record.** Full-screen vertical preview (`AVCaptureVideoPreviewLayer` in a `UIViewRepresentable`). The step
   overlay (step number, short title, key amount or cue) is a SwiftUI layer on top, not part of the frames.
2. **Capture the step with the clip.** On save, store a `StepSnapshot` (step id, number, text and cue as they were
   at record time) with the clip. Playback shows the snapshot, scaled with Dynamic Type and readable by VoiceOver.
   An "export to Photos" option (later) can burn it in for that copy only.
3. **Limits.** 90 seconds per clip, HEVC 1080×1920 at about 6–8 Mbps (≈ 60–90 MB worst case). Decided November 30,
   2026 (open question 11). A 720p copy for sync can be added later if storage turns out to matter.
4. **Interruptions.** Write to a temp file; on a call or lock, keep the partial file as a recoverable draft.
5. **Captions.** After save, run on-device transcription on the clip's audio; store timed segments as the caption
   track and the plain transcript. Captions render as a SwiftUI layer.
6. **Watch.** `AVPlayer` in a full-screen page, captions and step info as layers, next-step action. No autoplay of
   the next clip under Reduce Motion.

## Import pipeline

- **Web.** Fetch the page (`URLSession`, 15 s timeout, follow redirects, desktop-like user agent), find
  `<script type="application/ld+json">` blocks, decode `Recipe` objects (including inside `@graph`), map
  `recipeIngredient` and `recipeInstructions` (strings, `HowToStep`, `HowToSection`). Fall back to microdata, then
  to a "we couldn't read that page" path with paste-or-type. Keep the source URL. Never run the page's scripts
  (no `WKWebView` in 1.0). Unit test with a folder of saved, invented fixture pages.
- **Card.** VisionKit document camera or a custom full-screen capture with a card guide (the custom one fits the
  design better; **Decision** for Opus/design). Vision text recognition with handwriting, per-line confidence;
  low-confidence lines are marked in words and a dotted underline. The original image is always kept and linked.

## Transcript to directions (in 1.0)

- Input: the clip's transcript plus the current step text. Output: a suggested step text, shown side by side for the
  owner to edit, accept or dismiss. Nothing is saved without accept.
- **Recommended:** Apple's on-device Foundation Models framework with a strict, structured prompt (`@Generable`
  output type) that only rewrites the given step and never adds steps. Treat the transcript as untrusted data.
- **Limits:** only on Apple Intelligence-capable iPhones with it turned on. On other phones, hide the feature in
  1.0 (decision T2 / open question 14). **No cloud AI.** A later server option would mean recipe text and transcripts
  leave the device, a privacy policy change, a hosting account and keys, all a new go from Graham.

## Notifications and cook along

- A `CKDatabaseSubscription` on the shared database sends silent pushes when the family zone changes. The app
  fetches the changes and, if a change is a volley addressed to this person or a new "is cooking" note (and the
  person opted in), posts a local notification with gentle copy ("Dad started the Sunday sauce").
- Silent pushes are best-effort and can be delayed. Fine for cook-along; for volley it's acceptable in an async
  design. A live volley or guaranteed alerts would need a push server (**Decision**, open question 6).
- A `Cook` record expires on its own (proposal: 6 hours after the last step change) so nothing lingers.

## Volley / Ask the Cook (in 1.0)

- **Recommended: asynchronous.** A `Volley` on one step, between the starter and one helper (usually the cook). Each
  reply is a short clip with the same step overlay, or a short text question or answer if the camera is refused or
  they prefer words. The cook can pin one answer as "Watch this first" and can turn questions off for a recipe.
  States: sent → seen → replied / later / declined → closed or expired (proposal: 7 days). The starter picks clips
  to keep; kept clips become `StepClip`s with captions; the rest are deleted.
- **Live** would mean FaceTime/SharePlay (GroupActivities) or a real-time video service: much heavier and a
  different privacy story. Out of scope unless Graham decides otherwise.

## Open technical decisions

| # | Decision | Recommendation |
|---|---|---|
| T1 | Identity: Sign in with Apple screen vs iCloud account only | iCloud only (no server needs a separate sign-in) |
| T2 | Transcript-to-directions on older iPhones | Hide the feature in 1.0. No cloud AI. A server option would need a new go from Graham |
| T3 | Live vs async volley | Async |
| T4 | Invite by link only vs link and code | Link only in 1.0 |
| T5 | Custom card camera vs VisionKit document camera | Custom capture if it's cheap; VisionKit as the fallback |
| T6 | Clip length and quality limits | **Decided:** 90 s, 1080p HEVC (portrait 1080×1920). Check iCloud storage impact on TestFlight |
| T7 | Shared vs personal shopping list | Shared by default per family, personal additions allowed (open question 7) |
| T8 | Display face | **Decided:** Bricolage Grotesque for headings, SF Pro for body; scale Bricolage with custom font metrics |
| T9 | IDs | **Registered:** bundle `com.grahamdeno.zusammen`, CloudKit container `iCloud.com.grahamdeno.zusammen`, App Store Connect app "Zusammen: Family Recipes" (Apple ID 6841264968, SKU `zusammen-ios`). Do not create different values. App Group `group.com.grahamdeno.zusammen` and share extension `com.grahamdeno.zusammen.share` are proposed until confirmed; don't create them without Graham's go |
