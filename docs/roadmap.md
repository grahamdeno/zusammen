# Zusammen roadmap

The running plan for Zusammen. Follows grahamdeno/playbook 1.5.0.

**To pick up the work:** read "Where things stand", then docs/plan.md (Decision log), then [docs/product-spec.md](product-spec.md) and [docs/build-plan.md](build-plan.md). The backlog below is the Stage 0 draft; where it would contradict those docs or the Decision log, follow them.

## Project and chats

- **Claude project:** "App | Zusammen".
- **Standing chats:** Zusammen Product (Opus), Zusammen Build (Sonnet), Zusammen Review (Fable), Zusammen Grok.

## Where things stand (2026-12-01)

- Stage 0. Repo grahamdeno/zusammen is public. Name, icon, palette, type, 1.0 scope, sharing, clip limits, on-device AI and owner-only edits are decided (docs/plan.md, Decision log; docs/reconcile-with-stage0.md).
- The 1.0 milestone plan is [docs/build-plan.md](build-plan.md) (M0–M8). The backlog below is the earlier Stage 0 draft and is not a second source of truth.
- Waiting on: Fable go or no-go, Grok name check, remaining assumptions A3–A8 and docs/open-questions.md.
- **Test builds under the 2026-11-30 exception:** 0.1 (1001) on TestFlight, internal group "Family": family circle, recipes by cook, card reading, full-screen step video volleys, questions for the cook. Next build adds web import and the focused cook view.
- Hand-offs waiting: the "heirloom/handoffs.md" doc in the Claude project.

### Added 2026-12-02 (1.0 spec features, under Graham's exception)

- **Plan and shop:** "Add to shopping list" on a recipe with when you're cooking it; a list where the same item in the same unit adds up and different units stay separate; check off, add your own items, clear. Kept on the phone for now.
- **Safety (App Review 1.2 and 5.1.1(v)):** Report (email draft, nothing attached), Block a person (hidden everywhere on this phone), Delete everything (my content in every family, leave joined families, optionally close families I started).
- **Ask the Cook controls:** pin "Watch this first", hide a question, turn questions off for a recipe.
- **Cook along:** "Cook this" posts a quiet note the family sees on home; they can follow along at the cook's step.
- **Captions and clearer directions:** clips are transcribed on the phone into captions; the cook is offered a clearer wording of the step drafted on the phone (Apple Intelligence), and nothing changes unless they save it.
- These need the December schema update (docs/cloudkit-schema.md), except plan and shop and safety.

### Added 2026-12-01, evening (approved by Graham in Zusammen Product)

- **Story, several families:** As someone with more than one family (my own, my in-laws), I want to switch between them and start another, so that each side keeps its own recipes and people.
  - Tapping the family name lists every family I belong to and switches between them; "Start another family" makes a new one; joining is by invite link.
