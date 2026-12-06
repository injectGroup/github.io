# Staff ↔ member chat surfaces

**Status:** product rule for ops replies  
**Related:** Admin Safety → Private AI inbox · `StaffPrivateAiScreen` · Lounge/Journey rooms

## Rule

| Need | Surface |
| --- | --- |
| Private 1:1 help | That member’s Private AI (`pai_{uid}`) via Admin (customer profile, Alerts, or Safety → Private AI) |
| Public / room context | Reply in that Lounge or Journey room |
| Staff’s own Chat → Private AI | Personal guide only — **never** the support inbox |

## Why

Chat remaps every `pai_*` deep link to the signed-in user’s Private AI. Staff support must open the **member’s** thread from Admin, not Chat.

## Ops flow

1. Engage from Admin → customer → Open Private AI (or HITL ticket reply into PAI).
2. Room stamps `staffEngaged` / `staffEngagedAt`.
3. Member replies → Admin Alerts (`private_ai_reply`) + Safety → Private AI inbox.
4. Continue in `StaffPrivateAiScreen` until closed.

Bot-only PAI chatter (no staff engagement) stays out of the inbox.
