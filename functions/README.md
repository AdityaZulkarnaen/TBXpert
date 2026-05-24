# TBXpert Cloud Functions

This folder contains the scheduled Cloud Function that sends medication reminder emails to the patient and PIC.

## Required environment variables

- `SMTP_HOST`
- `SMTP_PORT`
- `SMTP_USER`
- `SMTP_PASS`
- `MAIL_FROM` (optional, defaults to `SMTP_USER`)

## Deployment

Install dependencies and deploy from this folder or the repo root:

```bash
cd functions
npm install
firebase deploy --only functions
```

## Behavior

- Runs every 5 minutes.
- Reads due reminders from `users/{uid}/medicineReminders/{reminderId}`.
- Sends email to the patient email and PIC email from `users/{uid}`.
- Marks reminders as `emailStatus = sent` after success.
- Retries reminders that are still pending or that were left in a stale sending state.
