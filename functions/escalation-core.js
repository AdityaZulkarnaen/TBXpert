// Inti logika eskalasi obat — SATU sumber kebenaran yang dipakai dua entry point:
//   - index.js          : pembungkus Cloud Functions (onSchedule) — butuh Blaze.
//   - escalate-cli.js    : skrip biasa untuk GitHub Actions — jalan di plan Spark.
//
// Modul ini sengaja TIDAK memanggil admin.initializeApp() dan TIDAK bergantung
// pada firebase-functions. Firestore (`db`) dan logger di-inject dari pemanggil.
const admin = require('firebase-admin');
const nodemailer = require('nodemailer');

const SENT_STATUS = 'sent';
const PENDING_STATUS = 'pending';
const SENDING_STATUS = 'sending';
const FAILED_STATUS = 'failed';
const SKIPPED_NO_PIC_STATUS = 'skipped_no_pic';
const LOCK_TIMEOUT_MS = 15 * 60 * 1000;

// =============================================================================
//  ESCALATION DELAY  ◀── UBAH NILAI DI SINI UNTUK MENGGANTI JEDA ESKALASI
// -----------------------------------------------------------------------------
//  Email eskalasi dikirim ke PIC HANYA jika pasien belum menandai dosis sebagai
//  "done" setelah jeda ini terlewati, dihitung sejak jam reminder (dueAt).
//
//  Contoh:
//    2 jam   ->  2 * 60 * 60 * 1000
//    1 jam   ->  1 * 60 * 60 * 1000
//    30 menit -> 30 * 60 * 1000
// =============================================================================
const ESCALATION_DELAY_MS = 2 * 60 * 60 * 1000; // 2 jam

// Hanya dosis 24 jam terakhir: tanpa batas bawah, 200 dosis tertua memenuhi
// limit query dan dosis baru tidak pernah diperiksa.
const ESCALATION_WINDOW_MS = 24 * 60 * 60 * 1000;
const MAX_EMAIL_ATTEMPTS = 5;

// Label durasi manusiawi ("2 hours" / "30 minutes") supaya teks email otomatis
// ikut berubah saat ESCALATION_DELAY_MS diubah.
function formatDelayLabel(ms) {
  const totalMinutes = Math.round(ms / 60000);
  if (totalMinutes % 60 === 0) {
    const hours = totalMinutes / 60;
    return `${hours} hour${hours > 1 ? 's' : ''}`;
  }
  return `${totalMinutes} minutes`;
}
const ESCALATION_DELAY_LABEL = formatDelayLabel(ESCALATION_DELAY_MS);

// Reminder dianggap "terlewat" jika dueAt <= sekarang - ESCALATION_DELAY_MS.
function escalationThreshold(now = new Date()) {
  return new Date(now.getTime() - ESCALATION_DELAY_MS);
}

function createTransporter() {
  const host = process.env.SMTP_HOST;
  const port = Number(process.env.SMTP_PORT || 587);
  const user = process.env.SMTP_USER;
  const pass = process.env.SMTP_PASS;

  if (!host || !user || !pass) {
    throw new Error('SMTP_HOST, SMTP_USER, and SMTP_PASS must be configured.');
  }

  return nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    auth: {
      user,
      pass,
    },
  });
}

function formatDateTime(date) {
  return new Intl.DateTimeFormat('id-ID', {
    dateStyle: 'full',
    timeStyle: 'short',
  }).format(date);
}

// `consumeLabel` adalah getter di sisi Dart dan tidak ikut tersimpan di
// Firestore, jadi diturunkan ulang di sini dari flag beforeMeal/afterMeal.
function consumeLabelFor(reminder) {
  const before = reminder.beforeMeal === true;
  const after = reminder.afterMeal === true;
  if (before && after) return 'Before or After meal';
  if (before) return 'Before meal';
  if (after) return 'After meal';
  return 'Anytime';
}

