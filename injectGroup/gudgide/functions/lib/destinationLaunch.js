/**
 * Destination-country soft gate + launch campaigns.
 * Why: product availability is gated on destinationCountry (GB + NG live). Members
 * and pre-reg waitlist emails get in-app/email when admin launches a country.
 */

const { createHash } = require("crypto");
const { FieldValue } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const { createUserNotification } = require("./notifications");
const { buildCountryLaunchEmail } = require("./brandedEmail");

const CONFIG_DOC = "launchedDestinations";
const INTEREST_COL = "destinationLaunchInterest";
const CAMPAIGN_COL = "countryLaunchCampaigns";
const DEFAULT_LAUNCHED = ["GB", "NG"];
const FANOUT_MEMBER_LIMIT = 500;
const FANOUT_WAITLIST_LIMIT = 500;
const ISO_RE = /^[A-Z]{2}$/;

function normalizeEmail(email) {
  return String(email || "")
    .trim()
    .toLowerCase();
}

function normalizeCountry(code) {
  return String(code || "")
    .trim()
    .toUpperCase();
}

function assertIso(code) {
  const c = normalizeCountry(code);
  if (!ISO_RE.test(c)) {
    throw new HttpsError("invalid-argument", "destinationCountry must be ISO alpha-2");
  }
  return c;
}

function interestDocId(email, country) {
  const key = `${normalizeEmail(email)}__${normalizeCountry(country)}`;
  const hash = createHash("sha256").update(key).digest("hex").slice(0, 32);
  return `di_${hash}`;
}

function memberDeliveryId(uid) {
  return `member_${String(uid || "").trim()}`;
}

function waitlistDeliveryId(interestId) {
  return `waitlist_${String(interestId || "").trim()}`.slice(0, 80);
}

async function loadRoles(db, uid) {
  const snap = await db.collection("users").doc(uid).get();
  return { roles: snap.data()?.roles || [], data: snap.data() || {} };
}

/**
 * Customers privilege or superAdmin may launch destinations.
 */
async function requireCustomersAdmin(db, uid) {
  const { roles, data } = await loadRoles(db, uid);
  if (roles.includes("superAdmin")) return;
  const isStaff =
    roles.includes("staff") || data.isStaff === true;
  if (!isStaff) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const privs = Array.isArray(data.adminPrivileges)
    ? data.adminPrivileges
    : null;
  // Why: unset privileges inherit staffDefaults which include customers.
  if (privs == null || privs.includes("customers")) return;
  throw new HttpsError("permission-denied", "Customers privilege required");
}

/**
 * Read launched destination codes; seed GB+NG when missing.
 * Merges DEFAULT_LAUNCHED into existing docs so production picks up NG
 * without wiping any extra admin-launched codes.
 */
async function getLaunchedDestinations(db, { ensureSeed = true } = {}) {
  const ref = db.collection("config").doc(CONFIG_DOC);
  const snap = await ref.get();
  if (!snap.exists) {
    if (ensureSeed) {
      await ref.set(
        {
          codes: DEFAULT_LAUNCHED,
          updatedAt: FieldValue.serverTimestamp(),
          seeded: true,
          schemaVersion: 1,
        },
        { merge: true }
      );
    }
    return { codes: [...DEFAULT_LAUNCHED] };
  }
  const raw = snap.data()?.codes;
  const existing = Array.isArray(raw)
    ? raw
        .map((c) => normalizeCountry(c))
        .filter((c) => ISO_RE.test(c))
    : [];
  const codes = [
    ...new Set([...DEFAULT_LAUNCHED, ...existing]),
  ];
  if (!codes.length) codes.push("GB", "NG");
  const missingDefaults = DEFAULT_LAUNCHED.some((c) => !existing.includes(c));
  if (ensureSeed && missingDefaults) {
    await ref.set(
      {
        codes,
        updatedAt: FieldValue.serverTimestamp(),
        seeded: true,
        schemaVersion: 1,
      },
      { merge: true }
    );
  }
  return { codes };
}

function isDestinationLaunched(codes, country) {
  const c = normalizeCountry(country);
  return ISO_RE.test(c) && codes.includes(c);
}

/**
 * Upsert waitlist interest for email + destination.
 */
