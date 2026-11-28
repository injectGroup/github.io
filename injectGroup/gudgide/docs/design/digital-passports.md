# Digital passport books (Travel)

**Status:** design lock (implementation epic)  
**Stack:** Flutter + Cloud Firestore + Firebase Storage (existing upload callables)  
**Shell:** Workspace Documents · Travel / All segments  
**Related:** [`workspace.md`](./workspace.md) · [`shell-section-cards.md`](./shell-section-cards.md) · [`profile-data-policy.md`](./profile-data-policy.md)

## Goal

Give members a **digital passport booklet** for **any issuing country** — not only a single bio-page checklist row. On All / Travel, a horizontal strip shows existing books plus one **Add passport** control. Opening a book offers two experiences:

1. **Pages** — normal document view of each page (scroll/grid of page slots)
2. **Flip book** — browse like a physical passport; flip axis follows **device orientation** (and foldable hinge when present)

Until the member uploads images, each book is a **framework sample** (cover, bio, visa/stamp pages). GB and NG keep corridor-themed sample art; other countries use a generic navy sample. Guidance encourages uploading the full book and updating a page whenever they receive a stamp — while still allowing selective page upload. Members can **delete** a book from the strip (long-press) or the passport page.

## Non-goals

- Claiming authenticity, approval, or government verification
- OCR nationality inference or Onfido-style ID match
- Replacing Profile identity tiles (passport bio for verification stays on Profile)
- Separate Student/Work vaults or duplicate bio uploads
- Pixel-perfect security printing / MRZ generation for fraud use (sample is a recognisable **framework**, not a forgeable facsimile)
- Gating the strip by Settings travel passports

## Information architecture

```
Workspace → Documents → All / Travel
  ├── Passports (strip)
  │     ├── [book thumbs…]  [+ Add passport]
  │     └── Add → searchable country picker (any ISO) → create sample → open for upload
  └── Existing checklist rows (Student / Work / Travel as before)
```

| Surface | Behaviour |
| --- | --- |
| Travel strip | Shown on **All** and **Travel**. One horizontal row: existing books + single **Add passport**. Tap book → passport page; long-press → delete confirm. |
| Passport page | Title = country passport + optional label; mode switch **Pages \| Flip book**; delete in app bar; upload guidance card |
| Pages mode | Ordered page slots; sample art until `downloadUrl` set; tap → full-screen view / Replace |
| Flip book | Gesture flip through slots; axis from device orientation (no Horizontal/Vertical toggle) |
| Add passport | Opens searchable country picker (`IsoCountries`); creates a sample book for that ISO; opens the book for scan/upload |

### Relationship to Profile & Documents vault

| Concern | Store |
| --- | --- |
| Identity verification (bio image for gates) | Profile `passportImageUrl` (unchanged) |
| Travel checklist “Passport bio page” readiness | Still reads Profile link / vault checklist item |
| Full booklet pages (cover, visas, stamps) | `users/{uid}/digitalPassports/{passportId}` + Storage under `users/{uid}/digitalPassports/…` |

Uploading the bio page in the book **may** offer “also set as Profile passport photo” later; v1 does not auto-overwrite Profile.

## Sample visual identity

| | United Kingdom | Nigeria | Other ISO |
| --- | --- | --- | --- |
| Cover colour | Burgundy / deep red | Green | Generic navy |
| Crest / title | UK long-form / PASSPORT | Federal Republic of Nigeria / PASSPORT | Country name / PASSPORT |
| Default slots | Front cover + bio + visa pages + **Back cover** (32-page framework) | Same | Same |

### Pages (document view)

- Vertical list or compact grid of page thumbnails with labels (`Cover`, `Bio data`, `Page 4`, …).
- Empty / sample slots show framework art + “Upload this page”.
- Uploaded slots show the member image; long-press / overflow → Replace.
- Guidance (intro, not a card pile): encourage full-book upload; remind to refresh a page after a new stamp.

### Flip book

- Pattern: CSS-style 3D book (`preserve-3d` / `rotateY` 0→−π, `transform-origin` at the spine) — leaves open **outward**, not inward or desk-slide. Flutter uses a **negative** Matrix4 perspective so the leaf lifts toward the camera (positive folds inward).
- Leaves are physical sheets (front + back page faces). Closed on the cover; each outward turn lays a leaf on the left and reveals the next right face until the back cover. Do **not** ClipRect the turn — clipping the left swing looks like an inward fold.
- **Portrait (narrow phone):** one face at a time — front cover → left page → right page → left → right … to the back (reverse when closing). Leaf turns stay 3D; the viewport shifts between left and right faces. Does **not** change Duo / landscape two-page behaviour.
- **Landscape (horizontal):** two-page open spread; **all** headers/menus hide and the book goes edge-to-edge (system UI immersive). A small top-leading **Close** returns to **Pages** (AppBar + Pages|Flip) on the same passport screen — it does not pop to Documents. System back still leaves the route. Portrait / Pages restores chrome.
- **Foldable** with a vertical hinge: keep the two-page passport spread.
- iOS must allow landscape (`UISupportedInterfaceOrientations` includes landscape left/right) or the phone will not rotate.
- No manual Horizontal / Vertical control — uses `MediaQuery` orientation + `displayFeatures`.
- Honour `MediaQuery.disableAnimations` / reduced motion: instant leaf step without 3D.
- Sample pages flip the same as uploaded pages so the book feels complete before any upload.

## Sample → upload journey

1. Member opens All or Travel → sees the Passports strip (books + single Add).
2. **Add passport** → searchable country list → choose any ISO country → sample book created → book opens for scan/upload.
3. Opening the book shows sample pages + instruction copy.
4. Member uploads **any** page index (not forced sequential).
5. Encouragement (copy only): upload the full passport; update that page when stamped.
6. Multiple books allowed (e.g. renewed passport kept alongside old); delete via long-press or app-bar delete.

## Data model

Owner-only under `users/{uid}`:

### `digitalPassports/{passportId}`

```
{
  nationality: string,        // ISO 3166-1 alpha-2 (any), e.g. "GB" | "NG" | "US"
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
| `workspace_service.dart` | Watch / create / upload page / delete |
| `firestore.rules` | `digitalPassports` owner CRUD |
| `test/` | Model + strip / sample unit tests |

## Acceptance (design)

- [x] Single Add → searchable any-country picker → upload; delete supported
- [x] Passport-shaped thumbs in one horizontal strip (not UK/NG columns)
- [x] Dual Pages + Flip book (H/V) specified
- [x] Sample framework until upload; selective pages; multi-passport
- [x] Firestore / Storage / Profile boundary documented
- [x] Non-goals and authenticity disclaimer stated
