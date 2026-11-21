# In-app legal documents and subscription terms

**Status:** copy live in app; counsel review pending; billing not live  
**Code:** [`lib/features/legal/legal_documents.dart`](../../lib/features/legal/legal_documents.dart) · [`lib/features/legal/legal_document_screen.dart`](../../lib/features/legal/legal_document_screen.dart)  
**Tests:** `test/legal_entities_test.dart`  
**Related:** [account-deletion.md](./account-deletion.md) · [chat-data-tiers.md](./chat-data-tiers.md) · [reporting-and-risk.md](./reporting-and-risk.md)

## Documents

| Document | Where it opens | Source of truth for |
| --- | --- | --- |
| Terms and Conditions | Help → Legal, footer | Plans, billing, refunds (section 5), data signals and ban record (section 7) |
| Customer Protection | Help → Legal, footer | Subscriptions (7), UK rights (8), Nigeria rights (9), reporting (10), regulators (11) |
| Privacy Policy | Help → Legal, footer | What we collect, AI use, chat visibility, retention, deletion, rights |
| Community Rules | Help → Legal, footer | R1–R11, strikes, appeals |

Section numbers are cited across documents (Terms 7, Customer Protection 5 and 7 to 11). Add new sections at the end.

## Subscription decision

Free and gudgide Plus sit side by side. Plus is a monthly subscription or a prepaid pass (the Nigeria default). Tiers, AI allowances and costs: [pricing-and-billing.md](./pricing-and-billing.md). Advisor sessions are **hidden in v1** until the Apple App Store gate is passed; the advisor rows below apply only once they return.

| Question | Decision | Why |
| --- | --- | --- |
| Non-refundable or 14-day refund? | **14-day refund, both corridors** | A Plus subscription is an online service. The UK Consumer Contracts Regulations 2013 give a 14-day cancellation right that cannot be contracted out of. Nigeria has no equivalent we can rely on, so one rule for both corridors keeps the product simple. |
| What is refunded? | Amount paid less the days already used (Plus starts immediately) | The regulations allow a proportionate charge when the customer asked for the service to start. |
| After 14 days? | Cancel stops the next renewal; the paid period is not refunded | Standard subscription practice. |
| Billing mistakes | Always refunded in full | Duplicate, wrong, or post-cancellation charges. |
| Advisor sessions | Cancel for a full refund within 14 days and before the session | Right ends once the session is delivered at the customer's request. |

## Requirements for billing (not built yet)

`lib/services/payments.dart` is still a stub and `PlanScreen` sets the tier without a real payment. When live billing is built it must:

1. Show price, billing period and renewal before purchase.
2. Capture an express request to start Plus immediately **and** an acknowledgement that the 14-day refund is reduced by days used. Without both, UK law lets the customer cancel with no deduction.
3. Provide in-app cancel (Plan screen) that stops renewal and keeps access to the period end.
4. Refund within 14 days, less days used, and refund billing mistakes in full.
5. Send a receipt and a cancellation confirmation.
6. If sold through an app store, follow store rules in addition to this policy.
7. Keep `paymentEvents` after account deletion (email detached), as the Privacy Policy states.

## Open items for counsel

- Digital Markets, Competition and Consumers Act 2024 subscription rules: confirm commencement date and any reminder and cooling-off duties that apply to renewals.
- Immigration Advice Authority naming and the "formerly OISC" note; **Path A** information-only confirmed for v1; **Path B** blocked until registration/partnership ([compliance-perimeter.md](./compliance-perimeter.md)).
- Nigeria: confirm FCCPA wording, NDPC registration, and cross-border transfer rules.
- Retention periods in the Privacy Policy match the draft schedule in reporting-and-risk.md section 7, which the DPO has not signed.
- Device identifier notice and PECR position (D5).
- Unfair contract terms (CRA 2015 Sch 2 / UCTA 1977) review of Terms before consumer launch claims.
- CCR 2013 Sch 2 pre-contract information + express immediate-performance acknowledgement when Plus IAP ships ([pricing-and-billing.md](./pricing-and-billing.md)).
- Professional indemnity + cyber insurance as ops launch gates (mandatory if Path B advice ships).
