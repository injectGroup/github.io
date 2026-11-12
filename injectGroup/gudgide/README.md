# GudGuide (`gudgide`)

AI-native migration, settlement, and cultural integration companion for the African/Nigerian diaspora relocating to the UK.

**Legal (dual entity):**
- **UK:** GudGide is a trading name of Recapture Me Ltd (Company No. 15110753), Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE.
- **Nigeria:** RECAPTURE LTD (RC 7734270), 24 Moleye Street, Yaba, Lagos State — travel agency, biometric capture, identity and travel document management.

In-app **Terms and Conditions** and **Customer Protection** name both companies so UK and Nigeria customers can see who is legally liable.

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
