# Destination country launch + notify

**Status:** implemented  
**Gate axis:** `destinationCountry` (ISO alpha-2). Residence/nationality unconstrained.  
**Live today:** `GB` via `config/launchedDestinations.codes`.

## Member soft-gate

Onboarding destination step offers United Kingdom (live) or search-all. If the ISO is not launched:

1. Fixed AI copy (not free LLM): sorry / keep account / share email.
2. **Keep my account** stores destination and continues (corridor stays NG/UK for content).
3. **Notify me by email** writes `destinationLaunchInterest` via `optInDestinationLaunch`.

Profile shows a banner when the signed-in destination is not live. Settings destination picker can change the ISO and auto-opts in with the account email when not live.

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
| `getLaunchedDestinations` | Anyone (seeds GB) |
| `optInDestinationLaunch` | Optional auth |
| `adminLaunchDestination` | Staff with customers privilege |
| `adminGetCountryLaunchStats` | Staff with customers privilege |
| `listCountryLaunchCampaigns` | Staff with customers privilege |

## Out of scope

FCM; residence/origin market launch; Journey content for non-GB destinations.
