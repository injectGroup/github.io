import 'package:gudgide/core/constants.dart';

/// In-app legal copy. Not a substitute for counsel-reviewed contracts.
class LegalDocuments {
  static String get termsAndConditions => '''
# Terms and Conditions — GudGuide

Last updated: 12 November 2026

## 1. Who we are (legal entities)

GudGuide (also styled GudGide) is operated by two registered companies so that customers in the United Kingdom and in Nigeria have a clear, accountable operator in their jurisdiction:

### United Kingdom
- **Company:** ${GudGuideLegal.ukCompanyName}
- **Company No.:** ${GudGuideLegal.ukCompanyNumber}
- **Jurisdiction:** ${GudGuideLegal.ukJurisdiction}
- **Registered / trading address:** ${GudGuideLegal.ukAddress}
- GudGide / GudGuide is a trading name of Recapture Me Ltd.

### Nigeria
- **Company:** ${GudGuideLegal.ngCompanyName}
- **RC Number:** ${GudGuideLegal.ngRcNumber}
- **Date of registration:** ${GudGuideLegal.ngRegistrationDate}
- **Company type:** ${GudGuideLegal.ngCompanyType}
- **Registered address:** ${GudGuideLegal.ngRegisteredAddress}
- **Head office post code:** ${GudGuideLegal.ngHeadOfficePostCode}
- **Email:** ${GudGuideLegal.ngEmail}
- **Status:** ${GudGuideLegal.ngStatus}
- **Principal business activity:** ${GudGuideLegal.ngPrincipalActivity}
- **Accounts:** ${GudGuideLegal.ngAccountsDue}
- **Share capital:** ${GudGuideLegal.ngShareCapital}

Depending on your location and the services you use, the contracting party is Recapture Me Ltd (UK users and UK-facing services) and/or RECAPTURE LTD (Nigeria users and Nigeria-facing services). Both companies accept responsibility for operating GudGuide lawfully in their respective territories and for the customer-protection commitments in these Terms and the Customer Protection Policy.

## 2. The service

GudGuide provides general information, settlement guidance, community discovery, journey tracking, and related tools for people relocating between Nigeria and the UK. AI features provide **general factual information** with citations where available. They do **not** provide personalised immigration, legal, or financial advice. Complex or personal cases are escalated to human support or regulated partners.

## 3. Accounts and identity

You must provide accurate information. Certain features (including community chat) require completed identity confirmation. We may suspend or ban accounts that abuse the platform, solicit off-platform contact, or attempt fraud (including after warnings).

## 4. Acceptable use

You must not: share unverified immigration advice as fact; solicit users off-platform; share others' personal data without consent; attempt to defraud users or partners; or use a VPN to conceal location where the app requires corridor accuracy.

## 5. Payments

UK corridor payments may be processed via Stripe. Nigeria corridor payments may be processed via Paystack. Paid advisor or membership fees are shown before you pay. Job seekers are never charged for job placement.

## 6. Liability and customer protection

Each company named above is legally liable for GudGuide services it provides in its jurisdiction, subject to applicable UK and Nigerian law. Nothing in these Terms excludes liability that cannot be excluded by law (including for death or personal injury caused by negligence, or for fraud). See the Customer Protection Policy for how complaints, refunds, and safeguarding work.

## 7. Data protection

UK processing follows UK GDPR / Data Protection Act 2018. Nigeria processing follows applicable Nigerian data-protection requirements. High-risk identity documents are processed only as needed for verification and compliance.

## 8. Changes and contact

We may update these Terms; material changes will be highlighted in the app. Contact: ${GudGuideLegal.ngEmail} (Nigeria) or via in-app feedback / support for UK corridor queries addressed to Recapture Me Ltd at ${GudGuideLegal.ukAddress}.
''';

  static String get customerProtection => '''
# Customer Protection Policy — GudGuide

Last updated: 12 November 2026

## Purpose

This policy explains how GudGuide protects customers and who is legally accountable. It applies to users of the UK and Nigeria versions of the app.

## Accountable companies

| Corridor | Legal entity | Registration | Address |
| --- | --- | --- | --- |
| United Kingdom | ${GudGuideLegal.ukCompanyName} | Company No. ${GudGuideLegal.ukCompanyNumber} (${GudGuideLegal.ukJurisdiction}) | ${GudGuideLegal.ukAddress} |
| Nigeria | ${GudGuideLegal.ngCompanyName} | RC ${GudGuideLegal.ngRcNumber} (registered ${GudGuideLegal.ngRegistrationDate}) | ${GudGuideLegal.ngRegisteredAddress} |

Both entities are active operating companies. RECAPTURE LTD (Nigeria) is a private company limited by shares with stated principal activities including travel agency, mobile biometric capture, and identity / travel document management. Recapture Me Ltd (UK) operates GudGuide as a trading name for UK users and UK-facing services.

**Why this matters:** naming both companies makes clear that GudGuide is not an anonymous online service — registered companies in the UK and Nigeria stand behind the product and can be held to consumer and data-protection duties in their jurisdictions.

## What we protect

1. **Clear contracting party** — Your corridor (UK or Nigeria) determines which company is primarily responsible for the services you receive; both are identified so you always know who to hold accountable.
2. **No predatory placement fees** — We do not charge job seekers for job placement.
3. **AI safety** — Automated guidance is general and citation-oriented. Personalised immigration advice is frozen and escalated to humans / regulated partners where required.
4. **Community safety** — Contact-detail exfiltration, solicitation, and fraud patterns are moderated; repeat abuse leads to warnings and bans.
5. **Payments** — Stripe (UK) and Paystack (Nigeria) process payments under their consumer protections; paid features show price before charge.
6. **Complaints** — Raise issues via in-app feedback or email ${GudGuideLegal.ngEmail}. UK users may also write to Recapture Me Ltd at ${GudGuideLegal.ukAddress}. We aim to acknowledge complaints promptly and resolve or escalate them fairly.
7. **Data rights** — You may request access, correction, or erasure of personal data subject to legal retention (for example immigration-compliance or fraud records).

## Vulnerable customers

If you express distress or a high-risk immigration situation, automated advice freezes and human support is engaged. We will not pressure you into paid advice.

## Regulatory notes

- Immigration advice that is personalised may only be given by appropriately regulated advisers (for example IAA / equivalent) — GudGuide routes those cases rather than substituting for regulation.
- Company filings, SIC / activity codes, and ICO (UK) / NDPR (Nigeria) registrations are maintained by the respective companies as required by law.

## Contact

- **Nigeria — ${GudGuideLegal.ngCompanyName} (RC ${GudGuideLegal.ngRcNumber}):** ${GudGuideLegal.ngRegisteredAddress} · ${GudGuideLegal.ngEmail}
- **United Kingdom — ${GudGuideLegal.ukCompanyName} (No. ${GudGuideLegal.ukCompanyNumber}):** ${GudGuideLegal.ukAddress}
''';
}
