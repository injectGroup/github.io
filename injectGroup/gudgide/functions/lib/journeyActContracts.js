/**
 * Journey act-loop contracts (Stages 3–7).
 * Keep in sync with lib/features/journey/journey_act_contracts.dart.
 *
 * proofMode:
 * - appointment — date/ref → calendar critical → default ~2d remind + ask
 *   preferred remindAt → booked/done. If already booked/done: acknowledge /
 *   remaining unique work only (no re-book). Instruct includes stuck-help invite.
 * - completion — member proves the real-world action → done (calendar optional);
 *   same already-confirmed short-circuit when milestone is booked/done.
 */

const JOURNEY_ACT_CONTRACTS = Object.freeze({
  // —— Stage 3 appointments ——
  "s3-tb-test": Object.freeze({
    taskId: "s3-tb-test",
    milestoneKey: "tb_test",
    proofMode: "appointment",
    command:
      "Book at an approved clinic (or confirm you do not need a TB test); reply here with the appointment date and time, or say you are not required. If the booking page confuses you, reply here for help. After the date: calendar it, state the default ~2-day remind, and ask their preferred remind time. If already booked/done, do not re-ask to book.",
    proofHint: "appointment date/time, or not-required confirmation",
  }),
  "s3-visa-decision": Object.freeze({
    taskId: "s3-visa-decision",
    milestoneKey: "visa_decision",
    proofMode: "completion",
    command:
      "Confirm biometrics / visa interview is done and record the decision (granted, refused, or still waiting with any official date); reply here with that status before school/employer pre-travel or housing.",
    proofHint: "interview done + granted / refused / waiting (+ date if any)",
  }),
  "s3-students-purpose-prep": Object.freeze({
    taskId: "s3-students-purpose-prep",
    milestoneKey: "purpose_start",
    proofMode: "completion",
    command:
      "Confirm school pre-travel requirements and enrolment / orientation dates; reply here with the dates so they can go on the calendar.",
    proofHint: "pre-travel checklist + enrolment / orientation dates",
  }),
  "s3-workers-purpose-prep": Object.freeze({
    taskId: "s3-workers-purpose-prep",
    milestoneKey: "purpose_start",
    proofMode: "completion",
    command:
      "Confirm employer pre-travel requirements, job start date, and first-week location; reply here with the dates so they can go on the calendar.",
    proofHint: "pre-travel checklist + job start / first-week dates",
  }),
  "s3-family-purpose-prep": Object.freeze({
    taskId: "s3-family-purpose-prep",
    milestoneKey: "purpose_start",
    proofMode: "completion",
    command:
      "Confirm family pre-travel requirements, arrival timing, and any school term dates; reply here with the dates so they can go on the calendar.",
    proofHint: "pre-travel checklist + arrival / school dates",
  }),
  "s3-purpose-prep": Object.freeze({
    taskId: "s3-purpose-prep",
    milestoneKey: "purpose_start",
    proofMode: "completion",
    command:
      "Confirm settle pre-travel requirements and start dates; reply here with the dates so they can go on the calendar.",
    proofHint: "pre-travel checklist + settle start dates",
  }),
  "s3-students-housing-search": Object.freeze({
    taskId: "s3-students-housing-search",
    milestoneKey: "housing_search",
    proofMode: "completion",
    command:
      "After visa decision and school pre-travel: shortlist halls, hostel, or first private housing without paying a deposit before a verified viewing; reply here with your shortlist or written offer status.",
    proofHint: "housing shortlist or written offer in progress",
  }),
  "s3-workers-housing-search": Object.freeze({
    taskId: "s3-workers-housing-search",
    milestoneKey: "housing_search",
    proofMode: "completion",
    command:
      "After visa decision and employer pre-travel: shortlist hostel or first private housing near work without paying a deposit before a verified viewing; reply here with your shortlist or written offer status.",
    proofHint: "housing shortlist or written offer in progress",
  }),
  "s3-housing-search": Object.freeze({
    taskId: "s3-housing-search",
    milestoneKey: "housing_search",
    proofMode: "completion",
    command:
      "After visa decision and pre-travel: shortlist hostel or first private housing without paying a deposit before a verified viewing; reply here with your shortlist or written offer status.",
    proofHint: "housing shortlist or written offer in progress",
  }),
  "s3-scam-housing": Object.freeze({
    taskId: "s3-scam-housing",
    milestoneKey: "scam_housing_search",
    proofMode: "completion",
    command:
      "Run the overseas housing-scam checklist before any deposit or reservation fee: who will verify the property in the UK, and confirm you will not pay via Western Union / crypto / urgent pressure; reply here with that plan.",
    proofHint:
      "trusted UK checker named (or halls/hostel) + no-pay-before-viewing confirmation",
  }),
  "s3-housing-lease": Object.freeze({
    taskId: "s3-housing-lease",
    milestoneKey: "housing_lease",
    proofMode: "completion",
    command:
      "Get the REAL written terms they are being asked to accept (draft AST/tenancy, offer + clauses, or holding-deposit terms — not a generic web sample, and not a tenancy application / interest form alone). Ask them to attach from Reply here (paperclip) — it saves to Workspace → Documents → Housing lease / tenancy without leaving chat (Documents section still works). When uploaded — or list_workspace_summary shows housing_lease with a file — call analyse_workspace_document mode=understand (open Gemini-style read of the file bytes; housing_lease is a filing slot only — never assume the file is a lease from the slot). Use reading / isWrittenTerms / documentKind: if the file is an application or other non-terms paperwork, name what it is, give brief Path A advice on that form, still ask for the real written terms, and do NOT stageComplete; only run a full written-terms red-flag read when isWrittenTerms=true (not legal advice; never say sign / do not sign). Halls/hostel with no private lease: confirm that instead. Do NOT pitch paid advisers. Only if they clearly ask for a human check or sound stuck getting someone to look: point once to Lounge → Private AI for Path A support (not legal sign-off). Then note concerns in Draft.",
    proofHint:
      "real written terms open-read + conversational red-flag review (not application-only), or halls/hostel — no private lease",
  }),
  "s3-fx-transfer": Object.freeze({
    taskId: "s3-fx-transfer",
    milestoneKey: "fx_transfer",
    proofMode: "completion",
    command:
      "Choose how you will handle FX risk over a long wait (buffer, earlier regulated transfer, or both); reply here with that plan in Draft.",
    proofHint: "FX buffer and/or transfer plan",
  }),
  "s3-housing-move-in": Object.freeze({
    taskId: "s3-housing-move-in",
    milestoneKey: "housing_move_in",
    proofMode: "appointment",
    command:
      "After housing is lined up, confirm the available-from / move-in date in writing; reply here with that date so it can go on the calendar (default ~2-day remind + ask preferred remind time). If already set, acknowledge — do not re-ask for the same date.",
    proofHint: "move-in or available-from date",
  }),
  "s3-flights-book": Object.freeze({
    taskId: "s3-flights-book",
    milestoneKey: "flight",
    proofMode: "appointment",
    command:
      "Book or hold a flight that lands about one or two days after your housing move-in date; reply here with the travel date or booking reference. Stuck on booking? Reply here for help. Then calendar + default ~2-day remind + ask preferred remind time. If already booked, do not re-ask to book.",
    proofHint: "travel date or booking reference",
  }),
  "s3-travel-day": Object.freeze({
    taskId: "s3-travel-day",
    milestoneKey: "travel_day",
    proofMode: "completion",
    command:
      "Finish a travel-day checklist (docs, charged phone, contactless, landing float, offline route); reply here when the pack is ready.",
    proofHint: "travel-day checklist confirmed",
  }),
  "s3-airport-transit": Object.freeze({
    taskId: "s3-airport-transit",
    milestoneKey: "airport_transit",
    proofMode: "completion",
    command:
      "Install Citymapper or TfL Go and plan Tube/rail/bus from the airport to housing (no black cab); reply here when the app is installed and the route is saved or clear.",
    proofHint: "Citymapper/TfL Go installed + route planned",
  }),
  "s3-confirm-arrived": Object.freeze({
    taskId: "s3-confirm-arrived",
    milestoneKey: "arrived",
    proofMode: "completion",
    command:
      "Confirm you have landed and reached your housing or hostel; reply here when that is true so Stage 4 can open.",
    proofHint: "confirmation you reached housing after landing",
  }),
  "s3-ng-dest-confirm-arrived": Object.freeze({
    taskId: "s3-ng-dest-confirm-arrived",
    milestoneKey: "arrived",
    proofMode: "completion",
    command:
      "Confirm you have landed in Nigeria and reached your first housing or host; reply here when that is true so Stage 4 can open.",
    proofHint: "confirmation you reached first housing after landing in Nigeria",
  }),
  "s3-ng-dest-flights-book": Object.freeze({
    taskId: "s3-ng-dest-flights-book",
    milestoneKey: "flights",
    proofMode: "appointment",
    command:
      "Book your flight to Nigeria when first-night housing is clear; reply here with the arrival date and airport. Stuck? Reply here for help. Then calendar + default ~2-day remind + ask preferred remind time. If already booked, do not re-ask to book.",
    proofHint: "arrival date and airport",
  }),
  "s3-ng-dest-temp-housing": Object.freeze({
    taskId: "s3-ng-dest-temp-housing",
    milestoneKey: "ng_temp_housing",
    proofMode: "completion",
    command:
      "Lock first-night housing in Nigeria; reply with the city and whether it is family, hotel, or verified short stay.",
    proofHint: "first-night housing confirmed",
  }),
  "s3-ng-dest-landing-cash": Object.freeze({
    taskId: "s3-ng-dest-landing-cash",
    milestoneKey: "ng_landing_cash",
    proofMode: "completion",
    command:
      "Set landing cash and FX contingency for the first days; reply with the buffer you will carry.",
    proofHint: "landing cash / FX buffer stated",
  }),
  "s3-ng-visa-appointment": Object.freeze({
    taskId: "s3-ng-visa-appointment",
    milestoneKey: "vac_biometrics",
    proofMode: "appointment",
    command:
      "Book your biometrics appointment on the official site; reply here with the date and time (stuck on the page? reply here for help). Then confirm the full bring-pack is ready (passport, appointment letter, UKVI checklist / supporting papers, and TB certificate when required), calendar it, state the default ~2-day remind, and ask their preferred remind time. If already booked/done, skip re-book — finish pack / calendar only if still needed.",
    proofHint:
      "appointment date/time + docs-ready confirmation (TB when required)",
  }),
  "s3-asylum-interview": Object.freeze({
    taskId: "s3-asylum-interview",
    milestoneKey: "visa_interview",
    proofMode: "appointment",
    command:
      "When you have a screening or interview date, reply here with the date and time so it can go on your calendar (default ~2-day remind + ask preferred remind time). Stuck preparing? Reply here for help. If the date is already booked/done, acknowledge — do not re-ask.",
    proofHint: "interview/screening date/time",
  }),
  "s3-family-ihs": Object.freeze({
    taskId: "s3-family-ihs",
    milestoneKey: "vac_biometrics",
    proofMode: "appointment",
    command:
      "Complete IHS and book biometrics on the official flow; reply here with the biometrics date and time (stuck? reply here for help). Then calendar + default ~2-day remind + ask preferred remind time. If already booked, do not re-ask to book.",
    proofHint: "biometrics date/time",
  }),
  "s3-visitors-border": Object.freeze({
    taskId: "s3-visitors-border",
    milestoneKey: "vac_biometrics",
    proofMode: "appointment",
    command:
      "If biometrics is required for your visit, book on the official site and reply here with the date and time (stuck? reply here for help); otherwise confirm not required. Then calendar + default ~2-day remind + ask preferred remind time when dated. If already booked/done, do not re-ask to book.",
    proofHint: "biometrics date/time, or not-required confirmation",
  }),

  // —— Stage 4 settle ACTs ——
  "s4-digital-status": Object.freeze({
    taskId: "s4-digital-status",
    milestoneKey: "digital_status",
    proofMode: "completion",
    command:
      "Set up or confirm your eVisa / share code on the official site; reply here when it is done (or paste the status you see).",
    proofHint: "confirmation that eVisa/share code is set up",
  }),
  "s4-citizen-ni-id": Object.freeze({
    taskId: "s4-citizen-ni-id",
    milestoneKey: "ni_id",
    proofMode: "completion",
    command:
      "Confirm or reclaim your National Insurance number; reply here when you have it (or the application reference).",
    proofHint: "NI confirmed or application reference",
  }),
  "s4-healthcare": Object.freeze({
    taskId: "s4-healthcare",
    milestoneKey: "gp_registration",
    proofMode: "completion",
    command:
      "Register with a GP (or confirm you already are); reply here with the practice name or registration date.",
    proofHint: "GP practice name or registration confirmation",
  }),
  "s4-financial-rails": Object.freeze({
    taskId: "s4-financial-rails",
    milestoneKey: "bank_tax",
    proofMode: "completion",
    command:
      "Open or confirm a UK bank account and note your tax ID path; reply here when the account is open (or application submitted).",
    proofHint: "bank opened / application submitted",
  }),
  "s4-citizen-electoral-roll": Object.freeze({
    taskId: "s4-citizen-electoral-roll",
    milestoneKey: "electoral_roll",
    proofMode: "completion",
    command:
      "Register on the electoral roll (or confirm you are); reply here when done.",
    proofHint: "electoral roll registered confirmation",
  }),
  "s4-housing": Object.freeze({
    taskId: "s4-housing",
    milestoneKey: "move_in_pack",
    proofMode: "completion",
    command:
      "Go capture your move-in evidence now: dated inventory photos (and a short video if useful), gas/electric/water meter shots, who holds keys, landlord/agent contact, and which bills start today. Prefer attach from Reply here (paperclip) into Documents so I can verify — if you would rather not upload, reply here with a clear confirmation of what you captured. Put a short contacts/bills/meters summary in Draft after. Written-terms AI review was Stage 3 s3-housing-lease.",
    proofHint:
      "prefer chat-attached inventory photos/video; or clear confirm of meters/contacts/bills if they decline upload",
  }),
  "s4-family-school": Object.freeze({
    taskId: "s4-family-school",
    milestoneKey: "school_placement",
    proofMode: "completion",
    command:
      "Start council school / childcare steps if needed; reply with application date or place offered, or that no school-age children / childcare is needed yet.",
    proofHint:
      "school/childcare application or place confirmation, or not needed yet",
  }),
  "s4-council-tax": Object.freeze({
    taskId: "s4-council-tax",
    milestoneKey: "council_tax",
    proofMode: "completion",
    command:
      "Confirm Council Tax for this address: register with the local council, confirm a student exemption, or confirm landlord/halls/all-inclusive rent already covers it; reply here when done.",
    proofHint:
      "registered, exemption confirmed, or landlord/halls covers it",
  }),
  "s4-tv-licence": Object.freeze({
    taskId: "s4-tv-licence",
    milestoneKey: "tv_licence",
    proofMode: "completion",
    command:
      "Check TV Licensing rules for your address; buy a licence if needed, or reply that you do not need one.",
    proofHint: "licence bought, or not-required confirmation",
  }),
  "s4-driving-licence": Object.freeze({
    taskId: "s4-driving-licence",
    milestoneKey: "driving_licence",
    proofMode: "completion",
    command:
      "Check GOV.UK rules for your licence; reply with exchange plan, test plan, or that you will not drive yet.",
    proofHint: "exchange/test plan or not-driving confirmation",
  }),
  "s4-dentist": Object.freeze({
    taskId: "s4-dentist",
    milestoneKey: "dentist",
    proofMode: "completion",
    command:
      "Call NHS practices taking new patients, or confirm you already have cover / will use private care / are deferring for now; reply with a practice name, wait-list confirmation, or deferred/already-covered note.",
    proofHint:
      "practice name, wait-list, deferred, or already covered",
  }),
  "s4-utilities": Object.freeze({
    taskId: "s4-utilities",
    milestoneKey: "utilities",
    proofMode: "completion",
    command:
      "Open or transfer gas/electric/water/broadband as needed; reply when accounts are set, or which bills are included in rent or halls.",
    proofHint: "utilities set up or included-in-rent note",
  }),
  "s4-tenancy-rights": Object.freeze({
    taskId: "s4-tenancy-rights",
    milestoneKey: "tenancy_rights",
    proofMode: "completion",
    command:
      "Stage 3 already taught deposit protection before pay — now confirm you received the scheme details (or halls / no deposit / no private tenancy); reply with the scheme name, that you chased the landlord, or the not-applicable note.",
    proofHint:
      "scheme details received, landlord chase, or halls/no deposit/no private tenancy",
  }),
  "s4-mobile-phone": Object.freeze({
    taskId: "s4-mobile-phone",
    milestoneKey: "mobile_phone",
    proofMode: "completion",
    command:
      "Get a UK mobile number; reply here with the number ready (last 4 digits is fine) or SIM ordered.",
    proofHint: "UK number ready or SIM ordered",
  }),
  "s4-scam-housing-job": Object.freeze({
    taskId: "s4-scam-housing-job",
    milestoneKey: "scam_housing_job",
    proofMode: "completion",
    command:
      "Refresh the housing/job scam checklist on any new in-UK offer (Stage 3 already covered overseas search); reply with what you checked and that you will not pay before a verified viewing.",
    proofHint: "in-UK checklist done + safe next step stated",
  }),
  "s4-scam-remittance": Object.freeze({
    taskId: "s4-scam-remittance",
    milestoneKey: "scam_remittance",
    proofMode: "completion",
    command:
      "Refuse unsafe money-transfer or investment offers and confirm you will only use regulated channels; reply with what you refused or the red flags you will watch for. Do not lock a provider brand yet — Stage 6 comparison comes after you learn and compare options.",
    proofHint: "scam refused or red-flag checklist confirmed (no brand pick)",
  }),
  "s4-ng-dest-banking-housing": Object.freeze({
    taskId: "s4-ng-dest-banking-housing",
    milestoneKey: "ng_banking_housing",
    proofMode: "completion",
    command:
      "Start banking and safe housing steps for Nigeria; reply with what you opened or viewed and any scam checks you ran.",
    proofHint: "banking/housing progress + scam check",
  }),
  "s4-ng-dest-first-90": Object.freeze({
    taskId: "s4-ng-dest-first-90",
    milestoneKey: "ng_first_90",
    proofMode: "completion",
    command:
      "Pick your first 90-day admin actions; reply with the top three you will do this week.",
    proofHint: "three concrete first-90 actions",
  }),
  "s4-ng-citizen-admin": Object.freeze({
    taskId: "s4-ng-citizen-admin",
    milestoneKey: "ng_citizen_admin",
    proofMode: "completion",
    command:
      "Complete the citizen admin checklist items you still need; reply with what is done.",
    proofHint: "admin items completed note",
  }),
  "s4-ng-dest-sim-power": Object.freeze({
    taskId: "s4-ng-dest-sim-power",
    milestoneKey: "ng_sim_power",
    proofMode: "completion",
    command:
      "Get a local SIM and note your power/internet backup; reply with number ready (last 4 digits fine) and backup plan.",
    proofHint: "SIM ready + power/internet backup",
  }),
  "s4-ng-dest-nin-identity": Object.freeze({
    taskId: "s4-ng-dest-nin-identity",
    milestoneKey: "ng_nin",
    proofMode: "completion",
    command:
      "Check NIN status on an official portal; reply with ready or the next update appointment step.",
    proofHint: "NIN ready or next update step",
  }),
  "s4-ng-dest-healthcare": Object.freeze({
    taskId: "s4-ng-dest-healthcare",
    milestoneKey: "ng_healthcare",
    proofMode: "completion",
    command:
      "Name a nearby clinic/hospital and an emergency contact; reply when set.",
    proofHint: "clinic + emergency contact",
  }),
  "s4-ng-dest-scam-housing-job": Object.freeze({
    taskId: "s4-ng-dest-scam-housing-job",
    milestoneKey: "ng_scam_housing_job",
    proofMode: "completion",
    command:
      "Run the housing/job scam checklist on any live offer; reply with what you checked and that you will not pay before a verified viewing.",
    proofHint: "checklist done + safe next step",
  }),
  "s4-ng-dest-students-campus": Object.freeze({
    taskId: "s4-ng-dest-students-campus",
    milestoneKey: "ng_campus_settle",
    proofMode: "completion",
    command:
      "Confirm campus/school essentials this week; reply with housing or ID status and one scam check you ran.",
    proofHint: "campus status + scam check",
  }),
  "s5-ng-dest-cv-localise": Object.freeze({
    taskId: "s5-ng-dest-cv-localise",
    milestoneKey: "ng_cv_localised",
    proofMode: "completion",
    command:
      "Localise your CV and professional profile for Nigeria; reply when updated or list the changes you made.",
    proofHint: "CV updated or localisation changes listed",
  }),
  "s5-ng-dest-career-edu": Object.freeze({
    taskId: "s5-ng-dest-career-edu",
    milestoneKey: "ng_career_brief",
    proofMode: "completion",
    command:
      "Sketch how you will earn in the first months; reply with salary, freelance, or business and one scam check.",
    proofHint: "income sketch + scam check",
  }),
  "s4-students-campus-first": Object.freeze({
    taskId: "s4-students-campus-first",
    milestoneKey: "campus_settle",
    proofMode: "completion",
    command:
      "Confirm your campus base this week and list first-week essentials (student ID / campus card, bank intro letter, GP); reply with that list (Stage 3 already owned housing search / scam / written-terms).",
    proofHint: "campus base + first-week essentials list",
  }),

  // —— Stage 5 career / student ACTs ——
  "s5-cv": Object.freeze({
    taskId: "s5-cv",
    milestoneKey: "cv_localised",
    proofMode: "completion",
    command:
      "Localise your CV and LinkedIn for UK recruiters; reply when uploaded or list the changes you made.",
    proofHint: "CV uploaded or localisation changes listed",
  }),
  "s5-license": Object.freeze({
    taskId: "s5-license",
    milestoneKey: "license_conversion",
    proofMode: "completion",
    command:
      "Map licence conversion / onboarding steps with dates if your role needs it; reply with the plan or booked exam date, or that conversion is not needed for your role.",
    proofHint: "conversion plan, exam date, or not needed for my role",
  }),
  "s5-credit": Object.freeze({
    taskId: "s5-credit",
    milestoneKey: "credit_build",
    proofMode: "completion",
    command:
      "Start one credit-building step (electoral roll, rental reporting, or starter product); reply with what you did.",
    proofHint: "credit step completed",
  }),
  "s5-tax-code": Object.freeze({
    taskId: "s5-tax-code",
    milestoneKey: "tax_work_rights",
    proofMode: "completion",
    command:
      "Check your tax code and workplace rights / hours on your payslip or offer when employed; reply with the code and any issue you will raise, or that you are not on UK payroll yet.",
    proofHint: "tax code noted + rights/hours check, or not on UK payroll yet",
  }),
  "s5-side-hustle": Object.freeze({
    taskId: "s5-side-hustle",
    milestoneKey: "side_hustle_plan",
    proofMode: "completion",
    command:
      "Confirm whether your visa allows the side income, then write a one-page plan; reply with allowed/not-allowed and the plan.",
    proofHint: "visa-legal check + short plan",
  }),
  "s5-citizen-self-employment": Object.freeze({
    taskId: "s5-citizen-self-employment",
    milestoneKey: "self_employment",
    proofMode: "completion",
    command:
      "Register or plan HMRC self-employment steps; reply with registration status or next filing date.",
    proofHint: "HMRC registration or next date",
  }),
  "s5-citizen-dual-tax": Object.freeze({
    taskId: "s5-citizen-dual-tax",
    milestoneKey: "dual_tax",
    proofMode: "completion",
    command:
      "Capture a simple UK/abroad day-count worksheet; reply when the draft is in Draft or Notes.",
    proofHint: "day-count worksheet drafted",
  }),
  "s5-pension": Object.freeze({
    taskId: "s5-pension",
    milestoneKey: "pension",
    proofMode: "completion",
    command:
      "Ask payroll or check your portal for workplace pension enrolment when employed; reply with enrolled / opted out / not yet, or that you have no UK employer yet.",
    proofHint:
      "pension status from employer, or no UK employer yet",
  }),
  "s5-payslip": Object.freeze({
    taskId: "s5-payslip",
    milestoneKey: "payslip",
    proofMode: "completion",
    command:
      "Open your latest UK payslip and name every deduction when you have one; reply with any line you will query, or that you are not on UK payroll yet.",
    proofHint: "payslip lines reviewed, or not on UK payroll yet",
  }),
  "s5-self-assessment": Object.freeze({
    taskId: "s5-self-assessment",
    milestoneKey: "self_assessment",
    proofMode: "completion",
    command:
      "Check if you must register for Self Assessment; reply with register-by date or not-required.",
    proofHint: "register-by date or not-required",
  }),
  "s5-students-work-rules": Object.freeze({
    taskId: "s5-students-work-rules",
    milestoneKey: "student_work_rules",
    proofMode: "completion",
    command:
      "Look up your current student work-hour rules on GOV.UK / your CAS conditions; reply with your term-time and holiday hour limits in your own words.",
    proofHint: "term-time and holiday hour limits stated",
  }),
  "s5-students-land-job-search": Object.freeze({
    taskId: "s5-students-land-job-search",
    milestoneKey: "land_job_search",
    proofMode: "completion",
    command:
      "Start job search as soon as you land (careers service + 3 roles); reply with the three roles or applications started.",
    proofHint: "three roles or applications started",
  }),
  "s5-students-network-compete": Object.freeze({
    taskId: "s5-students-network-compete",
    milestoneKey: "network_compete",
    proofMode: "completion",
    command:
      "Join one society, competition, or networking event that builds your UK network for post-study retention; reply with the event/society and date.",
    proofHint: "society/competition/event + date",
  }),
  "s5-students-sponsor-ready": Object.freeze({
    taskId: "s5-students-sponsor-ready",
    milestoneKey: "sponsor_ready",
    proofMode: "completion",
    command:
      "Build a sponsorship-ready profile (projects, LinkedIn, target role family) and list employers you will research on the official sponsor register — do not invent job offers; reply with the profile checklist and three target research names.",
    proofHint: "profile checklist + three research targets",
  }),

  // —— Stage 6 family / remittance ACTs ——
  "s6-family-sponsor": Object.freeze({
    taskId: "s6-family-sponsor",
    milestoneKey: "family_sponsor",
    proofMode: "completion",
    command:
      "If you plan to sponsor family, fill the sponsor threshold worksheet with current income and dependents; reply when Draft has it, or that you are not planning to sponsor now.",
    proofHint: "sponsor worksheet in Draft, or not planning to sponsor now",
  }),
  "s6-ilr-tracker": Object.freeze({
    taskId: "s6-ilr-tracker",
    milestoneKey: "ilr_tracker",
    proofMode: "completion",
    command:
      "Start your absence log for settlement if you are aiming at ILR; reply with trips logged, tracker started in Draft, or that you are not aiming at ILR yet.",
    proofHint: "absence log started, or not aiming at ILR yet",
  }),
  "s6-citizen-sponsor-family": Object.freeze({
    taskId: "s6-citizen-sponsor-family",
    milestoneKey: "citizen_sponsor",
    proofMode: "completion",
    command:
      "If you plan to sponsor family, draft your citizen sponsor income and evidence plan; reply when it is in Draft, or that you are not planning to sponsor now.",
    proofHint: "citizen sponsor plan in Draft, or not planning to sponsor now",
  }),
  "s6-child-benefit": Object.freeze({
    taskId: "s6-child-benefit",
    milestoneKey: "child_benefit",
    proofMode: "completion",
    command:
      "Check Child Benefit eligibility for your status; reply with claim started, not eligible, or still checking with the official source.",
    proofHint: "claim status or eligibility note",
  }),
  "s6-school-transition": Object.freeze({
    taskId: "s6-school-transition",
    milestoneKey: "school_transition",
    proofMode: "completion",
    command:
      "Note council school deadlines for each child; reply with the next deadline you will meet.",
    proofHint: "next school deadline noted",
  }),
  "s6-remittance-comparison": Object.freeze({
    taskId: "s6-remittance-comparison",
    milestoneKey: "remittance_compare",
    proofMode: "completion",
    command:
      "Compare at least two regulated providers on fee + rate; reply with your chosen corridor.",
    proofHint: "two providers compared + choice",
  }),
  "s6-scam-investment": Object.freeze({
    taskId: "s6-scam-investment",
    milestoneKey: "scam_investment",
    proofMode: "completion",
    command:
      "Run the investment-scam checklist on any live pitch; reply with what you verified or refused.",
    proofHint: "checklist done or pitch refused",
  }),

  // —— Stage 7 wealth practice ACTs ——
  "s7-wealth-plan": Object.freeze({
    taskId: "s7-wealth-plan",
    milestoneKey: "wealth_plan",
    proofMode: "completion",
    command:
      "Write a one-page wealth plan (emergency fund, ISA/pension next step, careful home funding); reply when Draft has it.",
    proofHint: "wealth plan in Draft",
  }),
  "s7-citizen-wealth-plan": Object.freeze({
    taskId: "s7-citizen-wealth-plan",
    milestoneKey: "wealth_plan_citizen",
    proofMode: "completion",
    command:
      "Write your returning-citizen wealth plan; reply when Draft has it.",
    proofHint: "citizen wealth plan in Draft",
  }),
  "s7-host-wealth": Object.freeze({
    taskId: "s7-host-wealth",
    milestoneKey: "host_wealth_edu",
    proofMode: "completion",
    command:
      "Pick your next host-country wealth action (emergency fund, ISA, or pension check); reply with the one action and when you will do it.",
    proofHint: "one next wealth action + timing",
  }),
  "s7-home-invest": Object.freeze({
    taskId: "s7-home-invest",
    milestoneKey: "home_invest_edu",
    proofMode: "completion",
    command:
      "State how you will avoid informal ‘build for me’ deals; reply with your safe method or that you will wait.",
    proofHint: "safe home-invest method or wait decision",
  }),
  "s7-trade": Object.freeze({
    taskId: "s7-trade",
    milestoneKey: "trade_edu",
    proofMode: "completion",
    command:
      "Say which lanes apply for you now — send items home (clothes/meds/food), bring items from home, commercial trade, or none. For each yes, list customs/carrier next steps (no duty amounts); otherwise reply that none are in scope yet.",
    proofHint: "personal send/receive and/or trade next steps, or none",
  }),
  "s7-citizen-trade": Object.freeze({
    taskId: "s7-citizen-trade",
    milestoneKey: "trade_edu_citizen",
    proofMode: "completion",
    command:
      "Say which lanes apply for you now — send items home (clothes/meds/food), bring items from home, commercial trade, or none. For each yes, list customs/freight next steps (no duty amounts); otherwise reply that none are in scope yet.",
    proofHint: "personal send/receive and/or trade next steps, or none",
  }),
});

