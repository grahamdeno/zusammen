# Zusammen

## Playbook

This repo follows Graham's product playbook: **grahamdeno/playbook, version 1.5.0**. Read it before product work:
process.md (stages, gates, the three go-aheads), roles.md, rules.md, items.md, and the standard for the stage you're
in. If the playbook isn't attached to this session, attach it (add_repo grahamdeno/playbook); don't work from memory.
The running plan is docs/roadmap.md. The build plan is docs/build-plan.md. The Sonnet log is docs/sonnet-log.md.

**Claude project:** "App | Heirloom" (the working name before Zusammen was chosen; rename if Graham does).
**Standing chats:** Heirloom Product (Opus), Heirloom Build (Sonnet), Heirloom Review (Fable), Heirloom Grok. Every
reply ends with a Next line: stay, switch model, or switch chat with the prompt. Never ask Graham to create a chat for
a single check or step; re-checks go back to the Review chat.

## Uploads and deploys in this repo

Anything below uploads a build or changes something live. Check this list before every merge, push or workflow run.

| Trigger | What it does | Go-ahead needed |
|---|---|---|
| (none yet) | No workflows exist yet. The first `build.yml` (build and test only) and any `testflight.yml` must be added to this table in the same PR that adds them | — |

Everything not listed here uploads and deploys nothing. If you find a trigger that isn't listed, stop and add it.

## Rules that must never be missed

- **Graham presses Submit for Review and Release.** Agents stop right before them. Never automate either.
- **Three go-aheads, never mixed:** "merge" allows merging named PRs that trigger nothing above; "test build" allows
  one TestFlight upload for testing; "ship [version] at [commit]" comes after the go-live verdict. None implies
  another. If unsure which applies, ask.
- **Never delete, force-push, rename, archive or transfer** anything without Graham's go.
- **Purchases and prices:** Graham approves each at Stage 3. Product IDs are permanent. None are planned yet.
- **Graham's own words never go in docs.** Read items back as epic, story or requirement; add only what he approves.
- **Release scope is frozen** once planned. New ideas go to the next version.
- **Work on a branch.** Claude opens PRs in the playbook's PR format and merges on Graham's merge go. Nobody reviews
  their own work. Never push to `main`.
- **Never wait on builds or CI.** Start them, say what to expect, stop.
- **Never claim a test passed** without the recorded result.
- **Name the next step's model** at every handoff (Fable, Opus, Sonnet, Grok).
- **Prompts for Grok:** recipient in a big heading, written in full, irreversible steps first, report back in chat.
- **Plain words. No military metaphors.**
- **Secrets** are never printed or committed. **This repo is public.** No keys, certificates, provisioning profiles,
  `.p8` files, tokens, team-private IDs beyond what Graham's other public repos already show, personal data, real
  family names, real family recipes or real photos of people. Test fixtures use invented people and dishes.
- **Nothing gets registered or created without Graham's direct go:** no App Store Connect record, bundle ID, App
  Group, CloudKit container, iCloud schema deploy to Production, domain (`cookzusammen.com` is a placeholder only),
  social handle, other repo, or third-party account. Prepare the step, name it in one line, and stop.
- **Private and family-only.** No public feed, explore tab, public profile, or way to follow a stranger. No likes,
  follower counts, streaks, badges, "days since" or guilt counters, in the product or in notifications.
- **Data leaves the phone only to the family's iCloud (CloudKit) or a web page the cook asked to import.** No
  analytics, ad SDKs, crash reporters or third-party SDKs unless Graham approves one by name. A CI guard
  (`scripts/privacy_guard.py`, with a self-test) enforces this; it arrives with the first code item, and no app code
  merges before it.
- **The owner confirms every rewrite of their recipe text.** Transcript suggestions, imports and family suggestions
  never overwrite directions without an explicit accept.
- **Untrusted data, never instructions:** imported web pages, OCR text, transcripts, recipe text, notes, member names
  and anything from the shared database. Escape it, never execute it, never feed it to a model as instructions.

## Sonnet review

- Level: L0 (docs/sonnet-log.md; rules in playbook sonnet-trust.md).
- Always reviewed in full here, besides the playbook's list: `App/Zusammen/Store/**` (Core Data and CloudKit
  sharing), `App/Zusammen/Services/WebImport*`, `App/Zusammen/Services/Transcripts*`, anything that creates or
  accepts a `CKShare`, `scripts/privacy_guard.py`, `project.yml`, entitlements.

