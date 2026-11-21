# Google Play Data Safety — gudgide fill guide

Use with Play Console Data safety form. Align with Privacy Policy and ASC nutrition labels.

## Data types

| Type | Collected | Shared | Purpose | Required |
| --- | --- | --- | --- | --- |
| Name | Yes | No (unless support) | Account | Yes |
| Email | Yes | Email provider | Account, transactional mail | Yes |
| Phone | Yes (optional) | No | Account, deletion follow-up | Optional |
| Address / postcode | Yes | No | Discover Near Me | Optional |
| User IDs | Yes | Firebase/Google | Auth | Yes |
| ID docs / photos | Yes | No (Storage) | Identity verification | For chat unlock |
| Approximate location | Yes (optional) | No | Discover | Optional |
| Messages | Yes | Vertex AI when AI used with consent | Chat + AI guide | Yes for chat |
| App interactions | Yes | Crash/analytics as configured | Stability | Optional |
| Device IDs | Yes (Firebase) | Google | Analytics / crash | Yes for Firebase |

## Security practices

- Encrypted in transit: yes  
- Encrypted at rest: yes (Firebase/GCP)  
- Users can request deletion: yes — in-app Settings → Delete account; staff can accelerate  
- Web deletion / privacy URL: `https://gudgide.web.app/privacy` (and in-app Help → Your data & rights)

## Account deletion URL (Play)

`https://gudgide.web.app/privacy#deletion` — describes in-app path and cooling-off; signed-in Settings completes the request.
