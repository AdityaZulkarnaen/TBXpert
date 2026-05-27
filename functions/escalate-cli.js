// Entry point untuk GitHub Actions (atau cron/host lain) — tidak butuh Blaze.
// Menjalankan SATU kali sweep eskalasi lalu keluar.
//
// Kredensial diambil dari environment variable:
//   FIREBASE_SERVICE_ACCOUNT  -> isi JSON service account (satu baris).
//   SMTP_HOST / SMTP_PORT / SMTP_USER / SMTP_PASS / MAIL_FROM (opsional).
//
// Untuk uji coba lokal, env bisa diisi via file .env (butuh paket `dotenv`).
try {
  require('dotenv').config();
} catch (_) {
  // dotenv opsional; di GitHub Actions env disuntikkan langsung.
}

const admin = require('firebase-admin');
const { runEscalationSweep } = require('./escalation-core');

function initAdmin() {
  if (admin.apps.length) return;

  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (raw && raw.trim()) {
    let serviceAccount;
    try {
      serviceAccount = JSON.parse(raw);
    } catch (error) {
      throw new Error(
        'FIREBASE_SERVICE_ACCOUNT is not valid JSON. Paste the whole service account key as one secret.',
      );
    }
    admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
    return;
  }

  // Fallback: pakai GOOGLE_APPLICATION_CREDENTIALS (path ke file kunci).
  admin.initializeApp();
}

async function main() {
  initAdmin();
  const db = admin.firestore();
  await runEscalationSweep({ db, logger: console });
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error('Escalation sweep failed:', error);
    process.exit(1);
  });
