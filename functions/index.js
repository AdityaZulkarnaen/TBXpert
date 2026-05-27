// Cloud Functions entry point (membutuhkan Firebase Blaze untuk di-deploy).
// Logikanya ada di escalation-core.js dan dipakai bersama oleh escalate-cli.js
// (jalur GitHub Actions / Spark). Lihat README.md.
const admin = require('firebase-admin');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { logger } = require('firebase-functions');
const { runEscalationSweep } = require('./escalation-core');

if (!admin.apps.length) {
  admin.initializeApp();
}
const db = admin.firestore();

// Sweep berkala. (Nama export sengaja dipertahankan agar `firebase deploy`
// menimpa fungsi lama di tempat, bukan membuat fungsi baru yang terlantar.)
exports.sendDueMedicineReminders = onSchedule('every 5 minutes', () =>
  runEscalationSweep({ db, logger }),
);