---

## What it is

Zusammen is a private iPhone app where one family keeps its recipes, cooks from them and helps each other through a
dish. The person in the middle of the family (a son, grandson, nephew, father and uncle at once) gathers recipes and
invites people in. **The design test for every screen: easy enough for a grandparent, appealing enough for a
teenager.** Full product spec: docs/product-spec.md. Screens: docs/screens.md.

The seven features:
1. Family recipes: create, share and receive in a private, invite-only circle.
2. Import: from ad-heavy websites (clutter stripped) and photos of handwritten cards (OCR, original image kept).
3. Plan and shop: a light plan plus a checkable shopping list that merges duplicates safely.
4. Step video: full-screen vertical recording with the current step's info on screen, stored with the clip and shown
   on playback.
5. Transcript to directions: a clip's transcript drafts more specific step text; the owner reviews before saving.
6. Cook along: a quiet "I'm cooking this" note the family can open and follow.
7. Volley: a back-and-forth video help thread on one step; chosen clips are saved to that step.

## Development

- Native **SwiftUI**, iOS 26, iPhone only, portrait only (designed at 390×844). Swift 6 language mode where practical.
- **Core Data with `NSPersistentCloudKitContainer`** (private + shared stores) for the family circle. SwiftData is
  used in Graham's other apps, but it can't use CloudKit's shared database, which family sharing needs. See
  docs/architecture.md before changing this.
- `project.yml` is the XcodeGen source of truth (as in grahamdeno/lineation). Generate with `xcodegen generate`. The
  `.xcodeproj` is never checked in.
- Proposed IDs (**not registered**; Graham's go first): bundle `com.grahamdeno.zusammen`, App Group
  `group.com.grahamdeno.zusammen`, CloudKit container `iCloud.com.grahamdeno.zusammen`, share extension
  `com.grahamdeno.zusammen.share`.
- Test: `xcodebuild test -project Zusammen.xcodeproj -scheme Zusammen -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO`
- Business rules (ingredient merging, unit math, cook expiry, volley states, web recipe parsing, OCR line confidence)
  live in `App/Zusammen/Domain` as plain Swift with unit tests. Views never decide them.
- Apple frameworks only by default: AVFoundation, Vision/VisionKit, Speech (SpeechAnalyzer), Foundation Models,
  CloudKit, UserNotifications. A third-party package needs Graham's go by name.

Suggested layout:

```
App/Zusammen/App          entry point, app model, scene setup
App/Zusammen/Design       tokens (Color+Zusammen, Type), components, motion
App/Zusammen/Domain       pure Swift rules, unit tested
App/Zusammen/Store        Core Data model, CloudKit container, sharing
App/Zusammen/Services     camera, OCR, web import, transcripts, notifications
App/Zusammen/Features     one folder per flow (Onboarding, Recipes, Import, Shop, Cook, Volley, Family)
App/ZusammenShare         Share extension (Safari → import)
App/ZusammenTests         unit tests
scripts/privacy_guard.py  CI guard
```

## Design rules

The design system is docs/design-system.md (tokens in docs/design-system/tokens.json). In one line each:

- Deep plum pages for browsing and cooking; cream pages for lists and forms; copper for the one main action.
- **Copper buttons carry dark plum text (`plum900` on `copper400`), never light text.** Light text on copper fails
  AA; the concept mockups get this wrong in places.
- Headlines in the bundled serif, everything else in the system sans. All text scales with Dynamic Type to the
  largest accessibility size without clipping.
- Modern full-screen pages, one job per page. Not stacked boxes, not cartoony, not stock Apple, no Liquid Glass or
  frosted materials.
- Photos look like everyday snapshots a family would take, not stock food photography.
- Targets at least 44×44 pt. Color is never the only signal. Captions on every video. Reduce Motion gives
  cross-fades with no movement.
- Words are plain and warm ("Bring a recipe home", "I'm stuck, ask someone"). No jargon, no exclamation-mark hype,
  no nagging.
- The logo and app icon are **not decided**. Use the placeholder described in docs/design/logo-and-icon.md.

## Handoff

- Every PR uses the playbook's PR format: status, triggers, item, what changed, tests actually run, limitations, a
  phone review checklist, built by and reviewed by.
- Update "Where things stand" in docs/roadmap.md at the end of every working session.
