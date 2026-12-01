# Zusammen roadmap

The running plan for Zusammen. It follows Graham's playbook (grahamdeno/playbook, version 1.5.0): the process,
roles, rules and item format live there and aren't repeated here. This file holds what's specific to Zusammen:
where things stand, decisions, the backlog and what shipped.

**To pick up the work:** read "Where things stand", then "Decision log", then "Release scope", in that order.

## Project and chats

- **Claude project:** "App | Heirloom" (working name before Zusammen).
- **Standing chats:** Heirloom Product (Opus), Heirloom Build (Sonnet), Heirloom Review (Fable), Heirloom Grok.

## Where things stand (November 30, 2026)

- Design and planning. No app code, no workflows, nothing registered (no bundle ID, App Group, CloudKit container,
  App Store Connect record or domain).
- Build docs added in the `docs/build-package` PR: spec, screens, design system, accessibility, architecture, data
  model, build plan, open questions, concept mockups.
- Logo and icon: being designed separately.
- **Next step: Opus** (Heirloom Product) reviews the docs, takes Graham's answers to docs/open-questions.md, and turns
  M0–M6 of docs/build-plan.md into approved roadmap items.

## Product specifics

- **Standing rules:** see CLAUDE.md, "Rules that must never be missed".
- **Core flow (regression list):** add or import a recipe → another member opens it → shopping list → check items →
  cook step by step watching step videos with captions → film a step → family watches it.
- **Edge cases always checked in Shape:** iCloud signed out; invite revoked or opened twice; member leaves; units
  that don't add; camera or mic denied; interrupted recording; AX5 text; VoiceOver; Reduce Motion.
- **Uploads and deploys:** see CLAUDE.md, "Uploads and deploys in this repo" (none yet).
- **Guard:** `scripts/privacy_guard.py` (arrives in M0) enforces: network only via CloudKit and the web importer; no
  third-party SDKs without Graham's go.
- **Websites:** none. `cookzusammen.com` is a placeholder idea, not registered.
- **Compiled-in dates or values:** none yet.

## Steps that can't be undone (this product)

- Creating the CloudKit container `iCloud.com.grahamdeno.zusammen` (containers can't be deleted).
- Deploying the CloudKit schema to Production (record types and fields can't be removed afterward).
- Registering the bundle ID and creating the App Store Connect record.

## Decision log

Newest first. Refined decisions only.

| Date | Decision | Why |
|---|---|---|
| 2026-11-30 | Name: Zusammen; domain idea cookzusammen.com held, not registered | Chosen in Heirloom Grok |
| 2026-11-30 | Palette: deep plum and copper, cream list pages, everyday snapshot photos | Chosen in Heirloom Grok |
| 2026-11-30 | Repo grahamdeno/zusammen created and made public | Graham's go |

## Release scope

- **1.0:** not yet planned. Proposed MVP: build-plan.md M0–M6.
- **Purchases approved:** none.
- **Go-aheads:** none yet.

## Backlog

To be written from docs/build-plan.md in the playbook's item format once Graham approves the milestones.

## Shipped

- Nothing yet.
