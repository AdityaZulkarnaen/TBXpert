# TBXpert — Escalation to PIC

When a patient does not mark a TB medicine dose as **done** within the escalation
delay (default **2 hours**) after its reminder time, an alert email is sent to the
patient's **PIC** (Person In Charge). The patient is *not* emailed — they rely on
the on-device push notification.

The escalation logic lives in [`escalation-core.js`](./escalation-core.js) and is
shared by two entry points:

| Entry point | Runs on | Needs Blaze? |
| --- | --- | --- |
| `escalate-cli.js` | **GitHub Actions** (or any cron/host) | ❌ No — works on the free **Spark** plan |
| `index.js` | Firebase Cloud Functions (`onSchedule`) | ✅ Yes |

> Firebase requires the **Blaze** plan to *deploy* Cloud Functions. Firestore
> itself is fully usable on **Spark**, so we run the same code from GitHub Actions
> instead — no billing required.

---

## Recommended: GitHub Actions (free, no Blaze)

The workflow [`.github/workflows/escalate-reminders.yml`](../.github/workflows/escalate-reminders.yml)
runs the sweep every 5 minutes.

### 1. Create a Firebase service account key

Firebase Console → ⚙️ **Project settings** → **Service accounts** →
**Generate new private key**. This downloads a JSON file. **Do not commit it.**

### 2. Add GitHub repository secrets

Repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:

| Secret | Value |
| --- | --- |
| `FIREBASE_SERVICE_ACCOUNT` | The **entire contents** of the downloaded JSON, pasted as-is |
| `SMTP_HOST` | `smtp-relay.brevo.com` |
| `SMTP_PORT` | `587` |
| `SMTP_USER` | Your Brevo SMTP login (e.g. `xxxx@smtp-brevo.com`) |
| `SMTP_PASS` | Your Brevo **SMTP key** (not the account password) |
| `MAIL_FROM` | A sender verified in Brevo (optional; defaults to `SMTP_USER`) |

### 3. Push to the default branch

GitHub Actions cron only runs from the default branch. After pushing, open the
**Actions** tab and use **Run workflow** on “Escalate missed medicine doses” to
trigger a manual test run.

### 4. Create the Firestore index (one time)

The sweep uses a **collection group** query on `medicineReminders` ordered by
`dueAt`. The first run will fail with a `FAILED_PRECONDITION` error containing a
direct link — open it to create the index (collection group scope, field `dueAt`),
wait ~1 minute, then re-run.

### Notes on GitHub Actions scheduling

- Minimum cron interval is **5 minutes**.
- Scheduled runs can be delayed several minutes under load — fine for a 2-hour escalation.
- Scheduled workflows are **auto-disabled after 60 days with no new commits** to the repo.

---

## Changing the escalation delay

Single, clearly-marked constant near the top of
[`escalation-core.js`](./escalation-core.js):

```js
const ESCALATION_DELAY_MS = 2 * 60 * 60 * 1000; // 2 jam
```

Examples: `1 * 60 * 60 * 1000` (1 hour), `30 * 60 * 1000` (30 minutes). The email
wording updates automatically to match. Commit & push to apply.

---

## Behavior details

- A dose is escalated only when it is still `status = pending` **and** more than the
  delay has passed since `dueAt`.
- `emailStatus` tracks delivery: `pending` → `sending` → `sent` / `failed`.
- No PIC saved → reminder is marked `skipped_no_pic` so it is not retried every sweep.
- A claimed-but-failed send is retried on a later sweep (stale `sending` locks
  older than 15 minutes are reclaimed).

---

## Local testing

```bash
cd functions
npm install
# Provide env vars (e.g. via a local .env + `npm i dotenv`, or export them):
#   FIREBASE_SERVICE_ACCOUNT='{...}'  (or GOOGLE_APPLICATION_CREDENTIALS=path/to/key.json)
#   SMTP_HOST / SMTP_PORT / SMTP_USER / SMTP_PASS / MAIL_FROM
npm run escalate
```

---

## Alternative: Cloud Functions (only if you later upgrade to Blaze)

```bash
cd functions
npm install
firebase deploy --only functions
```

Set the SMTP env vars on the function (Blaze free tier covers the scheduled runs).