- **Story, family title:** As a family member, I want the home screen to say "The DeNoyer Family", so that it's about us, not the app. Default comes from the founder's last name; the founder can rename it.
- **Story, food categories and shelves:** As a family member, I want to browse by category (Breakfast, Mains, Soups, Salads, Sides, Breads, Desserts, Drinks) and see "New in the family" and "Most talked about" rows, so that a growing family cookbook stays easy to explore. Categories are worked out on the phone from the recipe name and ingredients; nothing is stored.
- **Story, profile picture:** As a family member, I want to take or choose a profile picture, so that the family sees my face on my recipes and videos. Needs the `Member` record type in Production (Graham's go).

### Added 2026-12-01 (approved by Graham in Zusammen Product)

- **Story, import from a website:** As a family member, I want to paste a recipe's web address and have the title, ingredients and steps filled in, so that I don't retype recipes I found online.
  - Given a page that describes its recipe with schema.org Recipe data, when I tap "Import from the website", then the form fills in and I can edit it before sharing.
  - Given a page without that data, then I see a plain message and can type the recipe instead.
  - The request sends no cookies and nothing about the family (privacy guard, R1).
- **Story, focused cook view:** As someone following a recipe, I want the step I'm on to stand out and every other step dimmed, so that I can find my place at a glance while cooking.
  - Given "Cook this", then the current step is large, bright and labeled "Now"; every other step is dimmed.
  - Next and Back move the current step, which scrolls to the middle (no animation with Reduce Motion); tapping a dimmed step makes it current.
  - The screen stays awake while cooking; VoiceOver announces the current step.
  - Flicking up moves to the next step and flicking down to the one before, one step per flick; the current step settles in the middle of the screen (added 2026-12-01).
  - The current step lists the ingredients it uses, with their amounts, as a checklist to tick off; all ingredients are one tap away in "Ingredients" (added 2026-12-01).

## Product specifics

- **Core flow (regression list):** create a family → invite → member joins → cook adds a recipe from a card or a web page → member shops from it → member asks a video question on step 2 → cook is notified and answers by video → answer shows on step 2 for every member → cooking view plays it. Full loop: [docs/product-spec.md](product-spec.md).
- **Edge cases always checked in Shape:** only the adder can edit recipe text; "Make my version" creates a linked adaptation; cook removes a member mid-question; video recorded offline then sent; iCloud full; iCloud signed out; Advanced Data Protection on for some members only; very long recipes (40 steps); largest text; VoiceOver for recording and playback. (Several groups and Kept close are later.)
- **Guard (planned):** `scripts/privacy_guard.py` fails CI if any network host other than Apple's CloudKit appears, or any analytics or third-party SDK is added; self-test included.
- **Compiled-in dates or values:** none planned. Video limits (90 s, 1080p HEVC) are constants Opus checks.

## Steps that can't be undone (this product)

- The CloudKit container identifier is already registered (`iCloud.com.grahamdeno.zusammen`); do not create a different one. The record schema deployed to production can't be undone. Opus reviews the schema; Graham approves before the first production deploy.
- Anything that deletes a user's shared records (remove member, delete everything) is reviewed in full every time.

## Decision log

| Date | Decision | Why |
|---|---|---|
| 2026-12-01 | Owner-only recipe text edits; others make a linked adaptation | Grok chat, open question 3. Full log: docs/plan.md |
| 2026-11-30 | 1.0 mix: all seven features, Ask the Cook, on-device AI, pine palette, bowls icon, Bricolage Grotesque, one family / one CKShare, 90 s 1080p clips, repo public, IDs registered | Grok chat. Full log: docs/plan.md |
| 2026-11-26 | "Heirloom" was a working name only | Heirloom Recipe Box already exists |

### Added 2026-12-03 (Graham: add the missing features to 1.0, in this order)

1. Search across recipes, cooks, ingredients and steps.
2. Works with poor signal: the last family copy shows first, with an offline note.
3. Hands-free cooking: say "next", "back", "read" or "timer" (on-device speech). The lock screen Live Activity moved to 1.1 (Graham, 2026-12-03).
4. Notifications for questions to the cook, answers to you and new recipes.
5. Servings: half, single, double, triple, scaling amounts in the recipe, cook view and shopping list.
6. Dish photo, multi-page card scan, lines that were hard to read marked "[check]" (schema update 2).
7. Shared family shopping list (schema update 2).
8. Import from Safari's Share button: moved to 1.1 (Graham, 2026-12-03).
9. Copy a recipe to another of your families.
10. "Kept close" recipes: needs the per-recipe sharing design, Fable's security review and Graham's approval.
11. Pick which answers to keep (pin, hide, keep for the asker) and the cook replaces a take.
12. Widgets: moved to 1.1 (Graham, 2026-12-03).
13. Printed cookbook (PDF made on the phone) and simple mode are built. iPad and a German interface are open: iPad changes the iPhone-only rule; German needs Graham to pick who checks the wording.

### Decisions 2026-12-03 (evening)

- PRs #5 and #6: merge go given.
- CloudKit schema update 2 (Recipe `dishPhoto`, `cardPages`; new `ShoppingItem`): deployed to Production by Grok about 9:31 PM ET; matches the plan exactly.
- 1.1: Share-button import, widgets and the lock screen timer (each needs a new app extension ID).
- Report address confirmed: support@tangomike.app.
- Graham's intent: ship 1.0 once the enhancements are done and a test build passes; the ship go will name the commit.

### Possible future enhancements

- Staples that build themselves: items the family checks off often become one-tap suggestions on the shopping list (only if testers ask).
- Tap an item on the shopping list to move it to another section, remembered for next time (only if the automatic sections miss).

- Brighten dark dish photos with a small on-device model (for example Zero-DCE, converted for the iPhone; license to check).
- An optional "Sharpen" for soft or small photos with an on-device model (for example Real-ESRGAN; 15 to 65 MB).

### Decision 2026-12-07: shopping list

- No separate stores and no reordering of sections. The list keeps its automatic store sections in one order for
  everyone. Shopping stays quick and shared; the cook and the recipes come first.

### Decision 2026-12-08: app audit fixes (approved from the Audit fixes mockups)

- Home: the family's name and faces are one button that opens "Your families" (counts per family, remove empty
  families, start another). A plain "Settings" button replaces the profile picture.
