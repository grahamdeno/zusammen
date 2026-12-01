# Zusammen

A private family recipe-sharing iPhone app for cooking together across generations. *Zusammen* is German for
"together."

A family keeps its recipes in one private circle, imports them from cluttered websites and handwritten cards, plans
and shops from them, films short vertical videos of each step, and helps each other through a tricky step with a
back-and-forth video "volley." No public feed, no likes, no streaks.

## Status (November 30, 2026)

- **Stage:** design and planning. No app code yet.
- **Name:** Zusammen (former working name: Heirloom). Not a legal clearance or trademark opinion.
- **Domain:** `cookzusammen.com` is a placeholder idea only. It is **not registered**; nothing should be registered
  without Graham's go.
- **Logo and app icon:** not decided. Being designed separately. See [docs/design/logo-and-icon.md](docs/design/logo-and-icon.md).
- **Bundle ID, App Store Connect record, CloudKit container:** none created. Proposed values are in
  [docs/architecture.md](docs/architecture.md) and need Graham's go before anything is registered.

## Docs

Start with [CLAUDE.md](CLAUDE.md) (rules for the building agent), then:

| Doc | What it holds |
|---|---|
| [docs/product-spec.md](docs/product-spec.md) | Pitch, people, the seven features with edge cases, privacy, MVP versus later |
| [docs/screens.md](docs/screens.md) | All 35 screens across 8 flows, with what each must contain |
| [docs/design-system.md](docs/design-system.md) | Colors (with checked contrast), type, spacing, motion, components |
| [docs/design-system/tokens.json](docs/design-system/tokens.json) | The same tokens as data |
| [docs/accessibility.md](docs/accessibility.md) | Accessibility requirements and how to test them |
| [docs/architecture.md](docs/architecture.md) | Recommended stack, modules, sharing and privacy model, open technical decisions |
| [docs/data-model.md](docs/data-model.md) | Entities, fields, relationships and how they map to CloudKit |
| [docs/build-plan.md](docs/build-plan.md) | Phased milestones, MVP first, each with acceptance criteria |
| [docs/open-questions.md](docs/open-questions.md) | Product questions waiting on Graham |
| [docs/roadmap.md](docs/roadmap.md) | The running plan (playbook format) |
| [docs/design/mockups/](docs/design/mockups/) | AI-generated concept mockups (reference only, not final) |

## Public repo

This repository is public. It holds no keys, secrets, personal data or real family recipes. All people and dishes in
the docs and mockups are invented.
