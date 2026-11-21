# App Store Plus IAP setup

Product id (must match code): `com.gudgide.gudgide.plus.monthly`

## App Store Connect
1. Agreements: Paid Apps Agreement signed; banking/tax complete.
2. App → Subscriptions → create group **gudgide Plus**.
3. Add auto-renewable subscription:
   - Reference name: gudgide Plus Monthly
   - Product ID: `com.gudgide.gudgide.plus.monthly`
   - Duration: 1 month
   - Price: £7.99 (UK) / local equivalents
4. Add localization (English): display name **gudgide Plus**, description for Journey + AI allowance.
5. Clear for Sale → Ready to Submit with the next app version.
6. Users and Access → generate **App-Specific Shared Secret** for this app.

## Firebase
Set the App-Specific Shared Secret as a Cloud Functions environment variable
`APPLE_IAP_SHARED_SECRET` on `confirmApplePurchase` (Secret Manager → mount as
env), then redeploy:

```bash
firebase deploy --only functions:confirmApplePurchase,firestore:rules --project gudgide
```

Until the env is set, Upgrade purchases fail closed with a clear server error.

## Review
Sandbox Apple ID on Plan → Upgrade after cooling-off checkbox. Restore purchases available.
