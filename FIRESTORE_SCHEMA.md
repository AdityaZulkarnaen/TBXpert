# Firestore Schema

Recommended user profile document: `users/{uid}`

```json
{
  "uid": "firebase-auth-uid",
  "name": "Patient name",
  "email": "user@example.com",
  "provider": "email|google",
  "picEmail": "caregiver@example.com",
  "medicationStreak": 5,
  "medicationStreakUpdatedAt": "server timestamp",
  "createdAt": "server timestamp",
  "updatedAt": "server timestamp"
}
```

Notes:

- `picEmail` is optional and only written when the user links a caregiver.
- `medicationStreak` stores the consecutive on-time medication days.
- `medicationStreakUpdatedAt` tracks the last streak sync time.
- The onboarding role is client-only and is used only for routing after onboarding.
- Existing documents without `picEmail` remain valid.
- Keep access rules owner-scoped so the profile stays private to the authenticated user.

Recommended reminder document: `users/{uid}/medicineReminders/{reminderId}`

```json
{
  "date": "Firestore Timestamp for the reminder day",
  "time": "08:00",
  "dueAt": "Firestore Timestamp for the exact reminder datetime",
  "name": "Paracetamol",
  "dose": "1",
  "doseUnit": "Tablet",
  "beforeMeal": false,
  "afterMeal": true,
  "status": "pending|done",
  "doneAt": "08:35",
  "emailStatus": "pending|sending|sent|failed",
  "emailAttemptCount": 1,
  "emailSentAt": "Firestore server timestamp",
  "emailLockedAt": "Firestore server timestamp",
  "lastEmailError": "optional error string"
}
```

Notes:

- One document represents one scheduled dose occurrence.
- `date` is stored as a Firestore timestamp normalized to the reminder day.
- `dueAt` is the exact reminder timestamp used by the Cloud Function scheduler.
- `status` is the persisted source of truth for done / belum.
- `doneAt` is optional and is set only after the user confirms the dose.
- `emailStatus` tracks automatic email delivery and lets the Cloud Function retry safely.
- The same owner-scoped access rule should apply to the reminder subcollection.
