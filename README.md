# TBXpert

TBXpert is a Flutter app for TB screening, medication tracking, consultation, and account onboarding.

## Fitur utama

- Screening TB berbasis audio (endpoint TBC AI).
- Pengingat obat TB dengan status dose, streak, dan sinkronisasi Google Calendar.
- Eskalasi otomatis ke PIC lewat email bila pasien terlambat konfirmasi.
- Autentikasi Firebase dan Google Sign-In.
- Konsultasi edukatif berbasis Gemini (opsional via .env).
- Notifikasi lokal untuk pengingat obat.

## Teknologi

- Flutter (Dart)
- Firebase Auth, Firestore
- Google Sign-In, Google Calendar API
- Gemini API (Generative Language API)
- GitHub Actions / Firebase Cloud Functions untuk eskalasi email

## Prasyarat

1. Flutter SDK (cek `flutter doctor`)
2. Android Studio atau Xcode (sesuai target build)
3. Node.js LTS (untuk fungsi eskalasi)
4. Firebase CLI (opsional, jika ingin deploy rules/functions)

## Setup cepat

1. Install dependencies:

```bash
flutter pub get
```

2. Konfigurasi Firebase:

- File config sudah tersedia:
	- android/app/google-services.json
	- ios/Runner/GoogleService-Info.plist
	- lib/firebase_options.dart
- Jika memakai project Firebase sendiri, jalankan `flutterfire configure` lalu ganti file di atas.

3. Konfigurasi Gemini (opsional):

- Salin .env.example menjadi .env
- Isi GEMINI_API_KEY (opsional: GEMINI_MODEL)

4. Jalankan aplikasi:

```bash
flutter run
```

## Endpoint TBC AI (opsional)

App menerima endpoint TBC AI lewat `--dart-define`:

```bash
flutter run --dart-define=TBC_API_URL=http://10.0.2.2:7860/predict
```

Untuk Hugging Face Spaces:

```bash
flutter run --dart-define=TBC_API_URL=https://huggingface.co/spaces/DImmmaas/TBC_AI
```

## Menjalankan di platform lain

- Android: `flutter run -d android`
- iOS: `flutter run -d ios`
- Web: `flutter run -d chrome`

## Build rilis

- APK: `flutter build apk`
- App Bundle: `flutter build appbundle`
- iOS: `flutter build ios`
- Web: `flutter build web`

## Tests dan lint

- Unit test: `flutter test`
- Linting: `flutter analyze`

## Backend data model

User profile ada di Firestore `users/{uid}`. Rekomendasi struktur dokumen ada di
[FIRESTORE_SCHEMA.md](FIRESTORE_SCHEMA.md).

## Medication reminders

Reminder disimpan di `users/{uid}/medicineReminders/{reminderId}`. Setiap dosis
punya dokumen sendiri dengan `status` (`pending` atau `done`) sebagai sumber
status persisten, dan `doneAt` diisi saat dosis dikonfirmasi.

App juga mencoba menyalin reminder ke Google Calendar saat akun terhubung,
termasuk email pasien dan PIC bila tersedia.

## Eskalasi pengingat obat (email ke PIC)

Ada dua opsi:

1. GitHub Actions (gratis, tanpa Blaze)
2. Firebase Cloud Functions (perlu Blaze)

Panduan lengkap ada di [functions/README.md](functions/README.md), termasuk
env SMTP, Firestore index, dan langkah deploy.

## Testing lokal fungsi eskalasi

```bash
cd functions
npm install
npm run escalate
```

Gunakan functions/.env.example untuk menyiapkan environment lokal.

## Struktur folder (ringkas)

- lib/ : screens, services, models, widgets
- assets/ : images dan icon
- functions/ : eskalasi email via Node.js
- android/ios/web/ : konfigurasi platform
