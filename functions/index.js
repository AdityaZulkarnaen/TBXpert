const admin = require('firebase-admin');
const nodemailer = require('nodemailer');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { logger } = require('firebase-functions');

admin.initializeApp();

const db = admin.firestore();
const SENT_STATUS = 'sent';
const PENDING_STATUS = 'pending';
const SENDING_STATUS = 'sending';
const FAILED_STATUS = 'failed';
const LOCK_TIMEOUT_MS = 15 * 60 * 1000;
const DEFAULT_GRACE_MINUTES = 60;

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

function normalizeEmails(emails) {
  return [...new Set(emails.map((email) => (email || '').trim()).filter(Boolean))];
}

function consumeLabelId(reminder) {
  const before = Boolean(reminder.beforeMeal);
  const after = Boolean(reminder.afterMeal);

  if (before && after) return 'Sebelum atau sesudah makan';
  if (before) return 'Sebelum makan';
  if (after) return 'Sesudah makan';
  return 'Kapan saja';
}

function buildEmailMessage({ patientName, reminder, recipientName }) {
  const dueAt = reminder.dueAt?.toDate?.() || null;
  const formattedDueAt = dueAt ? formatDateTime(dueAt) : `${reminder.date} ${reminder.time}`;
  const timesPerDay = reminder.timesPerDay || 1;
  const frequencyLabel = `${timesPerDay} kali sehari`;
  const patientLabel = patientName ? `Pasien ${patientName}` : 'Pasien';
  const subject = `TBXpert: ${patientName || 'Pasien'} belum minum ${reminder.name}`;
  const text = [
    `Halo ${recipientName || 'PIC'},`,
    '',
    `${patientLabel} belum menandai obat berikut sebagai sudah diminum:`,
    `Nama obat: ${reminder.name}`,
    `Frekuensi: ${frequencyLabel}`,
    `Aturan minum: ${consumeLabelId(reminder)}`,
    `Jadwal: ${formattedDueAt}`,
    '',
    'Mohon bantu mengingatkan pasien untuk segera minum obat sesuai jadwal.',
    'Terima kasih,',
    'TBXpert',
  ].join('\n');

  const html = `
    <div style="font-family:Arial,sans-serif;line-height:1.6;color:#0E2E36">
      <p>Halo ${recipientName || 'PIC'},</p>
      <p>Pasien <strong>${patientName || '-'}</strong> belum menandai obat berikut sebagai sudah diminum:</p>
      <ul>
        <li><strong>Nama obat:</strong> ${reminder.name}</li>
        <li><strong>Frekuensi:</strong> ${frequencyLabel}</li>
        <li><strong>Aturan minum:</strong> ${consumeLabelId(reminder)}</li>
        <li><strong>Jadwal:</strong> ${formattedDueAt}</li>
      </ul>
      <p>Mohon bantu mengingatkan pasien untuk segera minum obat sesuai jadwal.</p>
      <p>Terima kasih,<br/>TBXpert</p>
    </div>
  `;

  return { subject, text, html };
}

async function loadUserContext(uid) {
  const snapshot = await db.collection('users').doc(uid).get();
  if (!snapshot.exists) return null;

  const data = snapshot.data() || {};
  return {
    uid,
    name: data.name || '',
    email: (data.email || '').trim(),
    picEmail: (data.picEmail || '').trim(),
    picName: (data.picName || '').trim(),
  };
}

function isRecentlyLocked(lockedAt) {
  if (!lockedAt) return false;
  return Date.now() - lockedAt.getTime() < LOCK_TIMEOUT_MS;
}

async function claimReminder(reminderRef, cutoffTime) {
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reminderRef);
    if (!snapshot.exists) return null;

    const data = snapshot.data() || {};
    const dueAt = data.dueAt?.toDate?.();
    if (!dueAt || dueAt > cutoffTime) return null;

    const status = data.status || PENDING_STATUS;
    const emailStatus = data.emailStatus || PENDING_STATUS;
    const lockedAt = data.emailLockedAt?.toDate?.() || null;

    if (status !== PENDING_STATUS) return null;
    if (emailStatus === SENT_STATUS) return null;
    if (emailStatus === SENDING_STATUS && isRecentlyLocked(lockedAt)) return null;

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

async function sendReminderEmails(reminder, userContext) {
  const transporter = createTransporter();
  const recipient = (userContext.picEmail || '').trim();
  if (!recipient) {
    throw new Error('No PIC email configured for this reminder.');
  }

  const message = buildEmailMessage({
    patientName: userContext.name,
    reminder,
    recipientName: userContext.picName || 'PIC',
  });

  await transporter.sendMail({
    from: process.env.MAIL_FROM || process.env.SMTP_USER,
    to: recipient,
    subject: message.subject,
    text: message.text,
    html: message.html,
  });
}

exports.sendDueMedicineReminders = onSchedule('every 5 minutes', async () => {
  const graceMinutes = Number(process.env.REMINDER_GRACE_MINUTES) || DEFAULT_GRACE_MINUTES;
  const cutoffTime = new Date(Date.now() - graceMinutes * 60 * 1000);
  const reminderQuery = await db
    .collectionGroup('medicineReminders')
    .where('dueAt', '<=', admin.firestore.Timestamp.fromDate(cutoffTime))
    .orderBy('dueAt')
    .limit(200)
    .get();

  if (reminderQuery.empty) {
    logger.info('No due reminders found.');
    return;
  }

  const userCache = new Map();
  let sentCount = 0;
  let skippedCount = 0;

  for (const doc of reminderQuery.docs) {
    const claimed = await claimReminder(doc.ref, cutoffTime);
    if (!claimed) {
      skippedCount += 1;
      continue;
    }

    const uid = doc.ref.parent.parent.id;
    let userContext = userCache.get(uid);
    if (!userContext) {
      userContext = await loadUserContext(uid);
      userCache.set(uid, userContext);
    }

    if (!userContext || !userContext.picEmail) {
      await markReminderFailure(doc.ref, 'Missing PIC email on user profile.');
      continue;
    }

    try {
      await sendReminderEmails(claimed, userContext);
      await markReminderSent(doc.ref);
      sentCount += 1;
    } catch (error) {
      logger.error('Failed to send reminder email', {
        uid,
        reminderId: doc.id,
        error: error.message,
      });
      await markReminderFailure(doc.ref, error.message);
    }
  }

  logger.info('Reminder email sweep completed.', {
    sentCount,
    skippedCount,
    scannedCount: reminderQuery.size,
  });
});
