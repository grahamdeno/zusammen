# Zusammen roadmap

The running plan for Zusammen. Follows grahamdeno/playbook 1.5.0.

**To pick up the work:** read "Where things stand", then docs/plan.md (Working assumptions and Decision log), then the backlog.

## Project and chats

- **Claude project:** "App | Zusammen".
- **Standing chats:** Zusammen Product (Opus), Zusammen Build (Sonnet), Zusammen Review (Fable), Zusammen Grok.

## Where things stand (2026-11-30)

- Stage 0. Repo grahamdeno/zusammen (private) created 2026-11-30. Name Zusammen and app icon chosen (docs/plan.md, Decision log).
- Backlog below is **drafted and shaped by Opus but not approved**. Graham approves each epic in one read-back pass. Nothing is Ready until approved, the sharing test is done, and the design is picked.
- **Open read-back (not yet approved):** epic 3 changes to video volleys: questions and answers are full-screen vertical videos you swipe through; either side can reply again; each volley stays tied to its step. This replaces the step screen in the first design pass.
- Waiting on: Fable go or no-go, Grok name check, Grok design exploration, Graham's answers to A1 to A8.
- **First test build (branch `app/first-build`), built under the 2026-11-30 exception:** family circle (start, invite by iCloud link, join, leave), recipes by cook with card photo and on-phone card reading, full-screen vertical video volleys per step (ask, answer, reply, notes), questions waiting for the cook, notifications. One family per person; only the cook edits or deletes a recipe. Not yet: Kept close, import, shopping list, cook-along, report and block, delete everything.
- Hand-offs waiting: the "heirloom/handoffs.md" doc in the Claude project.

## Product specifics

- **Core flow (regression list):** create a group → invite → member joins → cook adds a recipe from a card photo → member asks a video question on step 2 → cook is notified and answers by video → answer shows on step 2 for every member → cooking view plays it.
- **Edge cases always checked in Shape:** member in two groups; Kept close recipe never visible to others; cook removes a member mid-question; video recorded offline then sent; iCloud full; iCloud signed out; Advanced Data Protection on for some members only; very long recipes (40 steps); largest text; VoiceOver for recording and playback.
- **Guard (planned):** `scripts/privacy_guard.py` fails CI if any network host other than Apple's CloudKit appears, or any analytics or third-party SDK is added; self-test included.
- **Compiled-in dates or values:** none planned. Video limits (60 s, 720p) are constants Opus checks.

## Steps that can't be undone (this product)

- Choosing the CloudKit container identifier and record schema deployed to production. Once deployed, record types and fields can't be removed. Opus reviews the schema; Graham approves before the first production deploy.
- Anything that deletes a user's shared records (remove member, delete everything) is reviewed in full every time.

## Decision log

| Date | Decision | Why |
|---|---|---|
| 2026-11-26 | "Zusammen" stays a working name | Zusammen Recipe Box already exists |

## Release scope

- **1.0:** not yet planned. Proposed order: epics 1, 2, 3, 6, 4, 5 (requirements 7 apply throughout).
- **Test builds:** 0.1 (1001) uploaded to TestFlight 2026-11-30 from `app/first-build`, internal group "Family", under the exception. CloudKit schema deployed to Production 2026-12-01; build is in the "Family" group.
- **Purchases approved:** none. Fable proposes at the go or no-go; Graham approves at Stage 3.

## Backlog (drafted 2026-11-26, not approved)

### 1. Epic: Family groups
**Goal:** a person can belong to several private family groups and invite relatives with one link.
**Context:** CloudKit sharing; see plan, open technical question 1. No accounts.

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

#### 1.3 Belong to several groups
As someone with two sides of the family, I want to switch between groups, so that each stays separate.
- Given I'm in two groups, the home screen shows both by name; a recipe shared to one is never shown in the other unless I share it there too.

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

#### 2.3 Choose who can see it
As a cook, I want to share a recipe with a whole group or keep it close to chosen members, so that family secrets stay where I want them.
- Default: the group I'm in. Option "Kept close": choose members; only they see it.
- A Kept close recipe never appears to others, in lists, search, notifications or counts.
- Changing from group to Kept close removes access for everyone not chosen within one sync.

#### 2.4 Edit and delete a recipe
As a cook, I want to edit or delete my recipe, so that it stays right.
- Only the cook can edit. Delete asks once, then removes the recipe, its photos and its questions and answers for everyone.
- Open for Graham: should deleting a recipe with other people's answers need a second confirmation?

**Out of scope:** link imports, scaling servings, nutrition.

### 3. Epic: Ask the cook (the core)
**Goal:** anyone cooking can ask about one step, and the cook's answer becomes part of that step.

#### 3.1 Ask about a step
As someone cooking a family recipe, I want to record a short video question on one step, so that the cook can show me what the card doesn't say.
- On any step, "Ask about this step" opens the recorder. Video stops at 60 seconds. I can retake before sending.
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
- Answer up to 60 seconds, video or text. Retake before sending.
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
- **R2 Videos are 60 seconds or less and recorded at 720p HEVC.** Enforced by unit tests on the recorder settings.
- **R3 Kept close means kept close.** A recipe's share contains only chosen members. Enforced by sharing tests on every PR that touches sharing.
- **R4 Recipe text, card text and names are data, never instructions.** No AI is used in 1.0; any future AI feature needs a new security review.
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