- Family screen: name, people, invite, printed cookbook, and Delete this family (founder; type the name to confirm,
  deletes for everyone) or Leave this family (member).
- Settings holds only you and the app. A Getting started card (add a recipe, invite, ask the cook) until done or hidden.
- Sheets: Cancel top left, Save or Done top right.

### Decision 2026-12-10: steps and ingredients (Graham picked option 2)

- Recipe screen: each step lists what it needs, amount in a plum column so items line up; video and Ask on one line.
- Cook along: one step fills the screen, no inner scrolling; a thin progress bar and one line with the finish time;
  full-width checklist rows; "Up next"; swipe left or right to change steps. Get ready and the ingredients sheet use
  the same rows.
- While recording: slide up or down (or pinch) to zoom, also mid-recording; a 1x/2x button for VoiceOver and taps.

### Decision 2026-12-11: after the last step, and bold ingredients (Graham approved the mockups)

- Finishing a cook opens "You made it": times made (on the phone only, no streaks), send the cook a photo or video,
  a private note for next time (shown at the top of the recipe), Make my version, Plan it again, Back to the family.
- The cook sees "Made by the family" on the recipe and one line on home, and can answer with a video. No likes.
- Directions show each ingredient and its amount in bold plum, in regular-weight text; units show short (tbsp, tsp).
- Data safety (Opus): a made post is a Clip with a "made-" record name and no step link, visible to the family like
  questions, and the screen says so before sending. No new iCloud fields. Times made and notes stay on the phone.

### Decision 2026-12-11: fresh design review, Batch A (Graham approved)

From an independent Fable review. Built without mockups: video player basics (pause, replay, visible previous and
next, a captions button, one labeled "with a video" button), never losing work (editor asks before discarding;
cook along keeps your place for a day and asks before stopping), plain iCloud errors with details to copy in
Settings, confirm before Block, a "Let the family see I'm cooking" switch, honest "Ready at" (only when steps have
times), timer buzz and banner with the app open, wording fixes, header traits, recorder announcements.
Removed: Most talked about, the Charcoal dark tone, Simple mode, counts under the family name, press haptics.
Batch B (home, first launch, editor, finish screen, large text, design tidy) gets mockups first.

### Decision 2026-12-11: design review Batch B (Graham approved all five mockups)

