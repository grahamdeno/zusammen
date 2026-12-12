# Zusammen: product plan

Status: Stage 0. Discovery done 2026-11-26; repo grahamdeno/zusammen created 2026-11-30 (now public). Draft by Opus; 1.0 decisions mixed with the build package (PR #2) on 2026-11-30 and 2026-12-01. Follows grahamdeno/playbook 1.5.0 (standards/discovery.md, templates/product-plan.md). The detailed spec, screens, architecture and milestones are in the build package docs listed below; this plan must not contradict them.

## Start here

- **What it is:** A private family recipe book where you can ask the cook about any step by video, and their answer stays with that step.
- **Where things stand:** Stage 0, 2026-12-01. Repo is public. Name, icon, palette, type, 1.0 scope, sharing model, clip limits, AI and edit rules are decided (Decision log). Open: Fable go or no-go, Grok name check for "Zusammen", remaining assumptions A3–A8, remaining questions in docs/open-questions.md.
- **Claude project:** "App | Zusammen" (created as "App | Heirloom"; rename pending). Chats: Zusammen Product (Opus), Zusammen Build (Sonnet), Zusammen Review (Fable), Zusammen Grok.
- **Repo:** grahamdeno/zusammen, public, created 2026-11-30. Family recipes in the app stay private to the family.
- **Read next:** the Decision log, then [docs/product-spec.md](product-spec.md), [docs/roadmap.md](roadmap.md) and [docs/build-plan.md](build-plan.md). Where this plan and those docs would otherwise duplicate a feature, follow the build package and this decision log.

## Concept

- **Problem:** The dishes a family cares about most live in one person's hands. The written version, if any, leaves out what matters: how thick, how long, what "a little" means. When that cook isn't close by, or is gone, the knowledge goes with them.
- **Who:** Graham's family first, across several households. Then any family where one or two people hold the recipes and others want to learn them.
- **Today they:** photograph index cards, text each other, call mid-recipe, or record one holiday video nobody can find later.
- **What exists:** about a dozen private family cookbook apps (Family Recipe Cookbook, Family Forever Recipes, Fogón, galleybook, Reci, Heirloom Recipe Box) and two capture apps (Dishtory, Make It Like Mama). All treat a recipe as finished text or a one-time recording. None lets you ask the cook a question later.
- **This app's difference:** you can ask the cook about one step, and their answer becomes part of that step.
- **Core loop:**
  1. A cook adds a recipe (typed, a website, or a photo of the card turned into text on the phone) and shares it with the family.
  2. Someone cooking it gets stuck on a step and records a short video question on that step.
  3. The cook is notified and answers by video when it suits them.
  4. The answer is pinned to the step. Everyone in the group sees it the next time they cook.
  5. Over months, the recipe becomes a lesson in the cook's own voice and hands.

## Concept options considered

| | A. Shared cookbook | B. Ask the Cook (recommended) | C. Keepsake session |
|---|---|---|---|
| Core loop | Add, share, browse | Add, ask about a step by video, the cook answers, the answer is pinned | Record one long session with the cook, split it into steps |
| Strength | Simple | Unique; grows in value with use | Strong emotional pull |
| Weakness | Crowded, no difference | Depends on cooks replying | One-time; little reason to return |

B takes only A's basics (typed recipe, card photo). C becomes a later feature ("record this whole step now"). Alternative for Fable to weigh: a Held Dear circle instead of a separate app. Opus leans separate, because the core loop differs.

## User journey

1. **First run:** open the app, see one sentence on what it's for, and choose "Start a family group" or "Join with an invite". No account. iCloud is used quietly.
2. **First useful moment (cook):** add one recipe in under two minutes from a photo of the card. Share it with the group.
3. **First useful moment (learner):** open a shared recipe, tap a step, record "How do you know when it's ready?", and send it.
4. **Everyday loop:** a notification ("Mom answered your question on Step 3"), watch it, cook. Cooking view keeps the screen awake and shows each step with its answers.
5. **Coming back after months:** the recipe has grown. Steps show a small count of answers. New recipes since your last visit appear first.

## 1.0 scope (decided 2026-11-30 and 2026-12-01)

All seven features from [docs/product-spec.md](product-spec.md), plus Ask the Cook and safety. Do not cut any of the seven.

| In 1.0 | Why |
|---|---|
| One family per person; one `CKShare`; invite; join; leave; remove a member | Decided 2026-11-30. Several groups come later |
| Recipe: title, the story behind it, ingredients, steps, photos. Only the adder edits the text; others use "Make my version" (an adaptation linked to the original) | Decided 2026-12-01 |
| Card photo kept as the original, plus text read on the phone into editable steps | The card is a keepsake; the text makes it usable |
| Import from a website (pasted link or Share Sheet) | One of the seven features |
| Light meal plan and a checkable shopping list | One of the seven features |
| Full-screen step video (90 seconds, 1080p HEVC) with the step info stored with the clip | One of the seven features; clip limits decided 2026-11-30 |
| Transcript to directions on device (owner reviews before save). No cloud AI | On-device AI in 1.0, decided 2026-11-30 |
| Cook along: a quiet "I'm cooking this" note the family can follow | One of the seven features |
| Ask the Cook / volley: ask about a step by video (or text if the camera is refused); answer pinned; chosen clips saved to the step | The core difference, folded into the seven features |
| Cooking view: one step at a time, screen awake, answers play in place | Where the answers are used |
| Notifications for new questions, answers and recipes | Async loop needs them |
| Report, block, remove member, delete my content, delete everything | Guideline 1.2 and 5.1.1(v) |

| Out of 1.0 | Why |
|---|---|
| Android or web | CloudKit is Apple only; avoids running a server |
| Public recipes, followers, feeds | Private by design |
| Several family groups per person; "Kept close" to chosen members; hybrid CloudKit zones | Decided later; 1.0 is one family, one share |
| Cloud AI or a server model | No cloud AI in 1.0 |
| Caretaker for a cook who has died; sealed recipes opened later | Sensitive; designed for, built after 1.0 |
| Printed or PDF cookbook | Good paid feature later |
| iPad layout, Watch | Phone first |

## Platform check

- **Apple features:** AVFoundation camera and microphone recording; VisionKit document camera and Vision text recognition (on the phone) for cards; on-device Speech for captions and transcripts; Apple on-device foundation models for transcript-to-directions (hidden if Apple Intelligence is unavailable); CloudKit sharing (one `CKShare` per family); push notifications through CloudKit subscriptions; idle timer off in cooking view. Details: [docs/architecture.md](architecture.md).
- **Permissions and purpose strings:**
  - Camera: "Zusammen uses the camera to record questions and answers about a recipe step, and to photograph recipe cards."
  - Microphone: "Zusammen records sound with your video questions and answers."
  - Notifications: asked after the first question is sent or the first recipe is shared, not on first launch.
  - Photos: the system photo picker, which needs no permission.
- **Leaves the phone:** recipes, photos, videos, and group membership, stored in the owner's iCloud through CloudKit and shared only with invited family. No server of Graham's, no accounts, no analytics, no third-party SDKs. The security review applies (data leaves the phone).
- **Running costs:** about $0 at 10, 1,000 and 10,000 users with CloudKit, because private and shared data count against each user's own iCloud storage. With a server of our own instead (needed only for Android), roughly $0, $20 to $50 a month, and several hundred a month respectively, mostly video storage and bandwidth (estimate at about 1 GB per user).
- **Video size:** 90 seconds at 1080p HEVC (portrait 1080×1920), about 6–8 Mbps (≈ 60–90 MB worst case). Clips count against the family share owner's iCloud. The app shows how much space Zusammen uses. See [docs/architecture.md](architecture.md).
- **Review risks:**
  - 1.2 user-generated content (medium): report, block, remove member, and a contact address. Private groups lower the risk but don't remove the requirement.
  - 4.3 spam (medium): crowded category. The listing and screenshots lead with asking the cook.
  - 5.1.1 data collection (low): plain purpose strings; the app works, reduced, if camera is refused (text questions).
  - 5.1.1(v) account deletion (low): no accounts; "Delete everything" removes the user's records and leaves their groups.
  - 3.1.1 payments (low): any unlock through in-app purchase.
- **Open technical questions (Sonnet, development environment only):**
  1. Sharing model. **Decided for 1.0:** one family, one `CKShare`. Participants are read-only on others' recipe text (enforced in the Store); they add their own recipes and adaptations as new records. CloudKit-enforced per-recipe shares (hybrid zones) stay later. Still worth a test that a buggy or stale client cannot silently overwrite another member's recipe text.
  2. Whether shared videos stay end-to-end encrypted when Advanced Data Protection is on for everyone, and what happens when it's on for some members only.
  3. Upload and notification timing on a weak connection for a 90-second 1080p clip.

## Copy deck (first draft, Opus)

- **App Store name:** pending Grok's check. **Subtitle (30 max):** "Ask the cook. Keep the answer." (30)
- **Onboarding line:** "Your family's recipes, taught by the people who make them."
- **Buttons:** "Start a family group" · "Join with an invite" · "Add a recipe" · "Ask about this step" · "Answer" · "Cook this" · "Make my version"
- **Empty group:** "No recipes yet. Add the one everyone asks you for."
- **Empty step:** "No questions yet. Stuck here? Ask."
- **Question sent:** "Sent to [name]. You'll get a notification when they answer."
- **Kept close:** later, not in 1.0. Label and helper stay for when that ships: "Kept close"; "Only the people you choose can see this recipe."
- **Leaving a group:** "Leave [group]? Your recipes stop being shared with them. Your answers on others' recipes stay with those recipes." Open for Graham: should a leaving cook's answers stay or go?
- **Storage:** "Zusammen uses [size] of your iCloud."

## Working assumptions (Opus, 2026-11-26; A1 and A2 decided, A3–A8 still for Graham)

| # | Question | Assumed or decided | Changes if wrong |
|---|---|---|---|
| A1 | One family group or several? | **Decided 2026-11-30:** one family per person in 1.0; several groups later | — |
| A2 | What "secret" means | **Decided 2026-11-30:** private to the family in 1.0. "Kept close" and sealed recipes later | — |
| A3 | Android relatives | iPhone only for 1.0 | Android means a server, accounts, costs, a bigger security review |
| A4 | Handwritten cards | Keep the original photo and read it into text on the phone | Text only is simpler but loses the keepsake |
| A5 | Who can ask | Anyone in the group; the cook can turn questions off per recipe | |
| A6 | Cook who can no longer answer | Answers are kept forever; a caretaker role comes after 1.0 | Building it into 1.0 adds a sensitive flow |
| A7 | Answers by a member who leaves | Stay with the recipe | Removing them weakens the lesson |
| A8 | Price model | Free for the core job; cooks never pay to answer. One-time unlock (Fable to propose) | |

## Repo

Created 2026-11-30, made public the same day on Graham's go. The app's family recipes stay private; the repo is public, so no secrets or real family content. Registered IDs (do not create different values): bundle `com.grahamdeno.zusammen`, iCloud container `iCloud.com.grahamdeno.zusammen`, App Store Connect app "Zusammen: Family Recipes" (Apple ID 6841264968, SKU `zusammen-ios`). Cost: Actions minutes on GitHub Free (Mac minutes count ten times).

## Decision log

Newest first. Refined decisions only. Everything above that is not in this log is a proposal or an assumption until Graham approves.

- **2026-12-07, Live Activity:** Graham approved the extension ID `com.grahamdeno.zusammen.Widgets`. Cook mode shows the step, its timer and the ready time on the lock screen and Dynamic Island; only the recipe title and the current step, nothing new leaves the phone. The same extension will hold the Home Screen widget in 1.1.

- **2026-12-07, 1.0 scope:** 1.0 stays open for refinement and clear enhancements. Added: a coached dish camera (level for shots from above, too-dark and hold-still warnings, keeps the sharpest of three) and smart crop. Possible later: low-light enhancement and sharpening with small on-device models. Photo help stays on the phone; no outside image services.

- **2026-12-03, scope:** Share-button import, widgets and the lock screen timer move to 1.1. Report address support@tangomike.app confirmed.

- **2026-12-03, palette:** the earth palette is retired. White, near-black and one accent, plum; smaller corners; app icon in white on plum. Settings offer Match iPhone, Light or Dark, and a dark color of Plum or Charcoal. Details in docs/design-system/README.md.

| Date | Decision | Why |
|---|---|---|
| 2026-12-03 | December schema update deployed to Production: Member and CookSession types; questionsOff, sourceURL, adaptedFrom on Recipe; pinned, hidden, transcript on Clip (docs/cloudkit-schema.md) | Graham's go; Grok deployed |
| 2026-12-01 | CloudKit schema deployed to Production: Family, Recipe, Step, Clip (docs/cloudkit-schema.md), no indexes | Graham's go; Grok deployed. Fields can be added later, never removed |
| 2026-12-01 | Recipe import from websites is in (confirmed in Zusammen Product); cook view dims every step but the current one | Graham, Zusammen Product |
| 2026-12-01 | Only the person who added a recipe can edit its text. Anyone else uses "Make my version," saved as an adaptation linked to the original and its adder | Open question 3, Grok chat |
| 2026-11-30 | Clip limit: 90 seconds at 1080p HEVC (portrait 1080×1920) | Open question 11, Grok chat |
| 2026-11-30 | Display type: Bricolage Grotesque for headings (SF Pro for body), scaled with custom font metrics | Mixed-plan follow-up, Grok chat |
| 2026-11-30 | 1.0 sharing: one family per person, one `CKShare`. Several groups and "Kept close" later | Mixed-plan follow-up, Grok chat |
| 2026-11-30 | 1.0 includes all seven features from the Grok chat, plus Ask the Cook and report/block/delete. On-device AI is in 1.0 (no cloud AI). Palette remains pine, cream and gold; icon remains the three nested bowls | Graham mixed the Stage 0 plan and the build package (PR #2). See docs/reconcile-with-stage0.md and docs/product-spec.md |
| 2026-11-30 | Bundle ID `com.grahamdeno.zusammen`, container `iCloud.com.grahamdeno.zusammen`, and App Store Connect app "Zusammen: Family Recipes" (Apple ID 6841264968, SKU `zusammen-ios`) registered | Permanent IDs; do not create different values |
| 2026-11-30 | Exception to the playbook: carry Zusammen to TestFlight builds on Graham's phone, stopping only for what only he or Grok can do | Graham, Zusammen Product |
| 2026-11-30 | Repo grahamdeno/zusammen made public | Graham's go in the Grok chat |
| 2026-11-30 | Repo grahamdeno/zusammen created | Holds the sharing and data-safety design for private family content |
| 2026-11-30 | App icon: three nested bowls (grandparent, parent, child) with three lines of heat fading as they rise, on pine green. Palette: pine, cream, gold, ember, hearth red. Canvas "Zusammen logo and app icon"; see docs/design-system | Graham picked direction C, then the fading heat steam |
| 2026-11-30 | Name: Zusammen (German for "together"), pending Grok's App Store and trademark check | Family's German roots; the app is about generations cooking together |
| 2026-11-26 | "Heirloom" was a working name only and won't ship as the store name | Heirloom Recipe Box is already on the App Store |

## Next steps

- [ ] Go or no-go (Fable, Zusammen Review). Discovery requires it for every new product; the repo was created before it ran.
- [ ] Name check for "Zusammen" (Grok, Zusammen Grok).
- [ ] Graham answers remaining assumptions A3–A8 and the remaining questions in docs/open-questions.md.
- [x] Design: pine / cream / gold, three-bowls icon, Bricolage Grotesque (Graham, 2026-11-30).
- [x] App Store Connect record and bundle ID registered (do not create different values).
- [ ] Sonnet: tests in the open technical questions, on a branch, development environment only.
- [x] Merge the aligned Stage 0 docs (PR #1, 2026-12-01).
- [x] Merge the build package (PR #2) on Graham's go, 2026-12-01.