// Nama pasien/obat diisi pengguna; tanpa escape bisa menyisipkan HTML ke email PIC.
const escapeHtml = (value) =>
  String(value ?? '').replace(
    /[&<>"']/g,
    (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c],
  );

// Email eskalasi yang ditujukan ke PIC. Berbeda dari reminder biasa: nadanya
// adalah peringatan bahwa pasien belum menandai dosisnya setelah jeda eskalasi.
function buildEscalationEmail({ patientName, picLabel, reminder }) {
  const dueAt = reminder.dueAt?.toDate?.() || null;
  const formattedDueAt = dueAt ? formatDateTime(dueAt) : `${reminder.date} ${reminder.time}`;
  const consumeLabel = consumeLabelFor(reminder);
  const who = patientName || 'The patient';
  const subject = `⚠️ TBXpert alert: ${who} has not taken ${reminder.name}`;

  const text = [
    `Hello ${picLabel},`,
    '',
    `${who} has NOT marked the following TB medicine as taken, more than ${ESCALATION_DELAY_LABEL} after the scheduled time.`,
    `As the registered PIC, please check in with them and make sure the dose is taken.`,
    '',
    `Medicine: ${reminder.name}`,
    `Dose: ${reminder.dose} ${reminder.doseUnit}`,
    `Schedule: ${consumeLabel}`,
    `Scheduled time: ${formattedDueAt}`,
    '',
    `This alert was sent because the dose was still pending in TBXpert ${ESCALATION_DELAY_LABEL} after the reminder.`,
  ].join('\n');

  const html = `
    <div style="font-family:Arial,sans-serif;line-height:1.5;color:#0E2E36">
      <p>Hello ${escapeHtml(picLabel)},</p>
      <p style="padding:12px 16px;background:#FFF4E5;border-left:4px solid #F5A623;border-radius:4px">
        <strong>${escapeHtml(who)}</strong> has <strong>not</strong> marked the following TB medicine as taken,
        more than <strong>${ESCALATION_DELAY_LABEL}</strong> after the scheduled time.
      </p>
      <p>As the registered PIC, please check in with them and make sure the dose is taken.</p>
      <ul>
        <li><strong>Medicine:</strong> ${escapeHtml(reminder.name)}</li>
        <li><strong>Dose:</strong> ${escapeHtml(reminder.dose)} ${escapeHtml(reminder.doseUnit)}</li>
        <li><strong>Schedule:</strong> ${consumeLabel}</li>
        <li><strong>Scheduled time:</strong> ${escapeHtml(formattedDueAt)}</li>
      </ul>
      <p style="color:#5B6B70;font-size:13px">
        This alert was sent because the dose was still pending in TBXpert
        ${ESCALATION_DELAY_LABEL} after the reminder.
      </p>
    </div>
  `;

  return { subject, text, html };
}

async function loadUserContext(db, uid) {
  const snapshot = await db.collection('users').doc(uid).get();
  if (!snapshot.exists) return null;

  const data = snapshot.data() || {};
  return {
    uid,
    name: data.name || '',
    picEmail: (data.picEmail || '').trim(),
    picName: (data.picName || '').trim(),
  };
}

function isRecentlyLocked(lockedAt) {
  if (!lockedAt) return false;
  return Date.now() - lockedAt.getTime() < LOCK_TIMEOUT_MS;
}

// Klaim atomik supaya satu reminder tidak dikirimi email eskalasi dua kali,
// meski sweep berjalan bersamaan / saling tumpang tindih.
async function claimReminder(db, reminderRef) {
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reminderRef);
    if (!snapshot.exists) return null;

    const data = snapshot.data() || {};
    const dueAt = data.dueAt?.toDate?.();
    // Belum melewati jeda eskalasi -> jangan kirim apa pun dulu.
    if (!dueAt || dueAt > escalationThreshold()) return null;

    const status = data.status || PENDING_STATUS;
    const emailStatus = data.emailStatus || PENDING_STATUS;
    const lockedAt = data.emailLockedAt?.toDate?.() || null;

    // Pasien sudah menandai "done" -> tidak perlu eskalasi.
    if (status !== PENDING_STATUS) return null;
    // Sudah pernah dikirim / sudah diputuskan tidak ada PIC.
    if (emailStatus === SENT_STATUS || emailStatus === SKIPPED_NO_PIC_STATUS) return null;
    if (emailStatus === SENDING_STATUS && isRecentlyLocked(lockedAt)) return null;
    if ((data.emailAttemptCount || 0) >= MAX_EMAIL_ATTEMPTS) return null;

    transaction.update(reminderRef, {
      emailStatus: SENDING_STATUS,
      emailLockedAt: admin.firestore.FieldValue.serverTimestamp(),
      emailAttemptCount: admin.firestore.FieldValue.increment(1),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      id: snapshot.id,
      uid: reminderRef.parent.parent.id,
      ...data,
    };
  });
}

