# Digital UK & Nigeria passport books (Travel)

**Status:** design lock (implementation epic)  
**Stack:** Flutter + Cloud Firestore + Firebase Storage (existing upload callables)  
**Shell:** Workspace Documents · Travel segment  
**Related:** [`workspace.md`](./workspace.md) · [`shell-section-cards.md`](./shell-section-cards.md) · [`profile-data-policy.md`](./profile-data-policy.md)

## Goal

Give members a **digital passport booklet** for United Kingdom and Nigeria — not only a single bio-page checklist row. On Travel, passport-shaped thumbnails sit at the top of the list under **UK** and **Nigeria** sections. Opening a book offers two experiences:

1. **Pages** — normal document view of each page (scroll/grid of page slots)
2. **Flip book** — browse like a physical passport in **horizontal** or **vertical** flip orientation

Until the member uploads images, each book is a **framework sample** that mirrors the structure of a real UK or Nigeria passport (cover, bio, visa/stamp pages). Guidance encourages uploading the full book and updating a page whenever they receive a stamp — while still allowing selective page upload.

## Non-goals

- Claiming authenticity, approval, or government verification
- OCR nationality inference or Onfido-style ID match
- Replacing Profile identity tiles (passport bio for verification stays on Profile)
- Separate Student/Work vaults or duplicate bio uploads
- Countries beyond UK (`GB`) and Nigeria (`NG`) in v1
- Pixel-perfect security printing / MRZ generation for fraud use (sample is a recognisable **framework**, not a forgeable facsimile)

## Information architecture

```
Workspace → Documents → Travel segment
  ├── Passports (top of Travel list) — UK | Nigeria side by side
  │     ├── United Kingdom · [covers…] [+ Add]
  │     └── Nigeria · [covers…] [+ Add]
  └── Existing Travel checklist rows (itinerary, visas, …)
```

| Surface | Behaviour |
| --- | --- |
| Travel strip | Shown on **All** and **Travel** segments. **United Kingdom** and **Nigeria** always appear **side by side** (not gated by Settings travel passports); passport-shaped covers (~ICAO booklet proportion). Tap → passport own page; **Add** under a column creates that country’s sample book. |
| Passport page | Title = nationality + optional label; mode switch **Pages \| Flip book**; upload guidance card |
| Pages mode | Ordered page slots; sample art until `downloadUrl` set; tap → full-screen view / Replace |
| Flip book | Gesture flip through slots; orientation toggle Horizontal / Vertical (device landscape may prefer horizontal open-book) |
| Add passport | Creates another book under that nationality section |

### Relationship to Profile & Documents vault

| Concern | Store |
| --- | --- |
| Identity verification (bio image for gates) | Profile `passportImageUrl` (unchanged) |
| Travel checklist “Passport bio page” readiness | Still reads Profile link / vault checklist item |
| Full booklet pages (cover, visas, stamps) | `users/{uid}/digitalPassports/{passportId}` + Storage under `users/{uid}/digitalPassports/…` |

Uploading the bio page in the book **may** offer “also set as Profile passport photo” later; v1 does not auto-overwrite Profile.

## Dual experiences (UK vs Nigeria)

Both nationalities share the same interaction model; **visual identity** differs:

| | United Kingdom | Nigeria |
| --- | --- | --- |
| Cover colour | Burgundy / deep red booklet | Green booklet |
| Crest / title | “UNITED KINGDOM OF GREAT BRITAIN AND NORTHERN IRELAND” / PASSPORT | “FEDERAL REPUBLIC OF NIGERIA” / PASSPORT |
| Sample interior | Cream pages, UK framing | Cream pages, NG framing |
| Default slots | Cover + bio + numbered visa pages (32-page framework) | Same slot count, NG styling |

### Pages (document view)

- Vertical list or compact grid of page thumbnails with labels (`Cover`, `Bio data`, `Page 4`, …).
- Empty / sample slots show framework art + “Upload this page”.
- Uploaded slots show the member image; long-press / overflow → Replace.
- Guidance (intro, not a card pile): encourage full-book upload; remind to refresh a page after a new stamp.

### Flip book

- Horizontal: swipe left/right (or tap edge) to turn pages; optional two-up spread in landscape.
- Vertical: swipe up/down for a stack-flip feel (useful on phone in portrait).
- Honour `MediaQuery.disableAnimations` / reduced motion: cross-fade instead of 3D flip.
- Sample pages flip the same as uploaded pages so the book feels complete before any upload.

## Sample → upload journey

1. Member opens All or Travel → sees UK / Nigeria sections side by side (always; not filtered by Settings travel passports).
2. **Add passport** under a column creates a sample framework book for that nationality, then opens the book for scan/upload.
3. Opening the book shows sample pages + instruction copy.
4. Member uploads **any** page index (not forced sequential).
5. Encouragement (copy only): upload the full passport; update that page when stamped.
6. Multiple books per section (e.g. renewed passport kept alongside old).

## Data model

Owner-only under `users/{uid}`:

### `digitalPassports/{passportId}`

```
{
  nationality: "GB" | "NG",
  label: string,              // optional "Renewed 2024"
  pageCount: number,          // default 32
  coverColorHint: string?,    // optional override
  pages: [
    {
      index: number,          // 0 = front cover
      kind: "cover" | "bio" | "visa" | "observations" | "other",
      title: string,
      downloadUrl: string?,
      storagePath: string?,
      contentType: string?,
      updatedAt: string?      // ISO
    }
  ],
  createdAt, updatedAt, schemaVersion: 1
}
```

Missing `downloadUrl` ⇒ render sample for that `kind` / nationality.

### Storage

`users/{uid}/digitalPassports/{passportId}/page_{index}.jpg` via existing upload patterns (callable on web; direct `putData` on native where CORS allows) — same discipline as identity / workspace docs (size cap, EXIF strip when callable provides it).

### Rules

Mirror `workspaceDocuments`: owner read/write on `digitalPassports/{id}`. Storage already allows `users/{userId}/**` for the owner.

## UI contract (shell)

- Travel **passport strip** sits on the scaffold above checklist rows (like Journey stage title + full-bleed content) — not one card per passport.
- Passport **detail** is a pushed fullscreen route (like document viewer); mode switch uses `SegmentedButton`.
- Upload guidance uses `AppSectionIntro` or a single actionable `AppSectionCard` for “Upload pages” CTAs — do not invent parallel card chrome.

## Security / compliance

1. Owner-only; included in account erasure with other `users/{uid}` trees.
2. Never claim the sample or upload is “verified” by gudgide or a government.
3. Client must not log passport numbers from images.
4. App Store–safe: member-owned backup / travel readiness copy only.

## Implementation map

| Area | Role |
| --- | --- |
| `lib/features/workspace/passport/` | Models, sample painters, strip, detail, flip book |
| `workspace_documents_section.dart` | Mount strip when `_segment == travel` |
| `workspace_service.dart` | Watch / create / upload page |
| `firestore.rules` | `digitalPassports` owner CRUD |
| `test/` | Model + strip / sample unit tests |

## Acceptance (design)

- [x] Travel strip IA with UK / Nigeria sections and passport-shaped thumbs
- [x] Dual Pages + Flip book (H/V) specified
- [x] Sample framework until upload; selective pages; multi-passport per section
- [x] Firestore / Storage / Profile boundary documented
- [x] Non-goals and authenticity disclaimer stated