Home with recipes first (faces and controls on one line, the family name as title, Getting started as one line);
first launch with an example and two doors (Start a family, I have an invite), notifications asked when first useful,
Open Settings on the iCloud screen; recipe entry as one list of rows (type, drag, delete, paste many lines, Return
adds a row) with card lines sorted into ingredients and steps and one "Improve the photo" switch; finish screen led by
the photo with one main button; largest text sizes stack amounts and Back/Next and use one column on home; Liquid
Glass only on floating buttons; no double capsule on Edit; the lock screen follows dark mode and has Next step;
recipes zoom out of their cards. Still to do: speak-to-add ("Say it"), fewer type sizes and corner radii, token names.

### Decision 2026-12-13: Liquid Glass (Graham approved the mockups)

Glass only on controls that float over content; content stays plain. Home: Families and Settings float at the top,
Search, Add a recipe and the cart float in a bottom bar, recipes scroll underneath. Recipe: the photo runs to the top
edge under the glass toolbar and the page slides up over it. Cook along: Back and Next float together in one glass
bar. Video player: smoky glass for the step, captions and controls. Frosted material before iOS 26.

### Decision 2026-12-17: second design review (Graham approved all 15 changes and the data-safety fixes)

Non-visual part, built first:
- Data safety (Opus): a recipe copied to another family becomes the copier's own, crediting the cook; one shopping
  list per family; the family is told someone is cooking only after Start cooking; the founder is told the family's
  videos use their iCloud storage.
- Nothing lost: a video or finish video that fails to send stays with Try again; a new recipe is kept as a draft;
  a photo failure after saving doesn't add the recipe twice; shopping ticks made offline are kept and sent later.
- The loop: a Member record for everyone (so all show in People), "made your recipe" and "answered your photo"
  notifications, tapping a notification opens the recipe, refresh when the app comes back, notifications asked for
  after the first recipe.
- Cook along: place saved on every change (survives closing the app), no stop question, "Continue at step N" or
  "Start over" on the recipe, back from the finish screen, stranded lock-screen panels cleared at launch.
- Shopping: amounts follow Half or Double; aisles match whole words.
Visual part (Graham approved the Review 2 mockups the same day): one "For you" list on home (answers to your
questions, questions for you, family who made your recipes, someone cooking, the next first step, turning on
notifications); the family name with your photo as the header; Add opens three ways in (scan, a copied link, type or
continue a draft); title tiles for recipes without photos; on a recipe, Edit edits and ••• holds the rest, your note
can be edited, Add to list (with Undo) sits beside Cook this or Continue; Make my version opens the editor and saves
nothing until Add; new recipes open after adding; the player has two rows and one reply button; the finish screen
says "Share with the family"; the app icon is the three bowls rebuilt on deep plum with one line of heat and a warm
glow, the in-app mark matches, and the icon picker is gone.

## Release scope

- **1.0:** planned as milestones M0–M8 in [docs/build-plan.md](build-plan.md): foundation, one family circle, recipes (including adaptations), import, plan and shop, step video, cook along, safety, transcript-to-directions, volley / Ask the Cook.
- **Test builds:** 0.1 (1001) uploaded 2026-11-30 from `app/first-build`; 0.1 (1002) uploaded 2026-12-01 from `app/import-and-cook` (web import, focused cook view, 90 s clips); 0.1 (1003) the same day with light appearance only for readability; 0.1 (1004) the same day with the redesign and editing (docs/design/redesign-2026-12.md); 0.1 (1005) with the step ingredient checklist, one-flick cook view, several families, family title, profile pictures, categories and shelves; 0.1 (1006) on 2026-12-02 with plan and shop, safety, Ask the Cook controls, cook along, captions and suggested directions; 0.1 (1008) on 2026-12-03 with the first 1.0 additions; 0.1 (1010) the same evening with the plum look and new icons; 0.1 (1011) with the rest of the enhancements (the 1.0 candidate). CloudKit schema deployed to Production 2026-12-01.
- **Purchases approved:** none. Fable proposes at the go or no-go; Graham approves at Stage 3.