async function markReminderFailure(reminderRef, errorMessage) {
  await reminderRef.set(
    {
      emailStatus: FAILED_STATUS,
      emailLockedAt: admin.firestore.FieldValue.delete(),
      lastEmailError: String(errorMessage).slice(0, 500),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
}

async function markReminderSent(reminderRef) {
  await reminderRef.set(
    {
      emailStatus: SENT_STATUS,
      emailSentAt: admin.firestore.FieldValue.serverTimestamp(),
      emailLockedAt: admin.firestore.FieldValue.delete(),
      lastEmailError: admin.firestore.FieldValue.delete(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
}

// Tidak ada PIC tersimpan -> tidak ada tujuan eskalasi. Tandai sebagai terminal
// agar tidak dicoba berulang setiap sweep (menghemat read Firestore).
async function markReminderSkippedNoPic(reminderRef) {
  await reminderRef.set(
    {
      emailStatus: SKIPPED_NO_PIC_STATUS,
      emailLockedAt: admin.firestore.FieldValue.delete(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
}

async function sendEscalationEmail(transporter, reminder, userContext) {
  const picLabel = userContext.picName || 'PIC';

  await transporter.sendMail({
    from: process.env.MAIL_FROM || process.env.SMTP_USER,
    to: userContext.picEmail,
    ...buildEscalationEmail({
      patientName: userContext.name,
      picLabel,
      reminder,
    }),
  });
}

// Satu kali sweep: cari dosis yang sudah lewat jeda eskalasi & masih "pending",
// lalu kirim email peringatan ke PIC. `db` dan `logger` di-inject pemanggil.
async function runEscalationSweep({ db, logger = console }) {
  const now = new Date();
  const threshold = escalationThreshold(now);
  const reminderQuery = await db
    .collectionGroup('medicineReminders')
    .where('dueAt', '<=', admin.firestore.Timestamp.fromDate(threshold))
    .where(
      'dueAt',
      '>',
      admin.firestore.Timestamp.fromMillis(threshold.getTime() - ESCALATION_WINDOW_MS),
    )
    .orderBy('dueAt')
    .get();

  if (reminderQuery.empty) {
    logger.info('No overdue reminders to escalate.');
    return { sentCount: 0, skippedCount: 0, scannedCount: 0 };
  }

  // Transporter dibuat sekali per sweep dan dipakai ulang untuk semua email.
  const transporter = createTransporter();
  const userCache = new Map();
  let sentCount = 0;
  let skippedCount = 0;

  for (const doc of reminderQuery.docs) {
    // Lewati tanpa membuka transaksi bila jelas sudah selesai.
    const { status, emailStatus } = doc.data();
    if (status === 'done' || emailStatus === SENT_STATUS || emailStatus === SKIPPED_NO_PIC_STATUS) {
      skippedCount += 1;
      continue;
    }

    const claimed = await claimReminder(db, doc.ref);
    if (!claimed) {
      skippedCount += 1;
      continue;
    }

    const uid = doc.ref.parent.parent.id;
    let userContext = userCache.get(uid);
    if (!userContext) {
      userContext = await loadUserContext(db, uid);
      userCache.set(uid, userContext);
    }

    if (!userContext) {
      await markReminderFailure(doc.ref, 'User profile not found.');
      continue;
    }

    // Tidak ada PIC -> tidak ada yang bisa diberi eskalasi.
    if (!userContext.picEmail) {
      await markReminderSkippedNoPic(doc.ref);
      skippedCount += 1;
      continue;
    }

    try {
      await sendEscalationEmail(transporter, claimed, userContext);
      await markReminderSent(doc.ref);
      sentCount += 1;
    } catch (error) {
      logger.error('Failed to send escalation email', {
        uid,
        reminderId: doc.id,
        error: error.message,
      });
      await markReminderFailure(doc.ref, error.message);
    }
  }

  const summary = {
    sentCount,
    skippedCount,
    scannedCount: reminderQuery.size,
    escalationDelay: ESCALATION_DELAY_LABEL,
  };
  logger.info('Escalation sweep completed.', summary);
  return summary;
}

module.exports = {
  runEscalationSweep,
  buildEscalationEmail,
  ESCALATION_DELAY_MS,
  ESCALATION_DELAY_LABEL,
};