async function optInDestinationLaunch(
  db,
  { email, destinationCountry, source, uid }
) {
  const normalized = normalizeEmail(email);
  if (!normalized || !normalized.includes("@") || normalized.length > 254) {
    throw new HttpsError("invalid-argument", "Valid email required");
  }
  const country = assertIso(destinationCountry);
  const src = ["onboarding", "home", "settings"].includes(String(source || ""))
    ? String(source)
    : "onboarding";
  const id = interestDocId(normalized, country);
  const ref = db.collection(INTEREST_COL).doc(id);
  const existing = await ref.get();
  const patch = {
    email: normalized,
    destinationCountry: country,
    source: src,
    updatedAt: FieldValue.serverTimestamp(),
    schemaVersion: 1,
  };
  if (uid) patch.uid = String(uid).trim();
  if (!existing.exists) {
    patch.createdAt = FieldValue.serverTimestamp();
    patch.notifiedCampaignIds = [];
  }
  await ref.set(patch, { merge: true });
  return { ok: true, id, destinationCountry: country, email: normalized };
}

/**
 * When a member verifies/registers, stamp interest rows as joined.
 */
async function linkInterestOnJoin(db, { email, uid }) {
  const normalized = normalizeEmail(email);
  const userId = String(uid || "").trim();
  if (!normalized || !userId) return { linked: 0 };

  const snap = await db
    .collection(INTEREST_COL)
    .where("email", "==", normalized)
    .limit(40)
    .get();

  let linked = 0;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    if (data.joinedUid) continue;
    await doc.ref.set(
      {
        joinedUid: userId,
        joinedAt: FieldValue.serverTimestamp(),
        uid: userId,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    linked += 1;

    const campaignIds = Array.isArray(data.notifiedCampaignIds)
      ? data.notifiedCampaignIds
      : [];
    for (const campaignId of campaignIds) {
      const deliveryRef = db
        .collection(CAMPAIGN_COL)
        .doc(String(campaignId))
        .collection("deliveries")
        .doc(waitlistDeliveryId(doc.id));
      const deliverySnap = await deliveryRef.get();
      if (deliverySnap.exists) {
        await deliveryRef.set(
          {
            joinedAt: FieldValue.serverTimestamp(),
            joinedUid: userId,
          },
          { merge: true }
        );
      }
    }
  }
  return { linked };
}

/**
 * Mirror in-app readAt onto campaign delivery seenAt for country_launch rows.
 */
async function mirrorCountryLaunchSeen(db, uid, notificationDocs) {
  const userId = String(uid || "").trim();
  if (!userId || !Array.isArray(notificationDocs) || !notificationDocs.length) {
    return { mirrored: 0 };
  }
  let mirrored = 0;
  for (const snap of notificationDocs) {
    const data = snap.data() || {};
    if (data.type !== "country_launch") continue;
    const campaignId = String(data.sourceId || "").trim();
    if (!campaignId) continue;
    const deliveryRef = db
      .collection(CAMPAIGN_COL)
      .doc(campaignId)
      .collection("deliveries")
      .doc(memberDeliveryId(userId));
    const deliverySnap = await deliveryRef.get();
    if (!deliverySnap.exists) continue;
    if (deliverySnap.data()?.seenAt) continue;
    await deliveryRef.set(
      { seenAt: FieldValue.serverTimestamp(), inAppStatus: "seen" },
      { merge: true }
    );
    mirrored += 1;
  }
  return { mirrored };
}

async function deliverToMember(db, {
  campaignId,
  country,
  title,
  body,
  userDoc,
  sendMailFn,
}) {
  const uid = userDoc.id;
  const data = userDoc.data() || {};
  const email = normalizeEmail(data.email);
  const deliveryRef = db
    .collection(CAMPAIGN_COL)
    .doc(campaignId)
    .collection("deliveries")
    .doc(memberDeliveryId(uid));

  let inAppStatus = "skipped";
  const notif = await createUserNotification(db, {
    uid,
    type: "country_launch",
    title,
    body,
    deepLink: "settings.guide",
    sourceId: campaignId,
  });
  if (notif.ok && !notif.skipped) inAppStatus = "sent";
  else if (notif.skipped === "notifications_disabled") inAppStatus = "disabled";
  else if (notif.skipped === "duplicate") inAppStatus = "duplicate";
  else if (!notif.ok) inAppStatus = "failed";

  let emailStatus = "skipped";
  if (email && data.emailNotificationsEnabled !== false && typeof sendMailFn === "function") {
    try {
      const mail = buildCountryLaunchEmail({
        email,
        destinationCountry: country,
        title,
        body,
      });
      const sent = await sendMailFn({ to: email, mail });
      emailStatus = sent ? "sent" : "failed";
    } catch (err) {
      emailStatus = "failed";
      console.error(
        "country_launch_email_failed",
        JSON.stringify({ uid, message: err?.message || String(err) })
      );
    }
  } else if (email && data.emailNotificationsEnabled === false) {
    emailStatus = "disabled";
  } else if (!email) {
    emailStatus = "no_email";
  }

  await deliveryRef.set(
    {
      kind: "member",
      uid,
      email: email || null,
      destinationCountry: country,
      inAppStatus,
      emailStatus,
      sentAt: FieldValue.serverTimestamp(),
      schemaVersion: 1,
    },
    { merge: true }
  );

  return { inAppStatus, emailStatus };
}

async function deliverToWaitlist(db, {
  campaignId,
  country,
  title,
  body,
  interestDoc,
  sendMailFn,
}) {
  const data = interestDoc.data() || {};
  const email = normalizeEmail(data.email);
  const deliveryRef = db
    .collection(CAMPAIGN_COL)
    .doc(campaignId)
    .collection("deliveries")
    .doc(waitlistDeliveryId(interestDoc.id));

  let emailStatus = "skipped";
  if (email && typeof sendMailFn === "function") {
    try {
      const mail = buildCountryLaunchEmail({
        email,
        destinationCountry: country,
        title,
        body,
        waitlist: true,
      });
      const sent = await sendMailFn({ to: email, mail });
      emailStatus = sent ? "sent" : "failed";
    } catch (err) {
      emailStatus = "failed";
      console.error(
        "country_launch_waitlist_email_failed",
        JSON.stringify({
          interestId: interestDoc.id,
          message: err?.message || String(err),
        })
      );
    }
  } else if (!email) {
    emailStatus = "no_email";
  }

  await deliveryRef.set(
    {
      kind: "waitlist",
      interestId: interestDoc.id,
      email: email || null,
      uid: data.uid || null,
      destinationCountry: country,
      inAppStatus: "n/a",
      emailStatus,
      sentAt: FieldValue.serverTimestamp(),
      joinedAt: data.joinedAt || null,
      joinedUid: data.joinedUid || null,
      schemaVersion: 1,
    },
    { merge: true }
  );

  const notified = Array.isArray(data.notifiedCampaignIds)
    ? data.notifiedCampaignIds
    : [];
  if (!notified.includes(campaignId)) {
    await interestDoc.ref.set(
      {
        notifiedCampaignIds: FieldValue.arrayUnion(campaignId),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  return { emailStatus };
}

/**
 * Add destination to launched list, create campaign, fan out notifications.
 */
async function adminLaunchDestination(
  db,
  actorUid,
  { destinationCountry, title, body, sendMailFn }
) {
  await requireCustomersAdmin(db, actorUid);
  const country = assertIso(destinationCountry);
  const launchTitle = String(title || `gudgide is live for ${country}`)
    .trim()
    .slice(0, 200);
  const launchBody = String(
    body ||
      `Good news — we have launched our services for destination ${country}. Open gudgide to continue your journey.`
  )
    .trim()
    .slice(0, 1000);

  const { codes } = await getLaunchedDestinations(db);
  if (!codes.includes(country)) {
    codes.push(country);
    codes.sort();
  }
  await db
    .collection("config")
    .doc(CONFIG_DOC)
    .set(
      {
        codes,
        updatedAt: FieldValue.serverTimestamp(),
        updatedBy: actorUid,
        schemaVersion: 1,
      },
      { merge: true }
    );

  const campaignRef = db.collection(CAMPAIGN_COL).doc();
  const campaignId = campaignRef.id;
  await campaignRef.set({
    destinationCountry: country,
    title: launchTitle,
    body: launchBody,
    createdAt: FieldValue.serverTimestamp(),
    createdBy: actorUid,
    status: "sending",
    schemaVersion: 1,
  });

  const membersSnap = await db
    .collection("users")
    .where("destinationCountry", "==", country)
    .limit(FANOUT_MEMBER_LIMIT)
    .get();

  let membersTargeted = 0;
  let inAppSent = 0;
  let emailsSent = 0;
  for (const userDoc of membersSnap.docs) {
    membersTargeted += 1;
    const result = await deliverToMember(db, {
      campaignId,
      country,
      title: launchTitle,
      body: launchBody,
      userDoc,
      sendMailFn,
    });
    if (result.inAppStatus === "sent") inAppSent += 1;
    if (result.emailStatus === "sent") emailsSent += 1;
  }

  const interestSnap = await db
    .collection(INTEREST_COL)
    .where("destinationCountry", "==", country)
    .limit(FANOUT_WAITLIST_LIMIT)
    .get();

  let waitlistTargeted = 0;
  let waitlistEmailed = 0;
  let waitlistAlreadyJoined = 0;
  for (const interestDoc of interestSnap.docs) {
    const data = interestDoc.data() || {};
    // Why: still email waitlist who already joined so they get the launch note
    // if they opted in before register; track joined separately.
    waitlistTargeted += 1;
    if (data.joinedUid) waitlistAlreadyJoined += 1;
    const result = await deliverToWaitlist(db, {
      campaignId,
      country,
      title: launchTitle,
      body: launchBody,
      interestDoc,
      sendMailFn,
    });
    if (result.emailStatus === "sent") waitlistEmailed += 1;
  }

  const summary = {
    membersTargeted,
    inAppSent,
    emailsSent,
    waitlistTargeted,
    waitlistEmailed,
    waitlistAlreadyJoined,
  };

  await campaignRef.set(
    {
      status: "sent",
      summary,
      completedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return { ok: true, campaignId, destinationCountry: country, codes, summary };
}

/**
 * Aggregate delivery stats for a campaign (or latest for a country).
 */
async function adminGetCountryLaunchStats(db, actorUid, { campaignId, destinationCountry }) {
  await requireCustomersAdmin(db, actorUid);

  let campaignRef = null;
  if (campaignId) {
    campaignRef = db.collection(CAMPAIGN_COL).doc(String(campaignId).trim());
  } else if (destinationCountry) {
    const country = assertIso(destinationCountry);
    // Why: avoid composite index — fetch a small page and pick newest in memory.
    const snap = await db
      .collection(CAMPAIGN_COL)
      .where("destinationCountry", "==", country)
      .limit(40)
      .get();
    if (snap.empty) {
      return { ok: true, campaign: null, stats: null };
    }
    const sorted = [...snap.docs].sort((a, b) => {
      const am = a.data()?.createdAt?.toMillis?.() || 0;
      const bm = b.data()?.createdAt?.toMillis?.() || 0;
      return bm - am;
    });
    campaignRef = sorted[0].ref;
  } else {
    throw new HttpsError(
      "invalid-argument",
      "campaignId or destinationCountry required"
    );
  }

  const campaignSnap = await campaignRef.get();
  if (!campaignSnap.exists) {
    throw new HttpsError("not-found", "Campaign not found");
  }
  const campaign = { id: campaignSnap.id, ...campaignSnap.data() };

  const deliveries = await campaignRef.collection("deliveries").limit(2000).get();
  const stats = {
    total: deliveries.size,
    members: 0,
    waitlist: 0,
    inAppSent: 0,
    inAppSeen: 0,
    inAppUnseen: 0,
    emailSent: 0,
    emailFailed: 0,
    waitlistJoined: 0,
  };

  for (const doc of deliveries.docs) {
    const d = doc.data() || {};
    if (d.kind === "member") {
      stats.members += 1;
      if (d.inAppStatus === "sent" || d.inAppStatus === "seen" || d.inAppStatus === "duplicate") {
        stats.inAppSent += 1;
      }
      if (d.seenAt || d.inAppStatus === "seen") stats.inAppSeen += 1;
      else if (d.inAppStatus === "sent" || d.inAppStatus === "duplicate") {
        stats.inAppUnseen += 1;
      }
    } else if (d.kind === "waitlist") {
      stats.waitlist += 1;
      if (d.joinedAt || d.joinedUid) stats.waitlistJoined += 1;
    }
    if (d.emailStatus === "sent") stats.emailSent += 1;
    if (d.emailStatus === "failed") stats.emailFailed += 1;
  }

  return { ok: true, campaign, stats };
}

async function listCountryLaunchCampaigns(db, actorUid, { limit = 20 } = {}) {
  await requireCustomersAdmin(db, actorUid);
  const snap = await db
    .collection(CAMPAIGN_COL)
    .orderBy("createdAt", "desc")
    .limit(Math.min(50, Math.max(1, Number(limit) || 20)))
    .get();
  return {
    ok: true,
    campaigns: snap.docs.map((d) => ({ id: d.id, ...d.data() })),
  };
}

module.exports = {
  CONFIG_DOC,
  INTEREST_COL,
  CAMPAIGN_COL,
  DEFAULT_LAUNCHED,
  normalizeEmail,
  normalizeCountry,
  interestDocId,
  isDestinationLaunched,
  getLaunchedDestinations,
  optInDestinationLaunch,
  linkInterestOnJoin,
  mirrorCountryLaunchSeen,
  adminLaunchDestination,
  adminGetCountryLaunchStats,
  listCountryLaunchCampaigns,
  requireCustomersAdmin,
};
