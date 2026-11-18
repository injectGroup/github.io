# Community moderation — three-strike process

**Product:** gudgide Community  
**Status:** Implemented — contact-sharing violations only (see [Triggers](#triggers))  
**Next:** member reports, more triggers and ban-evasion risk — [reporting-and-risk.md](./reporting-and-risk.md). A ban is **chat-only** (account and other features stay).  
**Related:** [community-trust-gamification.md](./community-trust-gamification.md) · [../architecture.md](../architecture.md) · [../operations.md](../operations.md)

## Goal

Give every member the same, predictable path when they break a community rule: a warning, a final warning, then removal from community chat. Each strike lowers the member's **Community Trust Score**, and staff are told from the final warning on.

## Who owns what

The **server decides** (Cloud Function `moderateMessage`, and the `ragChat` contact-leak path). The app only reflects the result, so a member cannot clear a strike by restarting the app or editing their own profile.

| Layer | Role |
| --- | --- |
| `functions/lib/strikes.js` | Pure `planStrike` decision + transactional `applyStrike` |
| `functions/index.js` → `processModerationStrike` | Records the strike, then notifies the member and staff |
| `firestore.rules` | Blocks self-editing strike / ban fields; blocks banned users from posting |
| `lib/services/strike_policy.dart` | Shared numbers (`kMaxStrikes`, penalty, floor) + `StrikeResult` |
| `lib/core/session_state.dart` | Mirrors the server result; restores it from `users/{uid}` on sign-in |

## The process

| Strike | Stage | Member sees | Trust Score | Staff |
| --- | --- | --- | --- | --- |
| 1 | Warning | In-chat notice + inbox item "Community strike 1 of 3" | −10 | Flag row (`status: open`) only |
| 2 | Final warning | Same, plus "one more and chat access is removed" | −10 more | Flag row marked `needsStaffReview` + ops email `[alert:moderation]` (`strike_final_warning`) |
| 3 | Ban | Inbox item "Community chat access removed"; chat blocked | −10 more | Flag row marked `needsStaffReview` + ops email (`strike_ban`) |

What each strike writes (one Firestore transaction):

- `users/{uid}`: `banStrikes`, `lastStrikeAt`, `reputation.strikes`, `reputation.trustScore`; at strike 3 also `banned`, `bannedAt`, `banReason`.
- `moderationFlags/{id}`: `userId`, `roomId`, `text` (first 500 chars), `reason`, `strikeNumber`, `stage`, `needsStaffReview`, `status: open`.
- `reputationEvents/{id}`: `delta: 0`, `trustDelta`, `reason: moderation_strike`, `strikeNumber` (append-only ledger).

The member's inbox item and the staff email are sent **after** the transaction. If either fails, the strike still stands.

## Trust Score

`trustScore = max(10, earned − 10 × strikes)`, where `earned` is the existing 50 → 99.5 score from helpful reactions and AI-verified answers.

- Only **moderation strikes** lower the score. Peer votes and AI audits still never do (see the design decision in [community-trust-gamification.md](./community-trust-gamification.md)).
- Points and tier are **not** reduced; the strike only shows in the Trust Score.
- Later help keeps raising `earned`, but the strike penalty stays on record until staff clear the strikes.

## Guard rails

- **Cooldown (30 s):** a repeat inside 30 seconds of the last strike is blocked but not counted, so a double-tap cannot burn two strikes before the first warning is read.
- **Already banned:** no further strikes; the member is told chat access has been removed.
- **Server unreachable:** the app still blocks the message but shows a neutral notice and claims no strike.
- **Enforcement:** banned members cannot create chat messages (`firestore.rules`) or post through `ragChat` (`assertCanWriteChatRoom`).

## Triggers

Today one rule is wired to strikes: **sharing contact details or moving conversations off-platform** (phone numbers, email addresses, WhatsApp / Telegram / "dm me"), detected by the same pattern on the app and on the server.

Not strike triggers yet: AI-judged `flag_moderation` tool calls (risk of false positives), harassment keywords (see [keyword-analytics.md](./keyword-analytics.md)), VPN lock. Add a trigger by calling `processModerationStrike` with a new `reason` and adding its sentence to `REASON_COPY` in `strikes.js`.

## Staff runbook

1. **Strike 2 or 3 email** (`team@gudgide.com`, subject `[alert:moderation]`): open `moderationFlags` for the `userId`, read the flagged text, decide if the strike was fair.
2. **Reinstate (appeal)**: a `superAdmin` edits `users/{uid}`: set `banned` to `false` and `banStrikes` to the agreed count (0–2); set `reputation.strikes` to the same number and `reputation.trustScore` to match. Close the flag by setting its `status`. No appeal screen exists yet — members email `support@gudgide.com`.
3. **Leave a trail:** add a short note on the flag doc explaining the decision.

## Open follow-ups

- Staff screen to review flags and reinstate without editing Firestore by hand.
- Strike expiry: **decided — strikes never expire**; only a staff review removes one ([reporting-and-risk.md](./reporting-and-risk.md) D2).
- `moderationFlags` is not yet shown in the Admin dashboard from Firestore (the Admin list is session-local).
