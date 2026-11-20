# Profile data policy and validation

**Status:** implemented  
**Code:** [`lib/core/profile_change_policy.dart`](../../lib/core/profile_change_policy.dart) · [`lib/core/input_validators.dart`](../../lib/core/input_validators.dart) · [`lib/widgets/validated_text_field.dart`](../../lib/widgets/validated_text_field.dart) · [`firestore.rules`](../../firestore.rules) (`protectedProfileFieldsOk`)  
**Tests:** `test/profile_change_policy_test.dart`, `test/input_validators_test.dart`, `test/digit_code_edit_screen_test.dart`, `test/profile_confirm_gating_test.dart`, `test/account_change_screens_test.dart`, `test/firestore_rules/profile_protection.test.js`

## Goal

Identity and contact data on `users/{uid}` should not be silently rewritable. Some fields lock once confirmed, one can be corrected once, and contact fields have a cooldown. The app explains the rule before the user confirms, and Firestore rules enforce it so a modified client cannot bypass it.

## Change rules

| Field(s) | Rule | After confirm |
| --- | --- | --- |
| NIN, NIN slip, passport number, passport image, UK ID number (and its type), UK ID image | **Locked after confirm** | No further edits; contact support |
| Full legal name | **Once only** | One correction after onboarding, then support only |
| UK / Nigeria phone, UK / Nigeria address, sign-in email | **30-day cooldown** | Editable again after 30 days |
| Everything else | Free | — |

A superAdmin (support) can override any of these in Firestore.

A value that has no confirm stamp (legacy data, or the very first entry) may be set once and must be stamped in the same write.

## How a confirm is recorded

The client writes `fieldMeta.<field>` = `{ confirmedAt: serverTimestamp(), changeCount: increment(1) }` in the **same write** as the value (`AuthService.persistProfile(session, stampFields: [...])`). The meta key equals the Firestore field name it guards.

Rules require `confirmedAt == request.time`, so a stamp cannot be forged or back-dated. `fieldMeta` is read into `UserProfile.fieldMeta` but never written by `toFirestore()`, and neither is `email` (owned by Firebase Auth).

## Account changes

| Flow | Behaviour |
| --- | --- |
| Email | `verifyBeforeUpdateEmail` after re-entering the password. Sign-in email stays the same until the user opens the link; `AuthService.syncEmailFromAuth` then copies the verified email into the profile and stamps it (30-day cooldown). |
| Password | Re-authenticate with the current password, then `updatePassword`. “Forgot current password?” sends a reset email. |
| Errors | `describeAuthError` maps Firebase codes to plain wording and to the field they belong to (for example a wrong password is shown on the password field). |

Both screens live under Settings → Sign-in and security.

## Confirm / Save gating

Phone, address, NIN, passport and UK ID no longer auto-save while typing — only Confirm / Save persists.

- The button is gray when the value is invalid, while saving, and **after a successful confirm until the input is edited again**. Restoring the confirmed value grays it again.
- Address: hand-editing any autofilled field clears the selected-suggestion chip under the search bar. The chip is a single always-present slot in the list — a conditional spread would shift the fields below it and drop focus from the field being typed in.
- Digit cells: deleting a character moves the cursor to the previous cell, so repeated backspace clears the whole number. Rejected characters (letters in a numeric cell) show a notice instead of being swallowed.

## Validation

`InputValidators` returns a `FieldCheck` (`neutral`, `ok`, `error`) — pure functions with no widget dependency.

`ValidatedTextField` shows an **error after the user leaves the field** (or when the parent forces feedback) and a **success check as soon as the value is valid**, so a fresh form is not red and typing is not nagged. Server failures are passed in as `errorOverride`.

Free-text composers (chat, notes, task answers) keep plain `TextField`s with a length cap and `nearLimitCounter`, which appears only near the limit.

## Firestore rules notes

- `protectedProfileFieldsOk()` is evaluated **once** in the `users/{userId}` update rule. It is large, and rules cap evaluation at 1000 expressions per request.
- The emulator logs “maximum of 1000 expressions” on *denied* writes. That is diagnostic only: allowed writes must evaluate every term and succeed. `profile_protection.test.js` includes a write that sets many protected fields at once to catch a real regression — keep it passing when the function grows.
- A never-verified account may be scrubbed before deletion (`AuthService.discardUnverifiedAccount`); a verified one may not use that to dodge the name rule.

## Running the rules tests

```sh
cd test/firestore_rules
npm install
npm test   # firebase emulators:exec --only firestore ...
```

## Assumptions

- Deleting a digit moves the cursor back; sensitive identifiers (phone, address, NIN, passport, UK ID) change from auto-save to save-on-confirm.
- Onboarding keeps its LLM-driven chat flow; only its email and password checks reuse `InputValidators`.

## AI setup assistant (private, uncredited)

Members below 100% identity chat with a private **setup** surface instead of being locked out of the AI.

- **Surface:** `ragChat` with `surface: "setup"`. Never published to a room, no retrieval or Search, no contact-leak block (the member is the one typing their own phone or address).
- **Allowance:** does not spend starter or Plus credits. It has its own per-day turn cap (`setupTurnsPerDay`) and a message length cap, tracked in `users/{uid}/usage/ai`. A failed model call refunds the turn.
- **Edits:** the `update_profile_field` tool applies a change directly when the member clearly asked and typed the value. The Admin SDK bypasses `firestore.rules`, so `functions/lib/profileEdit.js` mirrors the same policy: locked fields stay locked, once-only fields are changed once, protected fields wait 30 days, and the assistant must set `userConfirmedValue` for stamped fields. Each edit writes `fieldMeta` and an audit doc under `users/{uid}/profileEdits` (field name only, never the value).
- **Privacy:** values the member types go to Google Vertex AI under the existing AI consent. The assistant is never given stored phone, address or ID values, only which items are missing.
- **Scoring:** unchanged. Identity counts the primary country only; the Profile banner and chat now name exactly which items are still missing.
