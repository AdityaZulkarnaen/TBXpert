# Firestore Schema

Recommended user profile document: `users/{uid}`

```json
{
  "uid": "firebase-auth-uid",
  "name": "Patient name",
  "email": "user@example.com",
  "provider": "email|google",
  "picEmail": "caregiver@example.com",
  "createdAt": "server timestamp",
  "updatedAt": "server timestamp"
}
```

Notes:

- `picEmail` is optional and only written when the user links a caregiver.
- The onboarding role is client-only and is used only for routing after onboarding.
- Existing documents without `picEmail` remain valid.
- Keep access rules owner-scoped so the profile stays private to the authenticated user.