## Backlog (drafted 2026-11-26, not approved)

### 1. Epic: Family groups
**Goal (1.0):** a person starts or joins one private family and invites relatives with one link. Several groups per person is later.
**Context:** CloudKit sharing; 1.0 is one family, one `CKShare`. See [docs/architecture.md](architecture.md). No accounts.

#### 1.1 Start a group
As a family member, I want to start a family group with a name, so that I have a private place for our recipes.
- Given no groups, when I tap "Start a family group" and enter a name, then the group exists and I am its organizer.
- Then I see "Invite family" as the next step.

#### 1.2 Invite by link
As an organizer, I want to send an invite link by Messages or any share option, so that relatives can join without accounts.
- Given a group, when I tap "Invite family", then the share sheet opens with a link and one line of text.
- When a relative with Zusammen installed opens the link, then they see the group name and who invited them, and "Join".
- When a relative without Zusammen opens it, then they reach the App Store page, and after installing, the invite still works.
- Open: does any member invite, or only the organizer? Assumed: any member.

#### 1.3 Belong to several groups (later, not 1.0)
As someone with two sides of the family, I want to switch between groups, so that each stays separate.
- Out of 1.0. Given I'm in two groups (after 1.0), the home screen shows both by name; a recipe shared to one is never shown in the other unless I share it there too.

#### 1.4 Leave a group, remove a member
As a member, I want to leave a group; as an organizer, I want to remove someone, so that membership stays right.
- When I leave, then I lose access to that group's recipes, and my recipes stop being shared with it.
- When an organizer removes a member, then within one sync that member can't see the group's recipes.
- Answers already given stay with the recipe (assumption A7).

**Out of scope:** admin roles beyond organizer; merging groups.
**Steps:** 1. Sharing model test (Sonnet). 2. Words and screens (Opus, Graham picks). 3. Build with tests per criterion (Sonnet). 4. Review in full: sharing and deletion (Opus).

### 2. Epic: Recipes
**Goal:** a cook adds a recipe quickly, keeping the original card.

#### 2.1 Add a recipe by typing
As a cook, I want to enter a title, the story behind it, ingredients and numbered steps, so that my family can make it.
- Title is required; everything else optional. Steps can be reordered, added and removed.

#### 2.2 Add a recipe from a card photo
As a cook, I want to photograph a recipe card and have it turned into text I can fix, so that I don't retype it.
- Given a card photo, when text is read on the phone, then I see ingredients and steps as a draft to edit before saving.
- The original photo is saved with the recipe and shown as "The original card".
- No image or text leaves the phone for reading (Vision on device).
- If no text is found, then the photo is kept and I can type the steps.

#### 2.3 Choose who can see it (Kept close is later)
As a cook in 1.0, I share a recipe with the one family I'm in. "Kept close" to chosen members is later.
- 1.0 default: the family. After 1.0, option "Kept close": choose members; only they see it, including in lists, search, notifications or counts.

#### 2.4 Edit and delete a recipe
As a cook, I want to edit or delete my recipe, so that it stays right.
- Only the cook can edit. Delete asks once, then removes the recipe, its photos and its questions and answers for everyone.
- Open for Graham: should deleting a recipe with other people's answers need a second confirmation?

**Out of scope for this epic's original draft:** scaling servings, nutrition. Link imports are in 1.0; see [docs/build-plan.md](build-plan.md) M3 and [docs/product-spec.md](product-spec.md).
- Only the person who added a recipe can edit its text. Everyone else uses "Make my version" (an adaptation linked to the original). See data-model.md (`adaptedFrom`).

### 3. Epic: Ask the cook (the core)
**Goal:** anyone cooking can ask about one step, and the cook's answer becomes part of that step.

