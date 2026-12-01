# Zusammen: product plan

Status: Stage 0. Discovery done 2026-11-26; repo grahamdeno/zusammen (private) created 2026-11-30. Draft by Opus. Follows grahamdeno/playbook 1.5.0 (standards/discovery.md, templates/product-plan.md). Nothing in this plan is approved yet. Working assumptions are listed so Graham can correct them in one pass.

## Start here

- **What it is:** A private family recipe book where you can ask the cook about any step by video, and their answer stays with that step.
- **Where things stand:** Stage 0, 2026-11-30. Repo created; name and icon chosen. Open: Fable go or no-go, Grok name check for "Zusammen", Graham's answers to A1 to A8, the video volley read-back, Grok's independent design exploration.
- **Claude project:** "App | Zusammen" (created as "App | Heirloom"; rename pending). Chats: Zusammen Product (Opus), Zusammen Build (Sonnet), Zusammen Review (Fable), Zusammen Grok.
- **Repo:** grahamdeno/zusammen, created private 2026-11-30, made public the same day on Graham's go in the Grok chat.
- **Read next:** Working assumptions, then the Decision log, then docs/roadmap.md.

## Concept

- **Problem:** The dishes a family cares about most live in one person's hands. The written version, if any, leaves out what matters: how thick, how long, what "a little" means. When that cook isn't close by, or is gone, the knowledge goes with them.
- **Who:** Graham's family first, across several households. Then any family where one or two people hold the recipes and others want to learn them.
- **Today they:** photograph index cards, text each other, call mid-recipe, or record one holiday video nobody can find later.
- **What exists:** about a dozen private family cookbook apps (Family Recipe Cookbook, Family Forever Recipes, Fogón, galleybook, Reci, Heirloom Recipe Box) and two capture apps (Dishtory, Make It Like Mama). All treat a recipe as finished text or a one-time recording. None lets you ask the cook a question later.
- **This app's difference:** you can ask the cook about one step, and their answer becomes part of that step.
- **Core loop:**
  1. A cook adds a recipe (typed, or a photo of the card turned into text on the phone) and shares it with a family group.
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

## 1.0 scope (proposed)

