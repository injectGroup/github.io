# App Store Connect — do this in order (gudgide)

You are filling **website forms on Apple’s site**. The code side is already done.  
Open this on your phone or a second screen and tick each box as you finish.

**Start here:**  
[https://appstoreconnect.apple.com/apps](https://appstoreconnect.apple.com/apps)  
→ click the **gudgide** app (`com.gudgide.gudgide`).

---

## Step 1 — Categories (Lifestyle + Education)

1. In the left sidebar, click **App Information** (under General).
2. Find **Category**.
3. **Primary Category** → choose **Lifestyle**.
4. **Secondary Category** → choose **Education**.
5. Click **Save** (top right).

Done when: Lifestyle + Education show as saved (no yellow “unsaved” warning).

---

## Step 2 — Privacy Policy URL

Still on **App Information** (or **App Privacy**, depending on ASC layout):

1. Find **Privacy Policy URL**.
2. Paste exactly:

```
https://gudgide.web.app/privacy
```

3. Click **Save**.

Optional but good: if you see a field for **Terms of Use (EULA)** or license agreement URL, paste:

```
https://gudgide.web.app/terms
```

Done when: opening that privacy link in a new tab shows the gudgide Privacy Policy page.

---

## Step 3 — Age Rating

1. Left sidebar → **App Information** (or **Age Ratings** if it has its own row).
2. Click **Set Up Age Rating** / **Edit** (wording varies).
3. Answer the questionnaire honestly for **this** app:

| Question topic | Answer like this |
| --- | --- |
| Unrestricted web access | **No** |
| Gambling | **No** |
| Contests | **No** |
| User-generated content (chat) | **Yes** (community chat) |
| Location sharing / location features | **Yes** (optional location for Discover) |
| Violence / horror / guns / drugs / mature themes | **No** unless a question is clearly about something you have |
| Messaging with strangers / social networking | **Yes** (community lounge) |

4. Finish the questionnaire → **Save**.

Apple will show a computed rating (often **17+** when UGC chat is Yes). That is fine — our product is 18+ in the app.

Done when: Age Rating shows a completed rating (not “Not Set”).

---

## Step 4 — Content Rights

1. Still under **App Information** (scroll).
2. Find **Content Rights** (or “Does this app contain, show, or access third-party content?”).
3. Choose the option that fits:
   - If your Discover listings / copy are yours or you have rights to show them → **Yes, it contains third-party content, and I have the necessary rights**  
     **or**
   - If Apple only offers “Does not contain third-party content” and that is accurate for your assets → choose that.
4. **Save**.

Done when: Content Rights is no longer blank / “Required”.

---

## Step 5 — Paste updated App Review Notes

1. Left sidebar → **Distribution** (or **iOS App**) → open version **1.0** (or your current version page).
2. Scroll to **App Review Information**.
3. **Sign-in required:** **check** this box (demo account is provided).
4. **User name:** `abdul@abdul.today`  
   **Password:** `#Password12345`
5. Contact should already be: name + `team@gudgide.com`.
6. In **Notes**, **replace** the old text with this entire block (copy all of it):

```
DEMO ACCOUNT (sign-in required — please test with this account; do not skip): Username abdul@abdul.today / Password #Password12345. Open app → email → password. If VPN/Private Relay is flagged, tap Continue for App Store review. Unlock Community Lounge (report/block): Profile → UK/NG details → test phone, address, any ID number (e.g. ASC-REVIEW-0001) + any photo (no government DB check). AI guide asks permission before replies. Plan: Free by default (Plus is not gifted); Plus is auto-renewable IAP com.gudgide.gudgide.plus.monthly — Sandbox Apple ID, Upgrade → tick cooling-off in the sheet → Continue to App Store; Privacy Policy, Terms of Use, Restore purchases, and Manage subscription are on Plan. Discover Near Me + OISC after identity 100%. Human paid advisers are not in this build.
```

7. Click **Save**.

Done when: Sign-in required is checked, the demo username/password fields are filled, and Notes contain `abdul@abdul.today`.

---

## Step 6 — Confirm the review contact phone works

Apple may **call or SMS** the phone on the App Review Information form.

1. On the same **App Review Information** section, look at **Phone**.
2. If it still shows `+447911123456`, that is almost certainly a **placeholder / drama number** — **change it** to a real UK mobile you answer (your number or someone on the team who will pick up during review).
3. Format like: `+44` then your number without the leading 0  
   Example shape only: `+4479XXXXXXXX`
4. **Save**.
5. Send yourself a test WhatsApp/SMS to that number now so you know it rings.

Done when: the number on screen is yours (or a team phone you control), and it rings when tested.

---

## Step 7 — After ASC forms (not this Chrome session)

These are separate from the forms above:

1. Upload / attach a **new TestFlight build** that includes the Plus-for-all-off code.
2. On a device: Sandbox Apple ID → Plan → tick box → **Upgrade** once.
3. Only then tap **Add for Review** / **Submit for Review**.

---

## Quick “am I finished?” checklist

- [x] Categories = Lifestyle + Education *(ASC API 2026-12-05)*  
- [x] Privacy URL = `https://gudgide.web.app/privacy` *(ASC API)*  
- [x] Age Rating declaration filled *(ASC API — glance in UI before Submit)*  
- [x] Content Rights = uses third-party content with rights *(ASC API)*  
- [x] Review Notes include “Plus is not gifted” *(ASC API)*  
- [x] Demo account required + `abdul@abdul.today` / `#Password12345` *(ASC API)*  

- [ ] Phone `+442080405010` — call/text it once so you know Apple can reach you  
- [ ] New build on TestFlight + Sandbox purchase smoke (before Submit)  
 