#### 3.1 Ask about a step
As someone cooking a family recipe, I want to record a short video question on one step, so that the cook can show me what the card doesn't say.
- On any step, "Ask about this step" opens the recorder. Video stops at 90 seconds (1080p HEVC). I can retake before sending.
- Text question is offered as well, and is the only option if camera is refused.
- Sent questions show "Waiting for [name]" on the step.
- Recorded offline: queued and sent when back online, with the state shown.

#### 3.2 The cook is told
As a cook, I want a notification and a list of questions waiting, so that I can answer when it suits me.
- Notification: "[Name] asked about Step 3 of [recipe]." Tapping it opens that question.
- Home shows "Questions for you" with a count until answered.
- No reminders or streaks. A question waits without nagging.

#### 3.3 Answer by video
As a cook, I want to watch the question and record an answer, so that I can show how I do it.
- Answer up to 90 seconds, video or text. Retake before sending.
- The asker is notified: "[Name] answered your question on Step 3."

#### 3.4 Answers stay on the step
As anyone in the group, I want each step to show its questions and answers in order, so that the recipe becomes a lesson over time.
- A step shows a count, and opens to question and answer pairs, oldest first.
- The cook can pin one answer as "Watch this first".
- The cook can hide a question and answer from the step.

#### 3.5 Cook can turn questions off
As a cook, I want to turn questions off for a recipe, so that I'm not asked about something I can't answer.

**Out of scope:** live calls, reactions, comments on answers, AI summaries of answers.
**Steps:** 1. Opus shapes recorder and step screens. 2. Sonnet tests 15 MB upload on a weak connection. 3. Build. 4. Review in full (core flow).

### 4. Epic: Cooking view
#### 4.1 Cook from the recipe
As someone cooking, I want one step at a time in large type with the screen awake, so that I can follow with messy hands.
- Screen stays awake only in cooking view. Next and Back are large buttons and VoiceOver actions.
- The pinned answer plays in place, muted captions on if the system setting is on.

### 5. Epic: Safety and control (guidelines 1.2 and 5.1.1(v))
#### 5.1 Report and block
- Any question, answer or recipe has "Report", which sends an email draft to the support address with no video attached unless the user chooses.
- "Block [name]" hides their content from me in every group and stops their questions to me.
#### 5.2 Delete my content, delete everything
- "Delete everything" removes all my recipes, photos, questions and answers, leaves every group, and returns to first run.
- Review in full every time (deletion of shared records).

### 6. Epic: Storage and sync health
#### 6.1 iCloud states
- Signed out of iCloud: a plain screen explaining Zusammen needs iCloud, with no data loss.
- iCloud full: recording is still allowed, sending waits, and the app says why.
- Settings shows "Zusammen uses [size] of your iCloud."

### 7. Requirements (apply throughout)
- **R1 Nothing leaves the phone except to Apple's CloudKit.** Enforced by `scripts/privacy_guard.py` in CI with a self-test.
- **R2 Videos are 90 seconds or less and recorded at 1080p HEVC.** Enforced by unit tests on the recorder settings.
- **R3 One family, one share in 1.0.** Several groups and "Kept close" come later. Only the adder edits a recipe's text; others create an adaptation. Enforced by sharing and Store tests on every PR that touches sharing or recipe edits.
- **R4 Recipe text, card text, transcripts and names are data, never instructions.** On-device AI is in 1.0 (OCR, speech, foundation models for transcript-to-directions). No cloud AI; any future cloud AI feature needs a new security review.
- **R5 Cooks never pay to answer.** Any paid unlock never blocks receiving, watching or answering questions. Checked in the go-live assessment.
- **R6 No guilt mechanics.** No streaks, no "waiting for days" nags.

## After 1.0 candidates (not approved)

- Caretaker for a cook's recipes when they can no longer answer.
- Sealed recipe: shared on a chosen date or to a chosen person later.
- Printed or PDF family cookbook, including QR codes to the answers.
- "Record this step now" long capture (concept C).
- iPad layout.

## Shipped

- Nothing yet.

