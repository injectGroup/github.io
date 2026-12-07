# Finish Submit for Review (what’s left)

**Already done by agent (2026-12-05):**
- Build **1.0.0 (71)** uploaded · VALID · attached to the iOS version  
- Free price schedule set · worldwide availability set  
- Categories, privacy URL, age rating answers, content rights, review notes + demo account (`abdul@abdul.today`)  

**Blocked until you finish 3 ASC forms in Chrome** (API cannot publish these):

Open: [gudgide → Distribution / version](https://appstoreconnect.apple.com/apps/6835220815/distribution/ios/version/inflight)

---

## 1) App Privacy (nutrition labels)

1. Left sidebar → **App Privacy**  
2. Click **Get Started** / **Edit**  
3. Privacy Policy URL: `https://gudgide.web.app/privacy`  
4. Answer **Yes, we collect data** from users  
5. Add these types (align with Privacy Manifest + policy):

| Data type | Linked to identity? | Used for tracking? | Purposes |
| --- | --- | --- | --- |
| Email Address | Yes | No | App Functionality |
| Name | Yes | No | App Functionality |
| Phone Number | Yes | No | App Functionality |
| Precise Location | Yes | No | App Functionality |
| Photos | Yes | No | App Functionality |
| Other User Content (chat) | Yes | No | App Functionality |
| User ID | Yes | No | App Functionality |
| Device ID | Yes | No | App Functionality + Analytics |

6. Publish / Save until status is no longer “Missing”.

---

## 2) AI-generated content (compliance)

On the version page, Apple shows a compliance card about **AI-generated content**.

1. Open that questionnaire  
2. Answer **Yes** — the app uses generative AI (Vertex AI guide)  
3. Say content can be reported (Report this reply) and is not solely AI-generated for the whole app (community + tools too)  
4. Save

---

## 3) Encryption / security compliance (if shown)

1. Open the **encryption / security** compliance card on the version  
2. Standard HTTPS / Firebase only → **exempt** / not using non-exempt encryption (matches `ITSAppUsesNonExemptEncryption=false`)  
3. Save

---

## 4) Submit

1. Version page → **Add for Review** / **Submit for Review**  
2. Confirm contact phone `+442080405010` still correct  
3. Submit  

Optional before Submit: install TestFlight **71** and Sandbox-buy Plus once (Plan → Upgrade). App Review can also do Sandbox from the notes.

---

When the three forms are done, reply **privacy done** and the agent can retry the Submit API.  
