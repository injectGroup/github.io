import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/plus_plan_benefits.dart';

/// Structured legal copy for themed rendering (not raw markdown).
///
/// Why: public Terms / Customer Protection must read like product legal text,
/// not registry dumps or informal notes. Contact is in-app support only.
class LegalSection {
  const LegalSection({
    required this.heading,
    required this.paragraphs,
    this.bullets = const [],
    this.closingParagraphs = const [],
  });

  final String heading;
  final List<String> paragraphs;
  /// Shown after [paragraphs] (e.g. a feature list under an intro sentence).
  final List<String> bullets;
  /// Shown after [bullets] so billing prose can follow a mid-section list.
  final List<String> closingParagraphs;
}

class LegalOperatorCard {
  const LegalOperatorCard({
    required this.corridorLabel,
    required this.companyName,
    required this.registrationLabel,
    required this.registeredOffice,
    this.verifyLabel,
    this.verifyUrl,
  });

  final String corridorLabel;
  final String companyName;
  final String registrationLabel;
  final String registeredOffice;

  /// Optional public registry link (Companies House / CAC) — legal docs only.
  final String? verifyLabel;
  final String? verifyUrl;
}

class LegalDocumentModel {
  const LegalDocumentModel({
    required this.title,
    required this.lastUpdated,
    required this.intro,
    required this.operators,
    required this.sections,
  });

  final String title;
  final String lastUpdated;
  final String intro;
  final List<LegalOperatorCard> operators;
  final List<LegalSection> sections;
}

/// In-app legal documents. Not a substitute for counsel-reviewed contracts.
class LegalDocuments {
  static List<LegalOperatorCard> get _operators => [
    LegalOperatorCard(
      corridorLabel: 'United Kingdom',
      companyName: GudGideLegal.ukCompanyName,
      registrationLabel:
          'Company No. ${GudGideLegal.ukCompanyNumber} (${GudGideLegal.ukJurisdiction})',
      registeredOffice: GudGideLegal.ukAddress,
      verifyLabel: GudGideLegal.registryVerifyLinks[0].label,
      verifyUrl: GudGideLegal.registryVerifyLinks[0].url,
    ),
    LegalOperatorCard(
      corridorLabel: 'Nigeria',
      companyName: GudGideLegal.ngCompanyName,
      registrationLabel: 'RC ${GudGideLegal.ngRcNumber}',
      registeredOffice: GudGideLegal.ngRegisteredAddress,
      verifyLabel: GudGideLegal.registryVerifyLinks[1].label,
      verifyUrl: GudGideLegal.registryVerifyLinks[1].url,
    ),
  ];

