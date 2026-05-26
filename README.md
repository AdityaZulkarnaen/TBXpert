# TBXpert

TBXpert is a Flutter app for TB screening, medication tracking, consultation, and account onboarding.

## Backend data model

The user profile lives in Firestore under `users/{uid}`. The recommended document shape is documented in [FIRESTORE_SCHEMA.md](FIRESTORE_SCHEMA.md).

Key points:

- The onboarding role (`cek` / `sudah`) is client-only and is used only for routing after onboarding.
- `picEmail` is the only onboarding field that should be persisted.
- Existing documents without `picEmail` remain valid.
- Updates to the user profile should be merge-safe so other fields are not overwritten.
- Keep access rules owner-scoped because `picEmail` is private user data.

## Medication reminders

Medication reminders are stored under `users/{uid}/medicineReminders/{reminderId}`. Each reminder occurrence has its own document, with `status` (`pending` or `done`) as the persisted source of truth and `doneAt` set when the dose is confirmed.

The app also tries to mirror saved reminders into Google Calendar when the account is connected, including the patient email and the PIC email when available.

## Cloud Functions

A scheduled Firebase Cloud Function sends reminder emails automatically using the data in Firestore. See [functions/README.md](functions/README.md) for the required SMTP environment variables and deployment steps.

## Run locally

```bash
flutter pub get
flutter run
```

To point the app at a custom TBC AI endpoint, pass it at run time:

```bash
flutter run --dart-define=TBC_API_URL=http://10.0.2.2:7860/predict
```

You can also pass the Hugging Face Space URL; it will be normalized to the
`hf.space` endpoint automatically:

```bash
flutter run --dart-define=TBC_API_URL=https://huggingface.co/spaces/DImmmaas/TBC_AI
```

## Tests

```bash
flutter test
```