const ACT_MILESTONE_KEYS = Object.freeze([
  ...new Set(
    Object.values(JOURNEY_ACT_CONTRACTS).map((c) => c.milestoneKey)
  ),
]);

/**
 * @param {string|null|undefined} taskId
 * @returns {{ taskId: string, milestoneKey: string, proofMode: string, command: string, proofHint: string }|null}
 */
function journeyActContractFor(taskId) {
  const id = String(taskId || "").trim();
  if (!id) return null;
  return JOURNEY_ACT_CONTRACTS[id] || null;
}

/**
 * @param {string|null|undefined} status
 * @returns {boolean}
 */
function journeyActMilestoneSatisfied(status) {
  const s = String(status || "")
    .trim()
    .toLowerCase();
  return s === "booked" || s === "done";
}

/**
 * Member clearly stated booking proof or completion proof for an act step.
 * Used to set allowInventBooked when merging relocationMilestones.
 * @param {string} message
 * @param {string|null|undefined} taskId
 * @returns {boolean}
 */
function memberStatedActBooking(message, taskId) {
  const text = String(message || "");
  if (!text.trim()) return false;
  const contract = journeyActContractFor(taskId);
  if (!contract) return false;

  if (
    /\b(?:do not|don't|dont)\s+need\b/i.test(text) ||
    /\bnot\s+required\b/i.test(text) ||
    /\bexempt\b/i.test(text) ||
    /\bno\s+TB\s+test\s+(?:needed|required)\b/i.test(text) ||
    /\bno\s+biometrics?\s+(?:needed|required)\b/i.test(text) ||
    /\bnot\s+(?:in\s+)?scope\b/i.test(text) ||
    /\bwill\s+not\s+drive\b/i.test(text)
  ) {
    return true;
  }

  if (
    /\b(?:i\s+)?(?:have\s+)?booked\b/i.test(text) ||
    /\bappointment\s+(?:is|on|at)\b/i.test(text) ||
    /\b(?:flying|flight)\s+on\b/i.test(text) ||
    /\bbooking\s+(?:ref|reference|code)\b/i.test(text) ||
    /\bconfirmation\s+(?:number|code|ref)\b/i.test(text)
  ) {
    return true;
  }

  // Completion-style proofs (settle / career / student / wealth).
  if (
    /\b(?:i\s+)?(?:have\s+)?(?:registered|opened|uploaded|applied|joined|started|completed|confirmed|signed|compared|checked|reviewed|drafted|logged)\b/i.test(
      text
    ) ||
    /\b(?:done|finished|submitted)\b/i.test(text) ||
    /\bchecklist\b/i.test(text) ||
    /\bin\s+draft\b/i.test(text) ||
    /\bwait[- ]?list\b/i.test(text) ||
    /\bpractice\s+(?:is|name)\b/i.test(text) ||
    /\bUK\s+(?:number|SIM)\b/i.test(text) ||
    /\bterm[- ]?time\b/i.test(text) ||
    /\bholiday\s+hours?\b/i.test(text)
  ) {
    return true;
  }

  // Date-like reply after instruct (e.g. "15 December 2026 at 10am")
  if (
    /\b\d{1,2}[\/\-]\d{1,2}([\/\-]\d{2,4})?\b/.test(text) ||
    /\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\s+\d{1,2}/i.test(
      text
    )
  ) {
    return true;
  }

  return false;
}

/**
 * Force stageComplete false when act gate not satisfied.
 * @param {{ stageComplete?: boolean, extract?: object|null }} agent
 * @param {{ taskId?: string|null, milestones?: object|null }} opts
 * @returns {{ stageComplete: boolean, gated: boolean }}
 */
function applyJourneyActCompletionGate(agent, opts = {}) {
  const contract = journeyActContractFor(opts.taskId);
  if (!contract) {
    return {
      stageComplete: Boolean(agent?.stageComplete),
      gated: false,
    };
  }
  const milestones =
    opts.milestones && typeof opts.milestones === "object"
      ? opts.milestones
      : {};
  const extractMs =
    agent?.extract &&
    typeof agent.extract === "object" &&
    agent.extract.relocationMilestones &&
    typeof agent.extract.relocationMilestones === "object"
      ? agent.extract.relocationMilestones
      : {};
  const fromUser = milestones[contract.milestoneKey];
  const fromExtract = extractMs[contract.milestoneKey];
  const status =
    (fromExtract && fromExtract.status) ||
    (fromUser && fromUser.status) ||
    "";
  if (journeyActMilestoneSatisfied(status)) {
    return {
      stageComplete: Boolean(agent?.stageComplete),
      gated: false,
    };
  }
  return { stageComplete: false, gated: true };
}

module.exports = {
  JOURNEY_ACT_CONTRACTS,
  ACT_MILESTONE_KEYS,
  journeyActContractFor,
  journeyActMilestoneSatisfied,
  memberStatedActBooking,
  applyJourneyActCompletionGate,
};