  static LegalDocumentModel get termsAndConditions {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Terms and Conditions',
      lastUpdated: '6 December 2026',
      intro:
          'These Terms govern your access to and use of $name. By creating an account or using the service, you agree to these Terms. If you do not agree, do not use $name.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. Contracting parties',
          paragraphs: [
            'Recapture Me Ltd (United Kingdom) is the operator of $name. It holds the Apple App Store developer account, and it contracts with you when you buy through the App Store.',
            'RECAPTURE LTD (Nigeria) is a separate company that supports Nigeria customers locally. Your corridor (United Kingdom or Nigeria) determines which company, registration and registered office apply to local support.',
            '$name is the trading name used for this product by Recapture Me Ltd and, in Nigeria, by RECAPTURE LTD.',
            'In countries where $name works with local partners rather than a local company, Recapture Me Ltd remains the platform operator. Those partners provide local services under contract; they are not a separate $name legal entity for that country unless named in these Terms.',
          ],
        ),
        LegalSection(
          heading: '2. The service',
          paragraphs: [
            '$name provides information, settlement guidance, community features, journey tools, and related services for people relocating between Nigeria and the United Kingdom.',
            'AI-generated content is general information only. It is not personalised immigration, legal, financial, or medical advice. Decisions that depend on your personal circumstances should be confirmed with a suitably qualified human adviser or regulated professional.',
            '$name is an independent service. It is not part of, run by, or endorsed by the UK Government, the Government of Nigeria, or any embassy, high commission, or visa authority.',
            'Your general use of $name is on a subscription basis. The plan on your account decides which features you can use. Section 5 explains plans, billing, and cancellation.',
          ],
        ),
        LegalSection(
          heading: '3. Eligibility and accounts',
          paragraphs: [
            'You must be legally capable of entering into these Terms in your place of residence. You must provide accurate account information and keep it up to date.',
            'Some features, including community chat, may require identity confirmation. We may suspend, restrict, or terminate accounts that breach these Terms, abuse other users, attempt fraud, or misuse the platform.',
            'Breaking the Community Rules leads to strikes. Three strikes remove your access to community chat; your account and your other features stay available. You can ask in-app support to review any strike, restriction, or ban, and a different member of staff will look at it.',
          ],
        ),
        LegalSection(
          heading: '4. Acceptable use',
          paragraphs: [
            'You agree to use $name lawfully and respectfully. Without limitation, you must not:',
          ],
          bullets: [
            'Present unverified immigration or legal statements as personalised advice;',
            'Solicit users to move conversations or payments off the platform;',
            'Share another person’s personal data without a lawful basis;',
            'Attempt fraud, phishing, or unauthorised access;',
            'Use tools that conceal your location where corridor accuracy is required for the feature you are using;',
            'Create or use another account to get around a strike, restriction, or ban;',
            'Make false or malicious reports about other members.',
          ],
        ),
        LegalSection(
          heading: '5. Subscriptions, fees and payments',
          paragraphs: [
            'Using $name is a subscription. Every account has a plan. The plan on your account decides which features you can use.',
            'The Free plan covers onboarding, a small number of one-time starter AI credits, Journey Stage 1, Discover listings, general AI facts, and Private AI chat. Free members can see Community Lounge and Journey room activity, but opening and posting in those rooms needs Plus.',
            'When you subscribe to $name Plus, you are paying for continued use of the app under the Plus plan and for access to the Plus features listed below. That is what the subscription covers:',
          ],
          bullets: PlusPlanBenefits.termsBullets,
          closingParagraphs: [
            'A prepaid Plus pass ends on its expiry date; after that date your account moves to the Free plan and your data stays in place. The Plan screen in your account also lists what each plan includes. We may improve or change plan features over time, and we will tell you in the app if a change affects what you pay for.',
            'Before you subscribe, we show the price, the billing period, and how often it renews. United Kingdom corridor charges are in GBP. Nigeria corridor charges are in NGN.',
            'A paid subscription renews every month until you cancel it. You can cancel at any time from the Plan screen or through in-app support. After you cancel, you keep the paid features until the end of the period you have already paid for, and we do not charge you again.',
            'Purchases through the Apple App Store are refunded under Apple\'s own policy, and we cannot issue those refunds ourselves. Nothing in this section limits your statutory rights, including any right to cancel that applies where you live. In every case, if you were charged by mistake, charged twice, or charged after you cancelled, we refund that charge in full, and if a service does not work as described, we will put it right or refund you.',
            'If we change the price of a plan, we give you notice in the app before the new price applies to you, and you may cancel before then. If a payment fails, we may move your account to the Free plan. Your account and your data stay in place.',
            'Job seekers are not charged by $name for job placement.',
            'Apple takes payment for App Store purchases and decides refunds for them under its own policy. Nothing in this section limits your statutory rights, which are set out in the Customer Protection Policy.',
          ],
        ),
        LegalSection(
          heading: '6. Liability',
          paragraphs: [
            'To the fullest extent permitted by law, $name, Recapture Me Ltd and RECAPTURE LTD are not liable for losses arising from reliance on general information in the app, from third-party services, or from events outside our reasonable control.',
            'Nothing in these Terms excludes or limits liability that cannot be excluded or limited under applicable law, including liability for death or personal injury caused by negligence, or for fraud or fraudulent misrepresentation.',
            'Additional customer-protection commitments are set out in the Customer Protection Policy.',
          ],
        ),
        LegalSection(
          heading: '7. Data protection',
          paragraphs: [
            'We process personal data as needed to provide and secure the service. United Kingdom processing is handled under UK data-protection law. Nigeria processing is handled under applicable Nigerian data-protection requirements. Identity documents are used only where required for verification or compliance. Our Privacy Policy explains what we collect, why, who sees it, how long we keep it, and how to delete your account.',
            'To keep members safe and stop repeat abuse, we may record your IP address, a random identifier created for your installation of the app, and one-way coded versions of your email address, phone number, and identity number. We use them to spot repeat accounts after a ban. We do not use them for advertising. We normally keep them for up to 90 days.',
            'If your community chat access is removed, we keep a record of the ban, including the IP address and email address linked to it, for as long as the ban is in force and for 12 months afterwards (and no longer than six years from the ban unless a legal claim is open). We keep this record even if you delete your account, so that a ban cannot be avoided by deleting it.',
            'Automated checks may hide a message or add a strike. A third strike for a clear rule, such as sharing contact details, removes chat access automatically. A person decides every other ban or posting restriction. You can ask for any of these to be reviewed.',
          ],
        ),
        LegalSection(
          heading: '8. Changes',
          paragraphs: [
            'We may update these Terms from time to time. Material changes will be notified in the app. Continued use after the effective date of updated Terms constitutes acceptance of the revised Terms.',
          ],
        ),
        LegalSection(
          heading: '9. Support and notices',
          paragraphs: [
            'For questions, complaints, or support requests, use in-app chat or the support channels available in your account. Staff and administrators respond through the $name dashboard. For formal legal notices about these Terms you can also write to ${GudGideLegal.contactEmail}.',
            'You may also contact a regulator or take legal action at any time. Section 11 of the Customer Protection Policy lists the regulators for the United Kingdom and Nigeria.',
          ],
        ),
        LegalSection(
          heading: '10. Governing law',
          paragraphs: [
            'These Terms are governed by the laws of England and Wales for all users, including those whose corridor is the United Kingdom or Nigeria. The Nigeria company\'s registration exists for local compliance and customer support; it does not change this governing law. Nothing in this clause affects mandatory consumer protections that apply where you live.',
          ],
        ),
      ],
    );
  }

  static LegalDocumentModel get customerProtection {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Customer Protection Policy',
      lastUpdated: '21 November 2026',
      intro:
          'This Policy explains how $name protects customers and how you can raise concerns. It applies alongside the Terms and Conditions.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. Accountability',
          paragraphs: [
            'Recapture Me Ltd (United Kingdom) operates $name and is accountable for the service. RECAPTURE LTD (Nigeria) is a separate company that supports Nigeria customers locally. Your corridor identifies which company, registration and office apply to local support.',
            'Where $name expands with local partners and no local company, Recapture Me Ltd remains accountable for the platform. Partner organisations help deliver local services under contract; they do not replace the operator named above unless these documents say otherwise.',
          ],
        ),
        LegalSection(
          heading: '2. Core protections',
          paragraphs: ['We apply the following safeguards when you use $name:'],
          bullets: [
            'Clear company identity — registered operators and their details, trading as $name, are shown in this Policy and the Terms (not in everyday product chrome);',
            'No job-placement fees for job seekers;',
            'AI guidance is general information only; personalised or high-risk cases are pointed to official sources and, where required, regulated professionals;',
            'Community moderation for solicitation, fraud patterns, and misuse of personal data;',
            'Transparent pricing before any paid charge; UK corridor in GBP and Nigeria corridor in NGN;',
            'Subscriptions you can cancel at any time, with the price and renewal shown before you subscribe;',
            'Human review of strikes, restrictions, and bans on request;',
            'A right to take your concern to a regulator in the United Kingdom or Nigeria at any time (sections 10 and 11).',
          ],
        ),
        LegalSection(
          heading: '3. Complaints and enquiries',
          paragraphs: [
            'Raise complaints, refund requests, and service enquiries through in-app chat or the support tools in your account. Our staff and administrators respond via the $name dashboard.',
            'We aim to acknowledge complaints promptly and to resolve them fairly. If a matter requires escalation, we will tell you within the app.',
          ],
        ),
        LegalSection(
          heading: '4. Vulnerable customers',
          paragraphs: [
            'If you indicate distress or a high-risk immigration situation, automated advice may pause and human support will be engaged. We will not pressure you into paid advice.',
          ],
        ),
        LegalSection(
          heading: '5. Data rights',
          paragraphs: [
            'Subject to legal retention requirements, you may request access to, correction of, or deletion of personal data we hold about you by contacting support in the app. You can also delete your account yourself in Settings. The Privacy Policy explains what happens to your data when you do.',
            'If your chat access has been removed, a limited record of the ban stays after you delete your account, as explained in the Terms. You can ask us to review that record.',
          ],
        ),
        LegalSection(
          heading: '6. Regulatory routing',
          paragraphs: [
            'Personalised immigration advice may only be given by appropriately regulated advisers where the law requires it. $name routes those cases; it does not replace regulated advice.',
          ],
        ),
        LegalSection(
          heading: '7. Subscriptions, cancellation and refunds',
          paragraphs: [
            'Your general use of $name is on a subscription basis, as set out in section 5 of the Terms and Conditions. These commitments apply to every paid subscription, wherever you live:',
          ],
          bullets: [
            'We show the price, billing period, and renewal before you subscribe;',
            'You can cancel at any time from the Plan screen or through in-app support, and you will not be charged again after you cancel;',
            'You keep paid features until the end of the period you have paid for;',
            'Refunds are set out in section 5 of the Terms and Conditions. App Store purchases are refunded under Apple\'s policy. Your statutory rights are not affected, and billing errors and faulty services are refunded in every case;',
            'If you were charged by mistake, charged twice, or charged after you cancelled, tell in-app support and we will refund that charge in full;',
            'Cancelling a paid plan does not delete your account or your data;',
            'The rights in sections 8 and 9 apply in addition to this section.',
          ],
        ),
        LegalSection(
          heading: '8. Your rights in the United Kingdom',
          paragraphs: [
            'These rights apply if you live in the United Kingdom or use the United Kingdom corridor. They come from law. We cannot take them away, and nothing in our Terms limits them.',
          ],
          bullets: [
            'Consumer Rights Act 2015: digital services must be as described, of satisfactory quality, and provided with reasonable care and skill. If they are not, you may be entitled to have the problem fixed, a price reduction, or a refund. Terms that are unfair do not bind you.',
            'Consumer Contracts Regulations 2013: when you subscribe online, you have 14 days from the day you subscribe to change your mind and cancel. If you ask us to start the service within those 14 days, you pay only for the days you have used and we refund the rest. Where we are the seller, we cannot make the subscription non-refundable in that period. For App Store purchases, Apple\'s refund process applies.',
            'UK GDPR and the Data Protection Act 2018: you have the right to be told how we use your data, and to access, correct, erase, restrict, move, and object to our use of it. You also have rights about decisions made only by automated means. Section 5 explains how to ask.',
            'The Information Commissioner’s Office (ICO) regulates data protection. If you think we have misused your data, you can complain to the ICO at ico.org.uk. We would like the chance to put it right first, but you do not have to wait.',
            'Free, impartial consumer advice is available from Citizens Advice.',
            'In the United Kingdom, personalised immigration advice must come from an adviser regulated by the Immigration Advice Authority (formerly the OISC), or from a person who is exempt. $name does not give that advice and you can check an adviser on the regulator’s public register.',
          ],
        ),
        LegalSection(
          heading: '9. Your rights in Nigeria',
          paragraphs: [
            'These rights apply if you live in Nigeria or use the Nigeria corridor. They come from law. We cannot take them away, and nothing in our Terms limits them.',
          ],
          bullets: [
            'Federal Competition and Consumer Protection Act 2018: you are protected against misleading claims, unfair contract terms, and unsafe or poor-quality services. You have the right to clear information about price and terms, to be heard, and to a fair remedy, which can include a refund. Billing errors and faulty services are refunded in every case (section 7).',
            'The Federal Competition and Consumer Protection Commission (FCCPC) enforces consumer protection in Nigeria. You can take a complaint to the FCCPC at fccpc.gov.ng.',
            'Nigeria Data Protection Act 2023: you have the right to be told how we use your data, and to access, correct, erase, restrict, move, and object to our use of it. You also have rights about decisions made only by automated means. Section 5 explains how to ask.',
            'The Nigeria Data Protection Commission (NDPC) regulates data protection. If you think we have misused your data, you can complain to the NDPC at ndpc.gov.ng. We would like the chance to put it right first, but you do not have to wait.',
            'If a payment was taken wrongly, you can also ask your bank or payment provider to look into it, alongside raising it with us.',
          ],
        ),
        LegalSection(
          heading: '10. Reporting a problem or reporting us',
          paragraphs: [
            'You can report a problem with $name, a charge, a member, or how we have handled your data. Start in the app, then go further if you are not satisfied:',
          ],
          bullets: [
            'Step 1: Use in-app chat or the support tools in your account. Tell us what happened, when, and what you would like us to do. We will tell you in the app how we are handling it.',
            'Step 2: If you are not happy with the answer, ask in the app for a review. A different member of staff will look at it.',
            'Step 3: You can take your concern to a regulator or court at any time. You do not have to use our process first.',
          ],
        ),
        LegalSection(
          heading: '11. Regulators and fraud reporting',
          paragraphs: [
            'United Kingdom: consumer problems can go to Citizens Advice, which can pass them to Trading Standards. Data-protection concerns go to the ICO (ico.org.uk). Concerns about immigration advice go to the Immigration Advice Authority. Suspected fraud or scams can be reported to the police and the UK national fraud reporting service.',
            'Nigeria: consumer problems go to the FCCPC (fccpc.gov.ng). Data-protection concerns go to the NDPC (ndpc.gov.ng). Suspected fraud or scams can be reported to the Economic and Financial Crimes Commission or the police.',
            'If you think someone is in immediate danger, contact local emergency services first.',
          ],
        ),
      ],
    );
  }

  /// Written from the platform design (`docs/design/account-deletion.md`,
  /// `chat-data-tiers.md`, `reporting-and-risk.md`, `profile-data-policy.md`).
  /// Keep retention figures in step with those docs and Terms section 7.
  static LegalDocumentModel get privacyPolicy {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Privacy Policy',
      lastUpdated: '21 November 2026',
      intro:
          'This Policy explains what personal data $name collects, why, who sees it, how long we keep it, and the choices you have. It applies alongside the Terms and Conditions and the Customer Protection Policy.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. Who is responsible',
          paragraphs: [
            'Recapture Me Ltd (United Kingdom) and RECAPTURE LTD (Nigeria) are separate companies. Each decides how it uses your personal data for the customers it serves, and both trade as $name. We process data under UK data-protection law for the United Kingdom corridor and under Nigerian data-protection law for the Nigeria corridor.',
            'Where $name works with local partners in other countries, Recapture Me Ltd remains the primary controller for the platform unless a different controller is named in this Policy. Partners process data only as needed to deliver contracted local services.',
            'To ask a question about your data, use in-app chat or the support tools in your account.',
          ],
        ),
        LegalSection(
          heading: '2. What we collect',
          paragraphs: ['We collect only what the features you use need:'],
          bullets: [
            'Account and profile: first and last name, email address, phone numbers, addresses, nationalities, country of residence and destination, household status, corridor, pathway, and readiness stage;',
            'Identity verification: your Nigeria NIN, passport details and photo, UK ID details and photo, and phone confirmation. These are needed before you can use community chat;',
            'What you tell the guide: your onboarding conversation, questions in chat, Journey task answers, and files you attach;',
            'Your content: community chat messages and photos, reactions, Workspace calendar entries and notes, relocation vault documents, and feedback you send us;',
            'Payments: your plan, the product, amount, currency, date, and status of each payment. Payments are taken by payment providers. We keep a record of the payment, not your full card number;',
            'Location while you use the app (optional): if you allow it, we use your device location to suggest Nigeria or UK guidance at sign-up, to show Discover amenities near you, and to fill your address when you tap Find me. You can decline and set your country or address yourself. We do not track your location in the background;',
            'Safety and security signals: your IP address, a random identifier created for your installation of the app, device and browser type, sign-in times, and one-way coded versions of your email address, phone number, and identity number;',
            'Community activity: strikes, Community Trust Score, badges, and helpful reactions.',
          ],
        ),
        LegalSection(
          heading: '3. Why we use it',
          paragraphs: [
            'We use your data to run $name and for no other purpose. We do not sell it and we do not use it for advertising.',
          ],
          bullets: [
            'To provide the service you signed up for: your account, Journey, Discover, Workspace, community chat, and plan (contract);',
            'To verify identity and keep members safe from fraud, scams, and repeat abuse (legitimate interests, and legal duty where it applies);',
            'To give AI guidance and to route personal or high-risk cases to a person (contract);',
            'To take payments, send receipts, and keep tax and accounting records (contract and legal duty);',
            'To send service messages, such as verification codes, receipts, and account-deletion notices;',
            'To improve our guides by looking at the topics members ask about in aggregate;',
            'To answer your support requests and reviews.',
          ],
        ),
        LegalSection(
          heading: '4. The AI guide',
          paragraphs: [
            'The guide runs on Google Vertex AI. Before the guide replies to you for the first time, it asks for your permission in the chat. Until you agree, it does not reply and sends nothing to Google Vertex AI. Once you agree, your messages to the guide, and the profile details needed to answer them, are processed there to write a reply. You can turn the guide off at any time in Settings under AI guide; while it is off, the guide stays silent. If you ask the guide to help finish your profile, it can save details you type to your profile, and that help does not use your free AI credits. Your password and verification codes are never sent to the guide. Personal identifiers are removed from Workspace notes before the guide organises them.',
            'AI answers are general information only. We check them against verified official sources, and cases that need personal advice are passed to a person. See the Terms and Conditions, section 2.',
          ],
        ),
        LegalSection(
          heading: '5. Community chat',
          paragraphs: [
            'Messages you post are visible to other members of the same room, with your display name. Do not post personal data about yourself or anyone else that you would not want shared.',
            'Chat is live for about 30 days. We may keep an archive copy of community messages for longer for legal, safety, and analytics reasons. When you delete a message, it is hidden from members but we keep a record of it for safety and legal reasons.',
            'Helpful advice may be turned into anonymous community knowledge that the guide uses to answer other members. It does not carry your name.',
            'We remove photo location data before photos are uploaded.',
          ],
        ),
        LegalSection(
          heading: '6. Who we share data with',
          paragraphs: ['We share personal data only where it is needed:'],
          bullets: [
            'Service providers that run $name for us, including Google Cloud and Firebase for hosting, database, file storage, and AI, and email delivery;',
            'Payment providers, to take and refund payments;',
            'People you invite to see your Journey dossier. You choose who and can remove them;',
            'Courts, regulators, and law-enforcement bodies when the law requires it.',
          ],
        ),
        LegalSection(
          heading: '7. Moving data between countries',
          paragraphs: [
            'Our members and our company are in both the United Kingdom and Nigeria, and our providers run data centres in several countries. Your data may therefore be handled outside the country where you live. We use providers that apply recognised safeguards, and we handle the data under this Policy wherever it is.',
          ],
        ),
        LegalSection(
          heading: '8. How long we keep data',
          paragraphs: ['We keep data only as long as we need it:'],
          bullets: [
            'Account, profile, Journey, and Workspace data: while your account is open;',
            'Live community chat: about 30 days. Archive copies and ban records are kept as set out in section 5 and the Terms and Conditions, section 7;',
            'Safety and security signals for members who are not banned: normally up to 90 days;',
            'Ban records: while the ban is in force and for 12 months afterwards, and no longer than six years from the ban unless a legal claim is open;',
            'Strike counts: for the life of the account. Evidence behind a strike is deleted earlier, normally 12 months after the decision;',
            'Payment records: as long as tax and accounting law requires, even after you delete your account. We remove your email address from them.',
          ],
        ),
        LegalSection(
          heading: '9. Deleting your account',
          paragraphs: [
            'You can delete your account yourself: open Settings, choose Delete account, and confirm with your password. You are signed out, your mentorship listing is hidden, and a 30-day cooling-off period starts. If you sign in during those 30 days, the deletion is cancelled. We email you when you ask for deletion. Our staff can complete anonymization sooner when you ask through Help → Your data & rights, or when needed for safety.',
            'After 30 days (or sooner if staff complete it) we erase your sign-in, your profile details, your identity numbers and document files, your Workspace notes and calendar, and your Journey files. Community messages stay, with personal details removed, under the name Former Member. Journey progress and usage statistics stay without your identity. Feedback and support records are kept with personal details removed.',
            'If your chat access was removed, a minimal ban record may stay after deletion so the ban cannot be avoided by deleting the account, as set out in the Terms and Conditions, section 7. Payment records stay as set out in section 8. Emails we have already sent cannot be recalled.',
          ],
        ),
        LegalSection(
          heading: '10. Your rights',
          paragraphs: [
            'You can ask us to give you a copy of your data, correct it, erase it, restrict how we use it, move it, or stop using it for a purpose you object to. You can also ask for a person to review a decision made by automated means, such as a strike. Open Help → Your data & rights in the app (or email team@gudgide.com). We aim to reply within one month. Complex requests may take up to two further months; we will tell you within the first month if we need that time.',
            'To protect your identity, some details lock once you confirm them. Identity numbers and documents cannot be changed. Your legal name can be corrected once. Phone numbers, addresses, and your sign-in email can be changed once every 30 days. If one of these is wrong, open a correction request in Your data & rights.',
            'If you are unhappy with how we use your data, you can complain to the regulator in your country at any time. The Customer Protection Policy, sections 8, 9, and 11, names them.',
          ],
        ),
        LegalSection(
          heading: '11. Security',
          paragraphs: [
            'Data travels over encrypted connections. Access rules limit what each member and each member of staff can read. Safety signals are stored as one-way codes where possible. No system is completely secure. If you think someone has used your account, tell in-app support straight away.',
          ],
        ),
        LegalSection(
          heading: '12. Age',
          paragraphs: [
            '$name is for people aged 18 and over. We do not knowingly collect data from anyone younger, and sign-up is blocked for anyone who says they are under 18.',
          ],
        ),
        LegalSection(
          heading: '13. Changes',
          paragraphs: [
            'We may update this Policy as the service changes. We will tell you in the app about material changes.',
          ],
        ),
      ],
    );
  }

  /// Rule ids (R1-R11) match `docs/design/reporting-and-risk.md`; strike
  /// notices will cite them. Section 6 describes member reports and blocks,
  /// which the chat screen offers (functions/lib/memberReports.js).
  static LegalDocumentModel get communityRules {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Community Rules',
      lastUpdated: '21 November 2026',
      intro:
          'These rules keep $name a safe place to ask questions and share experience. They apply in community chat and anywhere members talk to each other. They sit alongside the Terms and Conditions. $name provides information about published rules; it does not give personalised immigration advice.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. The rules',
          paragraphs: ['Every strike names the rule that was broken.'],
          bullets: [
            'R1 · Keep conversations on $name. Do not share phone numbers or email addresses, or ask people to move to another app.',
            'R2 · No scams or requests for money upfront, including rental, job, and transfer offers.',
            'R3 · No fake documents, and no selling or buying visas, letters, or papers.',
            'R4 · No spam or unauthorised promotion. Do not solicit adviser, company, or partner services in the Community Lounge.',
            'R5 · Be respectful. No harassment, abuse, or discrimination.',
            'R6 · Do not share another person’s personal data.',
            'R7 · No threats, harm to children, sexual exploitation, or publishing someone’s private details.',
            'R8 · Do not pretend to be someone else.',
            'R9 · Do not use another account to get around a strike, restriction, or ban.',
            'R10 · Do not give personalised immigration advice to other members, and do not present your own immigration or legal opinion as advice. Point people to official sources or a regulated Immigration Advice Authority adviser.',
            'R11 · Do not make false or malicious reports.',
          ],
        ),
        LegalSection(
          heading: '2. Strikes',
          paragraphs: [
            'Most breaches count as a strike. Strike 1 is a warning. Strike 2 is a final warning and our team is told. Strike 3 removes your access to community chat.',
            'Each strike lowers your Community Trust Score by 10 points. Strikes do not expire. Only our team can remove one, after a review.',
            'Some breaches are serious enough that a member of our team may remove chat access straight away, after checking what happened (R3, R7, R9).',
          ],
        ),
        LegalSection(
          heading: '3. What losing chat access means',
          paragraphs: [
            'Your account stays open. You keep your Journey, Discover, Workspace, and anything you have paid for. You lose community chat, reactions, and mentorship messaging.',
          ],
        ),
        LegalSection(
          heading: '4. Review and appeals',
          paragraphs: [
            'If you think a strike or ban is wrong, ask in-app support. A different member of staff will review it, aiming to reply within 14 days. If we got it wrong, your strike count and Trust Score are put back.',
            'A third strike for a clear rule, such as sharing contact details, removes chat access automatically and is checked by our team afterwards. A person decides every other ban or posting restriction.',
          ],
        ),
        LegalSection(
          heading: '5. Repeat accounts and security',
          paragraphs: [
            'To stop people returning after a ban, we may record limited technical and identity information. What we record, why, and how long we keep it is set out in section 7 of the Terms and Conditions.',
          ],
        ),
        LegalSection(
          heading: '6. Reporting and blocking',
          paragraphs: [
            'To report a community chat message, tap Report under it, or press and hold it. Choose the rule that fits best and add a note if you like. Our team reviews every report.',
            'The message is hidden for you as soon as you report it. If it breaks R7 (threats, harm to children, sexual exploitation, or doxxing), we also hide it for everyone and alert our team at once.',
            'You can block a member from the same menu. You will stop seeing their community chat messages. They are not told, and other members still see them.',
            'Reporting in good faith is always fine. Making a false or malicious report breaks R11.',
          ],
        ),
      ],
    );
  }
}
