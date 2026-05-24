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

function buildEmailMessage({ patientName, reminder, recipientLabel }) {
  const dueAt = reminder.dueAt?.toDate?.() || null;
  const formattedDueAt = dueAt ? formatDateTime(dueAt) : `${reminder.date} ${reminder.time}`;
  const subject = `TBXpert reminder: ${reminder.name} at ${reminder.time}`;
  const text = [
    `Hello ${recipientLabel},`,
    '',
    `${patientName || 'The patient'} has a scheduled TB medicine reminder.`,
    `Medicine: ${reminder.name}`,
    `Dose: ${reminder.dose} ${reminder.doseUnit}`,
    `Schedule: ${reminder.consumeLabel}`,
    `Due: ${formattedDueAt}`,
    '',
    'Please mark the dose as taken in TBXpert after the medicine is consumed.',
  ].join('\n');

  const html = `
    <div style="font-family:Arial,sans-serif;line-height:1.5;color:#0E2E36">
      <p>Hello ${recipientLabel},</p>
      <p><strong>${patientName || 'The patient'}</strong> has a scheduled TB medicine reminder.</p>
      <ul>
        <li><strong>Medicine:</strong> ${reminder.name}</li>
        <li><strong>Dose:</strong> ${reminder.dose} ${reminder.doseUnit}</li>
        <li><strong>Schedule:</strong> ${reminder.consumeLabel}</li>
        <li><strong>Due:</strong> ${formattedDueAt}</li>
      </ul>
      <p>Please mark the dose as taken in TBXpert after the medicine is consumed.</p>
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
  };
}

function isRecentlyLocked(lockedAt) {
  if (!lockedAt) return false;
  return Date.now() - lockedAt.getTime() < LOCK_TIMEOUT_MS;
}

async function claimReminder(reminderRef) {
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reminderRef);
    if (!snapshot.exists) return null;

    const data = snapshot.data() || {};
    const dueAt = data.dueAt?.toDate?.();
    if (!dueAt || dueAt > new Date()) return null;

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
  const recipients = normalizeEmails([userContext.email, userContext.picEmail]);
  if (recipients.length === 0) {
    throw new Error('No recipient email configured for this reminder.');
  }

  const emails = recipients.map((email) => {
    const recipientLabel = email === userContext.picEmail ? 'PIC' : 'patient';
    return {
      to: email,
      ...buildEmailMessage({
        patientName: userContext.name,
        reminder,
        recipientLabel,
      }),
    };
  });

  for (const email of emails) {
    await transporter.sendMail({
      from: process.env.MAIL_FROM || process.env.SMTP_USER,
      to: email.to,
      subject: email.subject,
      text: email.text,
      html: email.html,
    });
  }
}

exports.sendDueMedicineReminders = onSchedule('every 5 minutes', async () => {
  const now = new Date();
  const reminderQuery = await db
    .collectionGroup('medicineReminders')
    .where('dueAt', '<=', admin.firestore.Timestamp.fromDate(now))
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
    const claimed = await claimReminder(doc.ref);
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

    if (!userContext || !userContext.email) {
      await markReminderFailure(doc.ref, 'Missing patient email on user profile.');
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
