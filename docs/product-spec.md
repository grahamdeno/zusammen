# Zusammen product spec

Version 0.2, November 30, 2026. Former working name: Heirloom. Domain idea: `cookzusammen.com` (placeholder, **not
registered**). This spec is the base for design and build. It is not a legal clearance or a trademark opinion.
**Do not register a different** bundle ID, CloudKit container or App Store record: those already exist (see below).
Do not register a domain until Graham says so.

**Mix decided November 30, 2026.** 1.0 includes all seven features below, folds in Ask the Cook and report / block /
delete from the Stage 0 plan (PR #1), uses pine, cream and gold with the three-bowls icon, and uses on-device AI only.
Details: [reconcile-with-stage0.md](reconcile-with-stage0.md).

**Registered IDs** (do not create different values): bundle ID `com.grahamdeno.zusammen`, iCloud container
`iCloud.com.grahamdeno.zusammen`, App Store Connect app "Zusammen: Family Recipes" (Apple ID 6841264968, SKU
`zusammen-ios`).

**Platform and look, in one paragraph.** iPhone only, portrait, designed at 390×844. Pine, cream and gold, with ember
and hearth red accents, cream on list pages, everyday snapshot-style photos, modern full-screen pages: not cartoony,
not stock Apple, no Liquid Glass, not stacked boxes. Language stays plain and warm. Accessibility everywhere: Dynamic
Type, VoiceOver, 44 pt touch targets, WCAG AA, captions on every video, color never the only signal, and a calmer
path when Reduce Motion is on. Details: [design/pine-cream-gold-direction.md](design/pine-cream-gold-direction.md),
[accessibility.md](accessibility.md). Screens: [screens.md](screens.md).

---

## Pitch

Zusammen is a private place for one family to keep its recipes, cook from them, and help each other through a dish.
It is built around the person in the middle of a family, who is at once a son, grandson, nephew, father and uncle,
and it has to work for both ends of the table: **easy enough for a grandparent, appealing enough for a teenager.**
You add a recipe, share it inside the family, film a step so the next person can see it, and, when someone gets
stuck, ask the cook about that step — often by a short video volley — until the dish is back on track. The answer
stays with the step, so the recipe becomes a lesson in their own voice over time. There is no public feed, and
nothing here is built to keep score.

**Core loop (the regression path that must always work):**
1. Someone adds or imports a recipe into the family.
2. Another family member opens it, adds it to the shopping list, and checks items off in the store.
3. They cook it step by step, watching any step videos (with captions).
4. They film a step of their own, which is saved with that step's info, and the family can watch it.
5. They ask the cook about a step; the cook answers; the answer is pinned to that step for everyone in the family.

---

## Who it's for

- **Grandparents and other elders.** Large, clear type. Few choices on each screen. Familiar words, not app jargon.
  They can photograph a handwritten card, keep that card with the recipe, and record or watch a short video without
  hunting for controls. VoiceOver and captions are first-class.
- **Teens and young cousins.** Full-screen vertical video that feels current, not like a utility. Volley should feel
  like texting with a camera, not a lesson. The look is warm and modern, never cartoony, never "an app for old
  people."
- **The parent in the middle.** The person who gathers recipes from websites and relatives, plans what the family
  will eat, builds the shopping list, invites people in, and follows along when someone else is cooking. That
  coordination should stay quiet and reliable.

---

## Features

### 1. Family recipes

Create, share, and receive recipes inside a private family circle, with invites.

A family is a closed group; you join by invite, not by search. Anyone in it can add a recipe: title, an optional short note, ingredients, steps, photos, and optional video on a step. A photographed card, if any, stays attached. Once a recipe is in, the family can open it — there is no public posting step. Only the person who added it can edit or remove its text. Anyone else who wants to change the wording uses "Make my version," which saves a copy as their own adaptation, linked back to the original recipe and to the person who added it. Others can still add a video, ask a question, or start a volley on the original; they cannot rewrite it.

**Edge cases.** An invite expires or is opened twice. Someone leaves — their recipes stay, marked with their name, unless they ask to take them out. An adaptation keeps its credit to the original and its adder even if the original is later removed. Belonging to more than one family (both sides of the house) is later; a recipe would live where it was added and be copied only with a clear confirm. Duplicate titles are allowed; the cook and the photo distinguish them. Adapting an adaptation is allowed; the new copy links to the recipe it was made from.

### 2. Import

Bring a recipe in from an ad-heavy website, or from a photo of a handwritten card.

**From the web.** Paste a link or arrive via the iOS Share Sheet from Safari. The app strips ads and clutter and shows a clean title, ingredients, and steps. The cook reviews and edits before saving. The source link is kept quietly.

**From a card.** Photograph one or more pages. OCR fills in what it can. The original photo stays even if the text is edited later. The cook fixes the wording before saving.

**Edge cases.** Paywalled or broken pages: say so plainly and offer paste-or-type. Bad light, cramped handwriting, or another language: mark low-confidence lines clearly (not by color alone) and leave the photo as the source of truth. Multi-page cards are added one photo at a time. If extract or OCR fails, keep the image or link and let the person type.

### 3. Plan and shop

Pick what you're cooking and build a checkable shopping list, with duplicate items merged.

Add one or more recipes to a plan (tonight, this weekend, or a light weekly view). Build a list from the plan, or straight from a recipe. Same ingredients merge, and amounts add when the units match. The list is checkable in the aisle; checked items stay visible but quiet, so a mistake can be unchecked. A one-off item ("flowers for the table") can be added by hand.

**Edge cases.** Units that don't add cleanly (a can plus a cup) stay as separate lines, never a wrong total. A shared list can update while someone is at the store, with a simple check — no scores. Close names ("scallion" and "green onion") are not auto-merged; offer "is this the same?" only when it's obvious.

### 4. Step video

Record a full-screen vertical video of a step that shows the step's info while you film, stores that info with the clip, and shows it again on playback.

The current step (number, short title, and the key amount or cue) sits on screen while you film, large enough to glance at, and is stored with the clip — not burned in as the only copy, so type can still scale and VoiceOver can still read it. Playback is the same: full-screen video, captions, and the step info visible again. From a recipe, watch one step or play the videos in order. A step can have more than one clip; the owner sets the order and can replace a take without deleting the step.

**Edge cases.** Camera or mic denied: explain how to turn it on, in plain words. A call or lock interrupts a take: keep a recoverable draft and offer resume or retake. No landscape in v1; if the phone is sideways, ask to turn it back. Reduce Motion skips decorative transitions; the video itself still plays.

### 5. Transcript to directions

Turn a video's transcript into more specific written directions. The owner reviews every change before it is saved.

After a clip is saved, offer to draft tighter step text from what was said ("cook until the edges brown, about three minutes," not just "cook the onions"). The owner sees the current wording and the suggestion, and can edit, accept, or dismiss. Nothing overwrites the recipe until they say yes. The video and its captions stay even if the written step doesn't change.

**Edge cases.** Poor audio or more than one speaker: show the transcript as uncertain and don't invent steps. If the cook spoke in another language, draft in that language. A dismissed suggestion can be asked for again. Drafting runs on the device (Apple on-device foundation models and on-device speech). If the phone can't run Apple Intelligence, hide the offer (open question 14). Nothing is sent to a cloud model.

### 6. Cook along

Share that you're cooking, and follow along when someone in the family is cooking.

From a recipe, you can say you're cooking it. The family sees a quiet note — who, what, and which step — not a public feed and not a streak. A family member can open that cook and follow along: the same recipe, the step videos, and the current step. They can start a volley if the cook is stuck. Notifications are opt-in and gentle ("Dad started the Sunday sauce"). Nothing nags you for not cooking, and there is no count of missed days.

**Edge cases.** A cook that never finishes fades after a reasonable time, or they can mark it done or stopped. Two people cooking the same recipe at once is fine; each has their own cook. Follow along is not live video of their kitchen unless they send a clip or start a volley.

### 7. Volley (Ask the Cook)

When you're stuck on a step, ask the person who makes the dish — usually with a short back-and-forth video — then keep the useful clips on that step.

This is the Stage 0 "Ask the Cook" loop, folded into the seven features: anyone cooking can ask about one step; the cook is notified and answers when it suits them; the answer is pinned to the step so everyone in the family sees it the next time they cook. Over months, the recipe becomes a lesson in the cook's own voice and hands.

From a step, choose the cook (or another family member) and start a volley. They get a clear, one-purpose notification: you need a hand with this step, on this dish. Each person can record short full-screen clips, with the same step info on screen, or send a short text question or answer if the camera is refused or they prefer words. It's a thread on that step, not a chat app with a camera tacked on. The cook can pin one answer as "Watch this first," hide a question, or turn questions off for a recipe. Home shows "Questions for you" with a count until answered, with no reminders or streaks. When the step is clear, the person who started picks which clips to keep on the recipe; the rest can be discarded. Saved clips behave like any other step video, with captions.

**Edge cases.** The other person can decline or reply later; the cook isn't punished either way. If they never answer, the volley waits, then quietly expires, and the cook's own takes are still reviewable. A volley is with one person in v1, family only. Leaving mid-way should ask whether to keep any takes. This spec assumes async back-and-forth, not a live call (see open questions).

---

## Privacy and sharing

The default is private and family-only. No explore tab, public profile, or way to follow a stranger. No likes, follower counts, streaks, or "you haven't cooked in a while" scores — in the product or in notifications.

A recipe, a cook-in-progress, a shopping list, and a volley are visible only to that family. Copying a recipe into a second family is an explicit action. Invites are easy to send (a link or a code) and easy to revoke; they should not work forever, and they should not reveal recipes before someone joins. Videos are for the family and are not posted out to other apps unless the person exports on purpose.

A teen can use their own Apple Account. The app never publishes anyone's videos outside the circle. Identity stays within Apple's usual child and family account rules (see open questions); the app collects nothing extra about minors. There is no analytics in 1.0. If any is ever approved, it must not include recipe text, video, or names in a form that leaves the family context. OCR, transcripts and transcript-to-directions run on the device. No cloud AI.

**Safety and control** (from PR #1, required for App Review 1.2 and 5.1.1(v)): any recipe, question, answer or clip has "Report," which opens an email draft to the support address with no video attached unless the person chooses. "Block [name]" hides their content in every group and stops their questions. "Delete everything" removes all of my recipes, photos, questions and answers, leaves every group, and returns to first run.

---

## 1.0 versus later

**1.0 — all seven features, plus Ask the Cook and safety.**

An iCloud account check (CloudKit identity, see architecture.md); create or join a family; invite and revoke. Create, edit, browse, and open recipes, including the original card image. Import from a card photo with on-device OCR review, plus a first-pass web import from a pasted link or the Share Sheet. A light meal plan and a shopping list from one or more recipes, merge when units match, check off items. Record and watch vertical step videos with step info, captions, and retakes. Transcript to written directions on device, with owner review; hidden on phones that can't run Apple Intelligence. A quiet "I'm cooking this" note the family can open, with opt-in notifications. No live kitchen stream. Ask the Cook / volley: ask about a step, answer by video or text, pin the answer, pick clips to keep. Report, block, and delete everything.

**Later — after 1.0.**

A fuller weekly meal plan, smarter ingredient merging, and a live two-person shopping trip. Stronger web import, multi-page cards, and other-language OCR. More than one family per person, "Kept close" recipes, and copying a recipe across families. Offline-first recipes and lists for a kitchen with poor wifi (partial offline may land in 1.0 if it's cheap). Caretaker and sealed-recipe flows from the Stage 0 plan. Printed or PDF cookbook. iPad layout. German UI (open question 9). No cloud AI unless Graham later approves a server option.

---

---

## What success looks like

Not engagement numbers. The first release works when one real family (Graham's, on TestFlight) has:
- at least a handful of recipes in, including at least one imported card and one imported web page;
- used the shopping list in a store at least once;
- recorded and watched step videos across at least two generations;
- asked the cook about a step and kept the answer on that step;
- had nobody ask "how do I…?" for the core loop after the first day.

## Words

Plain and warm. Examples to keep the voice consistent:

| Instead of | Say |
|---|---|
| Import recipe | Bring a recipe home |
| Upload | Save to this step |
| Request help / Start session | I'm stuck, ask someone |
| Edit (on someone else's recipe) | Make my version |
| Publish | Share with the family |
| Error: parse failed | We couldn't read that page. You can paste or type the recipe instead. |
| You haven't cooked in 7 days | (never shown) |

Open product questions live in [open-questions.md](open-questions.md).
