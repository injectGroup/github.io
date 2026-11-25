# Digital ID cards — licences + national IDs

**Status:** design lock (implementation epic)  
**Stack:** Flutter + Cloud Firestore + Firebase Storage (existing upload callables)  
**Shell:** Workspace Documents · All / Shared / Travel (see segments)  
**Related:** [`workspace.md`](./workspace.md) · [`digital-passports.md`](./digital-passports.md) · [`shell-section-cards.md`](./shell-section-cards.md) · [`profile-data-policy.md`](./profile-data-policy.md)

## Goal

Give members **passport-parity digital copies** for:

1. **Driving licences** — any issuing country  
2. **National IDs** — Nigeria NIN slip, national ID card (any country), UK NINO letter/card  

Each type gets its own horizontal strip with card-shaped thumbnails, sample → upload, Pages | Flip, and delete — without replacing Profile identity verification tiles.

## Non-goals

- Claiming authenticity, approval, or government verification  
- OCR / Onfido-style ID match  
- Replacing Profile `ukId*` / `nin*` / passport bio verification fields  
- 32-page passport booklet UX on plastic cards  
- BRP / eVisa / birth / marriage strips (follow-up)  
- Migrating `digitalPassports` into a unified collection in v1  

## Information architecture

```
Workspace → Documents
  ├── Passports strip (All / Travel) — existing
  ├── Licences strip (All / Travel / Shared)
  │     ├── [card thumbs…]  [+ Add licence]
  │     └── Add → searchable country → sample front/back → open for upload
  ├── National IDs strip (All / Shared)
  │     ├── [card thumbs…]  [+ Add ID]
  │     └── Add → kind (NIN / national ID / NINO) → country when needed → sample → open
  └── Checklist rows (unchanged Profile-linked readiness)
```

| Surface | Behaviour |
| --- | --- |
| Licences strip | Horizontal row; tap → detail; long-press → delete |
| National IDs strip | Same; kind shown on thumb / title |
| Detail | Title = country + kind; **Pages \| Flip**; delete in app bar |
| Pages mode | Front/back (or single NINO page); sample until upload; Replace |
| Flip | 2-face card flip (tap/gesture); landscape shows both faces edge-to-edge (no headers/menus); **tap one face → fullscreen that face; tap again → two-page**; honour reduced motion |
| NINO | Single page (letter/card scan) — Flip still shows that one face |

### Relationship to Profile & Documents vault

| Concern | Store |
| --- | --- |
| Identity verification (UK ID / NIN for gates) | Profile `ukId*` / `nin*` (unchanged) |
| Checklist Shared readiness | Still reads Profile links |
| Full digital card copies | `digitalLicences` / `digitalNationalIds` + Storage via identity upload labels |

Uploading a face in the strip **does not** auto-overwrite Profile in v1.

## Sample visual identity

| | United Kingdom | Nigeria | Other ISO |
| --- | --- | --- | --- |
| Licence / ID card colour | Deep pink-red / pink accent | Green / gold | Generic navy |
| Labels | DRIVING LICENCE / NATIONAL ID / NINO | DRIVING LICENCE / NIN | Country + type |
| Default slots | Licence & national ID card: front + back; NINO: one page | Same | Same |

## Data model

Owner-only under `users/{uid}`:

### `digitalLicences/{licenceId}`

```
{
  country: string,           // ISO 3166-1 alpha-2
  label: string,
  pageCount: 2,
  pages: [
    {
      index: number,         // 0 = front, 1 = back
      kind: "front" | "back",
      title: string,
      downloadUrl: string?,
      storagePath: string?,
      contentType: string?,
      updatedAt: string?
    }
  ],
  createdAt, updatedAt, schemaVersion: 1
}
```

### `digitalNationalIds/{id}`

```
{
  kind: "ninSlip" | "nationalIdCard" | "ninoLetter",
  country: string,           // NG default for ninSlip; GB for ninoLetter; any for nationalIdCard
  label: string,
  pageCount: 1 | 2,
  pages: [ /* front+back or single letter page kind "letter" */ ],
  createdAt, updatedAt, schemaVersion: 1
}
```

Missing `downloadUrl` ⇒ render sample for that face.

### Storage

Via existing `IdentityUploadService` labels:

- `digitalLicence_{licenceId}_p{index}`
- `digitalNationalId_{id}_p{index}`

### Rules

Mirror `digitalPassports`: owner read/write on both collections.

## UI contract (shell)

- Strips sit on the scaffold above checklist rows (same as Passports) — not one card per ID.  
- Detail is a pushed fullscreen route; mode switch uses `SegmentedButton`.  
- Guidance uses `AppSectionIntro` + one actionable `AppSectionCard` for upload progress.  
- Do not invent parallel card chrome.

## Security / compliance

1. Owner-only; included in account erasure with other `users/{uid}` trees.  
2. Never claim the sample or upload is “verified” by gudgide or a government.  
3. Client must not log ID / NIN / NINO numbers from images.  
4. App Store–safe: member-owned backup / travel readiness copy only.

## Implementation map

| Area | Role |
| --- | --- |
| `lib/features/workspace/id_cards/` | Models, sample painters, flip, strips, detail |
| `workspace_documents_section.dart` | Mount strips by segment |
| `workspace_service.dart` | Watch / create / upload page / delete |
| `firestore.rules` | `digitalLicences` + `digitalNationalIds` owner CRUD |
| `test/` | Model + template unit tests |

## Acceptance (design)

- [x] Licences any-country + National IDs kinds specified  
- [x] Card front/back vs 1-page NINO specified  
- [x] Firestore / Storage / Profile boundary documented  
- [x] Non-goals and authenticity disclaimer stated  
