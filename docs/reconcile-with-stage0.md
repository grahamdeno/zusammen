# Reconcile this build package with the Stage 0 docs (PR #1)

Two sets of docs were written on the same day from two chats:

- **PR #1, `docs/stage0-setup`** (Opus, Zusammen/Heirloom Product): docs/plan.md, roadmap, CLAUDE.md, Sonnet log,
  design system 0.1. Concept "Ask the Cook". Its PR body says "Merged on Graham's go", but on November 30, 2026 at
  10:15 PM ET it was still **open**, not merged.
- **This PR, `docs/build-package`** (Grok, Heirloom/Zusammen Grok): product spec, screens, plum and copper design
  direction, accessibility, architecture, data model, build plan, open questions, concept mockups. Built from the
  direction Graham gave in the Grok chat.

This PR is additive. It doesn't change CLAUDE.md, README.md, docs/plan.md, docs/roadmap.md, docs/sonnet-log.md or
docs/design-system/, so the two PRs don't conflict. Where they disagree, **Graham picks**; Opus then folds the result
into CLAUDE.md, the plan and the roadmap, and updates or removes the losing side here.

## Where they disagree

| Topic | PR #1 (Stage 0 plan) | This package (Grok chat) | Needs |
|---|---|---|---|
| 1.0 scope | Core is "Ask the Cook" (video question on a step, cook answers, answer pinned). **Out of 1.0:** meal planning, grocery lists, link imports, AI | Seven features. MVP includes web link import, plan and shopping list, step videos with an on-screen step overlay, cook-along. Volley (≈ Ask the Cook) and transcript-to-directions come right after MVP | Graham: which is 1.0 |
| Palette | Pine, cream, gold, ember, hearth red (recorded as approved with the icon) | Deep plum and copper with cream list pages (picked in the Grok chat) | Graham |
| Icon | Approved: three nested bowls with fading heat, on pine | Was "being designed separately" when this package was written | Graham: keep the bowls icon with plum screens, recolor it, or move screens to pine |
| Display type | Bricolage Grotesque (proposed) | Source Serif 4 (proposed) | Opus/Graham |
| Sharing model | Several groups per person; a recipe can be "Kept close" to chosen members; hybrid zones (each cook's recipes shared read-only, a group space for questions) | One family per person in MVP, one `CKShare` per family, edit rights enforced in the app | Sonnet's sharing test (PR #1 open question 1) decides; data-model.md follows it |
| AI | "No AI is used in 1.0" | Transcript-to-directions on on-device Foundation Models, after MVP | Consistent if it stays after 1.0; Graham confirms |
| Question/answer length | 60 s, video or text answers | 90 s step clips proposed; volley clips video only | Graham |
| Safety | Report, block, delete everything (App Review 1.2, 5.1.1(v)) | Not covered | **Add to this package's build plan**; PR #1 is right |
| Repo visibility | Says private | Repo is now public (Graham's go in the Grok chat) | Opus updates plan.md |
| Chats | "App \| Zusammen", Zusammen Product/Build/Review/Grok | Same | — |

## What this package adds that PR #1 doesn't have

Full screen list (35 screens), a checked contrast table and tokens, an accessibility test checklist, the video
pipeline with the step overlay stored as data, the web and card import pipelines, a Core Data + CloudKit data model,
milestones with Given/When/Then acceptance criteria, and four concept mockups with their known slips.
