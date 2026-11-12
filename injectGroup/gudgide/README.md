# gudgide (`gudgide`)

AI-native migration, settlement, and cultural integration companion for the African/Nigerian diaspora relocating to the UK.

**Legal (one company · dual registration):** Recapture Me Ltd (UK) and RECAPTURE LTD (Nigeria) are the same company, registered in both countries to meet legal requirements and serve customers properly. Trading name: **GudGuide**.
- **UK:** Recapture Me Ltd (Company No. 15110753), Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE.
- **Nigeria:** RECAPTURE LTD (RC 7734270), 24 Moleye Street, Yaba, Lagos State, Nigeria.

In-app **Terms and Conditions** and **Customer Protection** show both registrations under trading name GudGuide; customer enquiries go through in-app support/chat.

**Firebase:** project `gudgide` · number `771833180978` · Hosting https://gudgide.web.app

## Stack
- Flutter (iOS, Android, Web)
- Firebase Auth / Firestore / Functions / Hosting
- Stripe (UK) + Paystack (NG) payment routing

## Run locally
```bash
flutter pub get
flutter run -d chrome
```

## Deploy web
```bash
flutter build web --release
firebase deploy --only hosting --project gudgide
```

## Docs
- [Architecture](docs/architecture.md)
- [Operations](docs/operations.md)
