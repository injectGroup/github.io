# Plus renewal nudges — finish what you started

**Status:** T‑3 (3-day) email + in-app inbox live. T‑14 / T‑7 / T‑1 / T‑0 and contextual sheets are planned copy, not yet scheduled.
**Related:** [pricing-and-billing.md](./pricing-and-billing.md) · `functions/lib/planExpiry.js` · `functions/lib/planExpiryCopy.js` · branded renew GIF `gudgide-email-renew-journey-hero.gif`

## Philosophy

Plus is not a subscription you are losing. It is the next stage of a move you are in the middle of.

Nudge copy must:

- Remind the member what they were building (follow-through), not only what they will lose
- State an **honest split**: what stays forever vs what pauses
- Never imply history, medals, or Stage 1 access are deleted
- Prefer **paused** over **downgraded**
- Always leave a soft re-entry (“whenever you're ready”)

## Entitlement table (copy must match product)

| What | On Free | On Plus | Member model |
| --- | --- | --- | --- |
| Journey history, completed tasks, stage medals | Yours forever | ✓ | My past is mine |
| Stage 1 + Private AI starter | ✓ | ✓ | I am never locked out of the first step |
| Lounge / Journey unread visibility | ✓ | ✓ | I can still see activity |
| Stages 2–7 active access | — | ✓ | The next stage is what I'm paying for |
| Journey chat open/post | — | ✓ | People on my corridor right now |
| Lounge open/post | — | ✓ | Open and post resume with Plus |
| Profile, verification, saved documents | ✓ | ✓ | My account is safe either way |

**Note:** An earlier draft promised full Community Lounge peer chat on Free. Open/post remain Plus-gated today (`chat_screen` / Firestore rules). Copy must not claim peer chat stays Free until product unlocks it. Visibility on Free is the honest reassurance.

## Sequence (planned)

| Touch | Job | Channel |
| --- | --- | --- |
| T‑14 | Value receipt (no urgency) | Inbox |
| T‑7 | Name the next stage | Inbox (+ optional push) |
| **T‑3** | Honest split | **Email + inbox (shipped)** |
| T‑1 | Last day, one action | Banner |
| T‑0 | Paused, not lost | Inbox + banner |

Push: at most two in the whole sequence (prefer T‑7 and T‑0). No fake countdown timers. No dark-pattern forced modals without a real Free destination.

## Shipped T‑3

- Email hero: `heroVariant: "renew"` → `gudgide-email-renew-journey-hero.gif` (warm continue-the-path scene; first frame is the still for non-animating clients)
- Copy builder: `planExpiringEmailCopy` / `planExpiringNotificationCopy`
- Sweep: `processPlanExpiries` → `remindExpiringPasses` (unchanged window: 3 days)

## Anti-patterns

- Fake countdown timers
- Bare “Don't lose your progress!”
- Hiding “not now”
- “You'll be downgraded to Free”
- Invented social proof