| In 1.0 | Why |
|---|---|
| Several family groups per person; invite by link; join; leave; remove a member | Families overlap (each spouse's side) |
| Recipe: title, the story behind it, ingredients, steps, photos | The basics every competitor has |
| Card photo kept as the original, plus text read on the phone into editable steps | The card is a keepsake; the text makes it usable |
| Visibility: whole group, or "Kept close" to chosen members | What "secret" means for 1.0 |
| Ask about a step by video (60 seconds) or short text | The core difference |
| Cook answers by video or text; answer pinned to the step | The core difference |
| Cooking view: one step at a time, screen awake, answers play in place | Where the answers are used |
| Notifications for new questions, answers and recipes | Async loop needs them |
| Report, block, remove member, delete my content, delete everything | Guideline 1.2 and 5.1.1(v) |

| Out of 1.0 | Why |
|---|---|
| Android or web | CloudKit is Apple only; avoids running a server |
| Public recipes, followers, feeds | Private by design |
| Meal planning, grocery lists, link imports, AI recipe generation | Crowded; not the difference |
| Caretaker for a cook who has died; sealed recipes opened later | Sensitive; designed for, built after 1.0 |
| Printed or PDF cookbook | Good paid feature later |
| iPad layout, Watch | Phone first |

## Platform check

- **Apple features:** AVFoundation camera and microphone recording; VisionKit document camera and Vision text recognition (on the phone) for cards; CloudKit sharing (CKShare); push notifications through CloudKit subscriptions; idle timer off in cooking view.
- **Permissions and purpose strings:**
  - Camera: "Zusammen uses the camera to record questions and answers about a recipe step, and to photograph recipe cards."
  - Microphone: "Zusammen records sound with your video questions and answers."
  - Notifications: asked after the first question is sent or the first recipe is shared, not on first launch.
  - Photos: the system photo picker, which needs no permission.
- **Leaves the phone:** recipes, photos, videos, and group membership, stored in the owner's iCloud through CloudKit and shared only with invited family. No server of Graham's, no accounts, no analytics, no third-party SDKs. The security review applies (data leaves the phone).
- **Running costs:** about $0 at 10, 1,000 and 10,000 users with CloudKit, because private and shared data count against each user's own iCloud storage. With a server of our own instead (needed only for Android), roughly $0, $20 to $50 a month, and several hundred a month respectively, mostly video storage and bandwidth (estimate at about 1 GB per user).
- **Video size:** 60 seconds at 720p HEVC is about 10 to 15 MB. A busy cook answering 100 questions uses about 1.5 GB of their iCloud. The app shows how much space Zusammen uses.
- **Review risks:**
  - 1.2 user-generated content (medium): report, block, remove member, and a contact address. Private groups lower the risk but don't remove the requirement.
  - 4.3 spam (medium): crowded category. The listing and screenshots lead with asking the cook.
  - 5.1.1 data collection (low): plain purpose strings; the app works, reduced, if camera is refused (text questions).
  - 5.1.1(v) account deletion (low): no accounts; "Delete everything" removes the user's records and leaves their groups.
  - 3.1.1 payments (low): any unlock through in-app purchase.
- **Open technical questions (Sonnet runs a small test once the repo exists, before the build):**
  1. Sharing model. CloudKit permissions are per share, not per record type. A member who can post questions into a shared space can, technically, edit recipes in it. Test the proposed hybrid: each cook's recipes live in the cook's own iCloud space shared read only with the group; questions and answers live in a small group space everyone can write to. Confirm the app can add a new group member to every cook's share without each cook doing anything by hand.
  2. Whether shared videos stay end-to-end encrypted when Advanced Data Protection is on for everyone, and what happens when it's on for some members only.
  3. Upload and notification timing on a weak connection for a 15 MB video.

## Copy deck (first draft, Opus)

- **App Store name:** pending Grok's check. **Subtitle (30 max):** "Ask the cook. Keep the answer." (30)
- **Onboarding line:** "Your family's recipes, taught by the people who make them."
- **Buttons:** "Start a family group" · "Join with an invite" · "Add a recipe" · "Ask about this step" · "Answer" · "Cook this"
- **Empty group:** "No recipes yet. Add the one everyone asks you for."
- **Empty step:** "No questions yet. Stuck here? Ask."
- **Question sent:** "Sent to [name]. You'll get a notification when they answer."
- **Kept close:** label "Kept close"; helper "Only the people you choose can see this recipe."
- **Leaving a group:** "Leave [group]? Your recipes stop being shared with them. Your answers on others' recipes stay with those recipes." Open for Graham: should a leaving cook's answers stay or go?
- **Storage:** "Zusammen uses [size] of your iCloud."

## Working assumptions (Opus, 2026-11-26; Graham to confirm or correct)

| # | Question | Assumed | Changes if wrong |
|---|---|---|---|
| A1 | One family group or several? | Several per person | One group simplifies sharing a lot |
| A2 | What "secret" means | Private to the family by default, plus "Kept close" to chosen members. Sealed recipes later | Sealed recipes need dates or events and caretakers |
| A3 | Android relatives | iPhone only for 1.0 | Android means a server, accounts, costs, a bigger security review |
| A4 | Handwritten cards | Keep the original photo and read it into text on the phone | Text only is simpler but loses the keepsake |
| A5 | Who can ask | Anyone in the group; the cook can turn questions off per recipe | |
| A6 | Cook who can no longer answer | Answers are kept forever; a caretaker role comes after 1.0 | Building it into 1.0 adds a sensitive flow |
| A7 | Answers by a member who leaves | Stay with the recipe | Removing them weakens the lesson |
| A8 | Price model | Free for the core job; cooks never pay to answer. One-time unlock (Fable to propose) | |

## Repo

Created private on 2026-11-30, then made public the same day on Graham's go (free Actions minutes). Private notes stay in Claude docs. The original case for private: The repo will hold the sharing model and data-safety design for private family content, and the plan may later include caretaker and sealed-recipe flows. Cost: Actions minutes on GitHub Free (Mac minutes count ten times). 

## Decision log

Newest first. Refined decisions only. Everything above that is not in this log is a proposal or an assumption until Graham approves.

| Date | Decision | Why |
|---|---|---|
| 2026-12-01 | CloudKit schema deployed to Production: Family, Recipe, Step, Clip (docs/cloudkit-schema.md), no indexes | Graham's go; Grok deployed. Fields can be added later, never removed |
| 2026-11-30 | Exception to the playbook: carry Zusammen to a TestFlight build on Graham's phone without stopping except for what only he or Grok can do | Graham's instruction |
| 2026-11-30 | Repo made public | Graham's go in the Grok chat |
| 2026-11-30 | Repo grahamdeno/zusammen created, private | Holds the sharing and data-safety design for private family content |
| 2026-11-30 | App icon: three nested bowls (grandparent, parent, child) with three lines of heat fading as they rise, on pine green. Palette: pine, cream, gold, ember, hearth red. Canvas "Zusammen logo and app icon"; see docs/design-system | Graham picked direction C, then the fading heat steam |
| 2026-11-30 | Name: Zusammen (German for "together"), pending Grok's App Store and trademark check | Family's German roots; the app is about generations cooking together |
| 2026-11-26 | "Heirloom" was a working name only and won't ship as the store name | Heirloom Recipe Box is already on the App Store |

## Next steps

- [ ] Go or no-go (Fable, Zusammen Review). Discovery requires it for every new product; the repo was created before it ran.
- [ ] Name check for "Zusammen" (Grok, Zusammen Grok).
- [ ] Graham answers A1 to A8 and the video volley read-back (Opus, Zusammen Product).
- [ ] Grok's independent design exploration comes back; Opus compares it with the first pass; Graham picks (Opus).
- [ ] Sonnet: technical test of the sharing model (open questions 1 to 3), on a branch, development environment only.
- [ ] Grok: App Store Connect record and bundle ID once the name is approved (permanent).
