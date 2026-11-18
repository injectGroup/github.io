import 'package:gudgide/core/constants.dart';

/// Structured legal copy for themed rendering (not raw markdown).
///
/// Why: public Terms / Customer Protection must read like product legal text,
/// not registry dumps or informal notes. Contact is in-app support only.
class LegalSection {
  const LegalSection({
    required this.heading,
    required this.paragraphs,
    this.bullets = const [],
  });

  final String heading;
  final List<String> paragraphs;
  final List<String> bullets;
}

class LegalOperatorCard {
  const LegalOperatorCard({
    required this.corridorLabel,
    required this.companyName,
    required this.registrationLabel,
    required this.registeredOffice,
  });

  final String corridorLabel;
  final String companyName;
  final String registrationLabel;
  final String registeredOffice;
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
    ),
    LegalOperatorCard(
      corridorLabel: 'Nigeria',
      companyName: GudGideLegal.ngCompanyName,
      registrationLabel: 'RC ${GudGideLegal.ngRcNumber}',
      registeredOffice: GudGideLegal.ngRegisteredAddress,
    ),
  ];

  static LegalDocumentModel get termsAndConditions {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Terms and Conditions',
      lastUpdated: '18 November 2026',
      intro:
          'These Terms govern your access to and use of $name. By creating an account or using the service, you agree to these Terms. If you do not agree, do not use $name.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. Contracting parties',
          paragraphs: [
            'Recapture Me Ltd (United Kingdom) and RECAPTURE LTD (Nigeria) are one and the same company. We are registered in both countries to meet legal requirements and to serve customers properly in each market.',
            'The registrations listed above are that single company\'s UK and Nigeria filings. Your corridor (United Kingdom or Nigeria) determines which registration and registered office apply for local compliance and customer support — not separate unrelated businesses.',
            '$name is the trading name used by Recapture Me Ltd / RECAPTURE LTD (Nigeria) for this product.',
          ],
        ),
        LegalSection(
          heading: '2. The service',
          paragraphs: [
            '$name provides information, settlement guidance, community features, journey tools, and related services for people relocating between Nigeria and the United Kingdom.',
            'AI-generated content is general information only. It is not personalised immigration, legal, financial, or medical advice. Decisions that depend on your personal circumstances should be confirmed with a suitably qualified human adviser or regulated professional.',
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
            'Using $name is a subscription. Every account has a plan. The Free plan covers onboarding, Journey milestones, Discover listings, and general AI facts. $name Plus is a paid monthly plan that adds priority access to the Agency desk and discounts on advisor booking. The Plan screen in your account lists what each plan includes. We may improve or change plan features over time, and we will tell you in the app if a change affects what you pay for.',
            'Before you subscribe, we show the price, the billing period, and how often it renews. United Kingdom corridor charges are in GBP. Nigeria corridor charges are in NGN.',
            'A paid subscription renews every month until you cancel it. You can cancel at any time from the Plan screen or through in-app support. After you cancel, you keep the paid features until the end of the period you have already paid for, and we do not charge you again. We do not refund part-used periods except where the law or the Customer Protection Policy says we must.',
            'If we change the price of a plan, we give you notice in the app before the new price applies to you, and you may cancel before then. If a payment fails, we may move your account to the Free plan. Your account and your data stay in place.',
            'Advisor sessions are separate, one-off paid services. They are not part of a subscription. The price is shown before you confirm.',
            'Job seekers are not charged by $name for job placement.',
            'Your statutory cancellation and refund rights are set out in the Customer Protection Policy. Nothing in this section limits them.',
          ],
        ),
        LegalSection(
          heading: '6. Liability',
          paragraphs: [
            'To the fullest extent permitted by law, $name and Recapture (under either registration) are not liable for losses arising from reliance on general information in the app, from third-party services, or from events outside our reasonable control.',
            'Nothing in these Terms excludes or limits liability that cannot be excluded or limited under applicable law, including liability for death or personal injury caused by negligence, or for fraud or fraudulent misrepresentation.',
            'Additional customer-protection commitments are set out in the Customer Protection Policy.',
          ],
        ),
        LegalSection(
          heading: '7. Data protection',
          paragraphs: [
            'We process personal data as needed to provide and secure the service. United Kingdom processing is handled under UK data-protection law. Nigeria processing is handled under applicable Nigerian data-protection requirements. Identity documents are used only where required for verification or compliance.',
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
            'For questions, complaints, or notices about these Terms, use in-app chat or the support channels available in your account. Staff and administrators respond through the $name dashboard. Do not rely on external email for service of support requests.',
            'You may also contact a regulator or take legal action at any time. Section 11 of the Customer Protection Policy lists the regulators for the United Kingdom and Nigeria.',
          ],
        ),
        LegalSection(
          heading: '10. Governing law',
          paragraphs: [
            'These Terms are governed by the laws of England and Wales for all users, including those whose corridor is the United Kingdom or Nigeria. Dual UK and Nigeria registration of the same Recapture company remains for local compliance and customer support; it does not change this governing law. Nothing in this clause affects mandatory consumer protections that apply where you live.',
          ],
        ),
      ],
    );
  }

  static LegalDocumentModel get customerProtection {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Customer Protection Policy',
      lastUpdated: '18 November 2026',
      intro:
          'This Policy explains how $name protects customers and how you can raise concerns. It applies alongside the Terms and Conditions.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. Accountability',
          paragraphs: [
            'Recapture Me Ltd (United Kingdom) and RECAPTURE LTD (Nigeria) are one and the same company, registered in both countries to meet legal requirements and serve customers properly. That company trades as $name and is accountable for the service. Your corridor identifies which registration and office apply for your experience and local compliance.',
          ],
        ),
        LegalSection(
          heading: '2. Core protections',
          paragraphs: ['We apply the following safeguards when you use $name:'],
          bullets: [
            'Clear company identity — UK and Nigeria registration details for the same Recapture company, trading as $name, are shown in this Policy and the Terms;',
            'No job-placement fees for job seekers;',
            'AI guidance is general information only; personalised or high-risk cases are escalated to human support or regulated partners where required;',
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
            'Subject to legal retention requirements, you may request access to, correction of, or deletion of personal data we hold about you by contacting support in the app.',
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
            'If you were charged by mistake, charged twice, or charged after you cancelled, tell in-app support and we will investigate and put it right;',
            'Cancelling a paid plan does not delete your account or your data;',
            'The refund rights in sections 8 and 9 apply in addition to this section.',
          ],
        ),
        LegalSection(
          heading: '8. Your rights in the United Kingdom',
          paragraphs: [
            'These rights apply if you live in the United Kingdom or use the United Kingdom corridor. They come from law. We cannot take them away, and nothing in our Terms limits them.',
          ],
          bullets: [
            'Consumer Rights Act 2015: digital services must be as described, of satisfactory quality, and provided with reasonable care and skill. If they are not, you may be entitled to have the problem fixed, a price reduction, or a refund. Terms that are unfair do not bind you.',
            'Consumer Contracts Regulations 2013: when you subscribe online, you normally have 14 days from the day you subscribe to change your mind and cancel. If you ask us to start the service within those 14 days, you pay only for the days you have used.',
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
            'Federal Competition and Consumer Protection Act 2018: you are protected against misleading claims, unfair contract terms, and unsafe or poor-quality services. You have the right to clear information about price and terms, to be heard, and to a fair remedy, which can include a refund.',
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

  /// Rule ids (R1-R11) match `docs/design/reporting-and-risk.md`; strike
  /// notices will cite them. Member reports are not live yet, so they are
  /// described here only once the reporting task ships.
  static LegalDocumentModel get communityRules {
    const name = GudGideLegal.tradingName;
    return LegalDocumentModel(
      title: 'Community Rules',
      lastUpdated: '18 November 2026',
      intro:
          'These rules keep $name a safe place to ask questions and share experience. They apply in community chat and anywhere members talk to each other. They sit alongside the Terms and Conditions.',
      operators: _operators,
      sections: [
        LegalSection(
          heading: '1. The rules',
          paragraphs: ['Every strike names the rule that was broken.'],
          bullets: [
            'R1 · Keep conversations on $name. Do not share phone numbers or email addresses, or ask people to move to another app.',
            'R2 · No scams or requests for money upfront, including rental, job, and transfer offers.',
            'R3 · No fake documents, and no selling or buying visas, letters, or papers.',
            'R4 · No spam or unauthorised promotion.',
            'R5 · Be respectful. No harassment, abuse, or discrimination.',
            'R6 · Do not share another person’s personal data.',
            'R7 · No threats, harm to children, sexual exploitation, or publishing someone’s private details.',
            'R8 · Do not pretend to be someone else.',
            'R9 · Do not use another account to get around a strike, restriction, or ban.',
            'R10 · Do not present your own immigration or legal opinion as advice.',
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
      ],
    );
  }
}
