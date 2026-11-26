const test = require('node:test');
const assert = require('node:assert');
const { runEscalationSweep, buildEscalationEmail } = require('./escalation-core');

test('input pengguna di-escape di email HTML', () => {
  const { html } = buildEscalationEmail({
    patientName: '<img src=x>',
    picLabel: 'A & B',
    reminder: { name: '<b>obat</b>', dose: '1', doseUnit: 'Tablet', date: '', time: '' },
  });
  assert.ok(!html.includes('<img') && !html.includes('<b>obat'));
  assert.ok(html.includes('A &amp; B'));
});

test('query dibatasi 24 jam dan dosis selesai dilewati', async () => {
  const filters = [];
  const query = {
    where: (f, op, v) => (filters.push([f, op, v.toMillis()]), query),
    orderBy: () => query,
    get: async () => ({
      empty: false,
      size: 2,
      docs: [{ data: () => ({ status: 'done' }) }, { data: () => ({ emailStatus: 'sent' }) }],
    }),
  };
  Object.assign(process.env, { SMTP_HOST: 'x', SMTP_USER: 'x', SMTP_PASS: 'x' });
  const result = await runEscalationSweep({
    db: { collectionGroup: () => query },
    logger: { info() {}, error() {} },
  });
  assert.strictEqual(result.skippedCount, 2);
  const [upper, lower] = filters;
  assert.strictEqual(upper[2] - lower[2], 24 * 60 * 60 * 1000);
});
