# Reconcile this build package with the Stage 0 docs (PR #1)

Two sets of docs were written on the same day from two chats:

- **PR #1, `docs/stage0-setup`** (Opus, Zusammen/Heirloom Product): docs/plan.md, roadmap, CLAUDE.md, Sonnet log,
  design system 0.1. Concept "Ask the Cook". Its PR body says "Merged on Graham's go", but it is still **open**, not
  merged. This PR does not edit or comment on that branch.
- **This PR, `docs/build-package`** (Grok, Heirloom/Zusammen Grok): product spec, screens, design direction,
  accessibility, architecture, data model, build plan, open questions, concept mockups.

**Graham's mix, decided November 30, 2026** in the Grok chat: keep all seven features in 1.0, fold in Ask the Cook
and PR #1's safety features, use the pine / cream / gold palette and the three-bowls icon, and put on-device AI in
1.0 (no cloud AI). The sections below record what that settles and what is still open. Opus should fold the settled
items into CLAUDE.md, plan.md and the roadmap when those files are updated (on a branch, not by editing PR #1 here).

The repo is **public**.

## Settled November 30, 2026

| Topic | Decision |
|---|---|
| 1.0 scope | All seven features from this package: create/share/receive recipes; import from websites and handwritten cards; meal plan + checkable shopping list; full-screen step video capture; transcript to directions; share progress / follow along; volley video help with clips saved to the step. Fold in Ask the Cook (ask about a step, the cook answers, the answer is pinned and stays with the step, including text questions when the camera is refused, "Questions for you", pin "Watch this first", and the cook can turn questions off) and PR #1's safety features (report, block, delete everything). Do not cut any of the seven. |
| Palette | Claude's pine `#23402F`, cream `#F5EFE4` and gold `#D9A441`, with ember `#E0664F` and hearth `#A3322A` (and gold-deep `#A8741F`) as PR #1 defines them. Design direction and tokens in this package were rewritten to match; every text/background pair in the app must still be WCAG AA. Concept mockups in docs/design/mockups were made in plum and copper and show layout only. |
| Icon | Claude's three nested bowls with fading heat, on pine (approved in PR #1). |
| AI | On-device AI is in 1.0: Apple on-device foundation models and on-device speech for transcript-to-directions, Vision OCR for card import. No cloud AI. |
| IDs | No longer proposed. Registered: bundle ID `com.grahamdeno.zusammen`, iCloud container `iCloud.com.grahamdeno.zusammen`, App Store Connect app "Zusammen: Family Recipes" (Apple ID 6841264968, SKU `zusammen-ios`). Do not create different values. |
| Safety | Report, block, delete everything (App Review 1.2, 5.1.1(v)) are in 1.0 (build plan M6b). |
| Display type | **Bricolage Grotesque** for display and headings (SIL Open Font License, bundled, including `OFL.txt`). Body and interface stay in the system font (SF Pro). Headings scale with Dynamic Type through custom font metrics (`Font.custom(_:size:relativeTo:)` / `UIFontMetrics`). |
| Sharing in 1.0 | One family per person, one `CKShare` per family (the simpler model in this package). Several groups per person, "Kept close" recipes, and PR #1's hybrid zones move to later. Open question 2 is resolved. |
| Recipe text edits | **Decided December 1, 2026 (open question 3):** only the person who added a recipe can edit its text. Anyone else who wants to change it creates a copy saved as an adaptation, linked back to the original and its adder. Participants are read-only on others' recipes (enforced in the Store; CloudKit still uses one writable family share). |
| Clip limits | 90 seconds per clip, 1080p HEVC (portrait 1080×1920). Open question 11 is resolved. (PR #1 had proposed 60 seconds at 720p.) |
| Repo visibility | Public. PR #1's plan.md still says private; Opus should update it there. |

## Still open (needs Graham, or a later test)

| Topic | PR #1 (Stage 0 plan) | This package | Needs |
|---|---|---|---|
| App Group and share extension IDs | Not specified | `group.com.grahamdeno.zusammen`, `com.grahamdeno.zusammen.share` | Confirm whether the App Group is already registered; don't create a new one without Graham's go |
| Open questions 1, 4–10, 12–15 | — | Still open in open-questions.md | Graham |

Questions 2, 3, 11 and 16 are resolved above. Volley stays video, with text as the fallback when the camera is refused.

## What this package adds that PR #1 doesn't have

Full screen list (36 screens, plus safety actions on existing screens), a checked contrast table and tokens for the
chosen pine palette, an accessibility test checklist, the video pipeline with the step overlay stored as data, the
web and card import pipelines, a Core Data + CloudKit data model, milestones with Given/When/Then acceptance
criteria, and four concept mockups with their known slips (layout only; colors are outdated).