## 2026-12-18: Ship go for 1.0

- Graham: "Good to go. Ship it" after testing build 1039. Read as **Ship 1.0 at 75a64e4** (build 1039, the build he
  tested). Allows: Grok attaching build 1039 to version 1.0, uploading the screenshots made from 75a64e4, and the
  review-notes update. Not allowed: Submit for Review or Release; Graham presses both.
- Open from the go-live assessment at ship time: two-phone screen recording for App Review (optional, Graham),
  quesadilla photo license confirmation (Grok), native-speaker check of Spanish and German (after release is fine;
  fixes go in 1.0.1).

## 2026-12-18: 1.0 submitted

- Version 1.0, build 1039 (commit 75a64e4), submitted for App Review at 4:26 PM ET by Grok on Graham's instruction.
  Release is manual: Graham presses Release after approval.
- Screenshots: six 6.9-inch PNGs from `screenshots/run-6`. Review notes include the two-device paragraph.
- Quesadilla photo license confirmed on Wikimedia Commons: CC0 1.0 Universal.
- After approval: Graham releases; Grok checks the live listing; merge `app/next` to `main` on Graham's merge go;
  native-speaker check of Spanish and German, with fixes in 1.0.1.

## 1.1 epic: See every family's recipes in one place (approved by Graham 2026-12-20)

**Goal:** People in more than one family see all their recipes together, without switching, while each family's
sharing stays exactly as it is.

**Stories**
1. As a person in two or more families, I want an "All families" view on home, so that I see every recipe I can see,
   without switching. All families sits at the top of the family menu; each card shows its family; chips filter by
   family. One family: nothing changes.
2. As a person adding a recipe from All families, I want to choose the family first, so that a recipe never lands with
   the wrong people. Inside one family, Add goes straight there.
3. As a person reading a recipe, I want to see which family it's in and how many people can see it, so that I know who
   will see my questions and answers.
4. As the person who shops, I want one shopping list, shared with the family I choose, so that ingredients from any
   family's recipe go on the list I actually shop from. Items show the recipe they came from, including recipes from
   other families (Graham, 2026-12-20). People in one family keep today's behavior.
5. As someone who copied a recipe to another family, I want it to show once in All families, labeled with every
   family it's in, so that I don't see it twice but know where it lives (approved by Graham 2026-12-20).
   - Given a recipe copied to another family with the same text, when All families shows, then one card shows, labeled
     with both families ("3 families" for three or more).
   - When I open it, then a chip for each family shows, and each family's questions, answers and videos stay its own.
   - Given I edit a recipe that's in more than one family, when I save, then I choose "Change it in both" or "Only in
     [family]". Only in one splits it into two cards; the changed one says "Changed from the [family] recipe".
   - Only the adder edits text; anyone else uses Make my version, as today.
   - New copies carry a link to the original (new Recipe field `copyOf`, Development schema first; the production
     deploy needs Graham's go). Older copies group when title, adder and steps all match.
   - Mockups: design canvas page "Copied recipes show once".

**Out of scope:** nesting families; one list shared with several families; "Share this list with…" for holidays.

**Data safety review (Opus, 2026-12-20)**
- All families only shows, on this iPhone, what each family already shows this person; nothing is copied or shared.
  Opening a recipe moves to its family first, so questions, answers and notes stay in that family.
- Add from All families can't continue until a family is chosen; the sheet says who will see it.
- The shopping list: in two or more families it starts out shared with the family the person started (else the open
  one). Items already on other families' lists stay where they are, for those families; nothing is moved between
  families. "Only this iPhone" keeps the list off iCloud. Recipe titles from other families appear on items (approved).
- Copied recipes (story 5): grouping happens only on this iPhone, for families the person is already in; nothing is
  shared or moved, and threads stay with their family. "Change it in both" writes only to families the person is in.
- Fable's security review applies before the 1.1 ship go.
