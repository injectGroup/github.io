# Destination country launch + notify

**Status:** implemented  
**Gate axis:** `destinationCountry` (ISO alpha-2). Residence/nationality unconstrained.  
**Live today:** `GB` and `NG` via `config/launchedDestinations.codes` (seed/`DEFAULT_LAUNCHED`).

## Member soft-gate

Onboarding destination step offers **United Kingdom (live)** and **Nigeria (live)**, or search-all. If the ISO is not launched:

1. Fixed AI copy (not free LLM): sorry / keep account / share email.
2. **Keep my account** stores destination and continues (corridor stays NG/UK for content).
3. **Notify me by email** writes `destinationLaunchInterest` via `optInDestinationLaunch`.

Profile shows a banner when the signed-in destination is not live. Settings destination picker can change the ISO and auto-opts in with the account email when not live.

Pathway chips, readiness labels, and Journey tasks filter by `destinationCountry` (see [journey-curriculum.md](./journey-curriculum.md)). Foundation ships a thin NG Stage 1–4 learn catalog; Stages 5–7 NG career/wealth and NG RAG remain follow-ups.

## Admin launch (Customers)

Dashboard → Customers → **Country launch**:

1. Pick ISO, optional title/body.
2. `adminLaunchDestination` adds the code to launched destinations, creates `countryLaunchCampaigns/{id}`, fans out:
   - Members with matching `destinationCountry` → in-app `country_launch` + email (honours prefs).
   - Waitlist interest rows → email; `joinedAt` when they later verify registration.

Stats: members, in-app seen/unseen, emails sent, waitlist rows, waitlist joined.

## Callables

| Callable | Who |
| --- | --- |
| `getLaunchedDestinations` | Anyone (seeds/merges GB+NG) |
| `optInDestinationLaunch` | Optional auth |
| `adminLaunchDestination` | Staff with customers privilege |
| `adminGetCountryLaunchStats` | Staff with customers privilege |
| `listCountryLaunchCampaigns` | Staff with customers privilege |

## Out of scope

FCM; residence/origin market launch; full NG Stages 5–7 curriculum; NG RAG / Discover settlement / chat taxonomy (follow-up cards).
