# Zusammen data model

Core Data entities, synced with `NSPersistentCloudKitContainer`. **Shared** entities live in the family's share zone
(shared store for participants, private store's share zone for the owner). **Private** entities never leave the
person's own private database. All attributes are optional or defaulted, relationships optional with inverses, no
unique constraints (CloudKit rules). IDs are `UUID` attributes set on creation, used for stable references and tests.

## Diagram

```
Family ─┬─< Member
        ├─< Recipe ─┬─ adaptedFrom → Recipe (optional)
        │           ├─< Ingredient
        │           ├─< Step ─┬─< StepClip ──1 CaptionTrack
        │           │         ├─< DirectionSuggestion
        │           │         └─< Volley ─< VolleyClip
        │           ├─< RecipePhoto
        │           └─< SourceCardPage
        ├─< PlanEntry >── Recipe
        ├─< ShoppingList ─< ShoppingItem ─< ShoppingItemSource >── Ingredient
        └─< Cook >── Recipe, Member
```

## Shared entities

### Family (root of the CKShare)
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| name | String | The family's own choice; default "Our family" |
| createdAt | Date | |
| ownerMemberID | UUID | The member who created it (also the share owner) |

### Member
A family member as the family sees them. Mirrors a `CKShare.Participant`, but holds the display name the family uses.
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| cloudKitUserRecordName | String | Links to the participant; used to know "is this me" |
| displayName | String | "Oma Liesel", "Uncle Ray" (what the family calls them) |
| photo | Binary (external) | Optional snapshot, small (≤ 512 px) |
| joinedAt | Date | |
| hasLeft | Bool | Kept so recipes keep attribution after someone leaves |

### Recipe
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| title | String | Duplicate titles allowed |
| note | String? | Short personal note ("Make it the day before") |
| servings | String? | Free text ("6 to 8") |
| addedBy | → Member | Attribution; the only person who can edit this recipe's text |
| createdAt, updatedAt | Date | |
| sourceURL | String? | For web imports; shown quietly |
| sourceKind | enum String | `typed`, `web`, `card`, `adaptation` |
| adaptedFrom | → Recipe? | If this is an adaptation, the recipe it was copied from. Inverse: `adaptations`. Optional, so an original has none |
| adaptedFromTitle | String? | Title of the original at the time of the copy, kept for credit if the original is later removed |
| adaptedFromAddedByName | String? | Display name of the original adder at the time of the copy, for the same reason |
| isRemoved | Bool | Soft delete so a mistaken removal can be undone for 30 days (proposal) |

Only `addedBy` can change a recipe's title, note, servings, ingredients and steps (and can remove it). Everyone else
creates a new Recipe they own, with `adaptedFrom` set. Clips, questions and volleys may still be added on the
original by any family member.

### Ingredient
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| order | Int16 | |
| rawText | String | As written ("2 cups flour, sifted") — the source of truth |
| quantity | Double? | Parsed, nil if unclear |
| unit | String? | Normalized unit code (`cup`, `g`, `tbsp`, `can`, …) |
| name | String? | Parsed name ("flour") for merging |
| section | String? | "For the topping" |

### Step
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| order | Int16 | Displayed as "Step n of N" |
| text | String | Owner-editable direction |
| shortTitle | String? | For the video overlay ("Lay the apple slices") |
| cue | String? | Key amount or cue ("Apples · thin slices", "about 3 minutes") |

### StepClip
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| order | Int16 | Owner sets order |
| video | Binary (external) | HEVC .mov/.mp4, portrait |
| poster | Binary (external) | Still frame for lists |
| durationSeconds | Double | |
| recordedBy | → Member | |
| recordedAt | Date | |
| stepSnapshot | Binary (JSON) | `StepOverlay` as it was at record time: number, shortTitle, text, cue |
| label | String? | One line ("How thin to slice") |
| transcript | String? | Plain text |
| origin | enum String | `recorded`, `volley` |

### CaptionTrack
| Field | Type | Notes |
|---|---|---|
| segments | Binary (JSON) | `[{start, end, text}]` |
| language | String | BCP-47 |
| isEdited | Bool | Owner corrected it |
| status | enum String | `ready`, `pending`, `failed` |

### RecipePhoto / SourceCardPage
| Field | Type | Notes |
|---|---|---|
| image | Binary (external) | Card pages kept at full resolution; photos resized to 2048 px long side |
| order | Int16 | |
| ocrText | String? | SourceCardPage only: recognized text as first read |
| ocrLines | Binary (JSON)? | SourceCardPage only: lines with confidence, for "Check this line" marks |

### DirectionSuggestion
| Field | Type | Notes |
|---|---|---|
| fromClip | → StepClip | |
| suggestedText | String | |
| status | enum String | `pending`, `accepted`, `edited`, `dismissed` |
| decidedBy | → Member? | Must be the recipe's `addedBy` for accept |

### PlanEntry
| Field | Type | Notes |
|---|---|---|
| recipe | → Recipe | |
| day | Date? | nil = "sometime this week" |
| plannedBy | → Member | |

### ShoppingList / ShoppingItem / ShoppingItemSource
| Entity | Fields |
|---|---|
| ShoppingList | id, name ("Sunday: apple kuchen"), createdAt, isShared (Bool) |
| ShoppingItem | id, displayName, quantity (Double?), unit (String?), aisle/section (String: Produce, Pantry, Dairy, Meat, Other), isChecked, checkedBy (→ Member?), isManual (one-off items), order |
| ShoppingItemSource | links an item to the `Ingredient`(s) it came from, so a bad merge can be split and amounts recomputed |

Merging rules (in `Domain/ShoppingMerge`, unit tested): same normalized name **and** compatible unit → add
quantities (convert within volume or within weight only). Different or unknown units → separate lines, never a
wrong total. Near-synonyms ("scallion" / "green onion") are never auto-merged.

### Cook
| Field | Type | Notes |
|---|---|---|
| recipe | → Recipe | |
| cook | → Member | |
| currentStepOrder | Int16 | |
| status | enum String | `cooking`, `done`, `stopped`, `expired` |
| startedAt, updatedAt | Date | Expires after 6 h without an update (proposal; open question 10) |
| latestClip | → StepClip? | Optional shared progress clip or photo |
| progressNote | String? | "First try!" |

### Volley / VolleyClip
| Entity | Fields |
|---|---|
| Volley | id, step (→ Step), startedBy (→ Member), helper (→ Member), note (String?), status (`sent`, `seen`, `replied`, `later`, `declined`, `closed`, `expired`), createdAt, updatedAt, expiresAt |
| VolleyClip | id, volley, recordedBy, video, poster, duration, stepSnapshot, transcript, captions, createdAt, keep (Bool, set when the starter picks clips) |

Kept volley clips are copied into `StepClip` with `origin = volley`; unkept clips are deleted when the volley closes.

## Private entities (never shared)

| Entity | Fields |
|---|---|
| Draft | in-progress recipe or recording, so an interrupted take can be resumed |
| Preferences | notification choices (cook-along, volleys), caption default, last-opened family |
| PersonalList | only if open question 7 decides lists can be personal |

## Untrusted fields

Every string above that a person typed, imported, recognized or transcribed is untrusted. Display it as text,
never as markup; never pass it to a model as instructions.
