'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const { ensurePdf, servePrescription } = require('../prescriptions');
const { renderPrescription, formatDate } = require('../render');

const example = {
  doctorId: 'd', patientId: 'p', doctorName: 'Dr. Example',
  patientName: 'Demo Patient', disease: 'Sample', medicines: 'A\nB',
  dosage: '01 Sample\n02 Example', fee: 310.25,
  createdAt: { toDate: () => new Date('2026-12-16T21:00:00Z') },
};

test('Date is always the Indian issue date, including around midnight', () => {
  assert.equal(formatDate(example.createdAt), '17 Dec 2026');
  assert.equal(formatDate(null), 'Not recorded');
});

test('Long records wrap over multiple pages; Unicode and long tokens do not crash rendering', async () => {
  const output = await renderPrescription('A1', {
    ...example,
    patientName: 'Sample मराठी ਪੰਜਾਬੀ',
    medicines: 'A'.repeat(1900),
    dosage: 'Instructions\n'.repeat(100),
  });
  const pdf = output.toString('latin1');
  assert.ok(pdf.startsWith('%PDF-'));
  assert.ok((pdf.match(/\/Type \/Page\b/g) || []).length > 1);
  assert.match(pdf, /%%EOF\s*$/);
});

function fixture() {
  let object;
  const record = { ...example };
  const writes = [];
  const snapshot = {
    id: 'legacy-id', data: () => record,
    ref: { update: async (value) => Object.assign(record, value) },
  };
  const file = {
    download: async () => {
      if (!object) throw Object.assign(new Error(), { code: 404 });
      return [object];
    },
    save: async (bytes, options) => {
      assert.equal(options.preconditionOpts.ifGenerationMatch, 0);
      if (object) throw Object.assign(new Error(), { code: 412 });
      object = bytes;
      writes.push(options);
    },
  };
  const bucket = {
    file: (path) => {
      assert.equal(path, 'prescriptions/legacy-id/prescription.pdf');
      return file;
    },
  };
  return { bucket, snapshot, writes, record, file };
}

test('Concurrent backfill creates exactly one PDF without a public URL', async () => {
  const { bucket, snapshot, writes, record } = fixture();
  const [first, second] = await Promise.all([ensurePdf(snapshot, bucket), ensurePdf(snapshot, bucket)]);
  assert.deepEqual(first, second);
  assert.deepEqual(first, await ensurePdf(snapshot, bucket));
  assert.equal(writes.length, 1);
  assert.equal(writes[0].metadata.contentType, 'application/pdf');
  assert.match(writes[0].metadata.cacheControl, /no-store/);
  assert.deepEqual(record, {
    ...example, prescriptionId: 'legacy-id', pdfPath: 'prescriptions/legacy-id/prescription.pdf',
  });
});

test('A failed Firestore patch can be retried without overwriting the private object', async () => {
  const { bucket, snapshot, writes, record } = fixture();
  const update = snapshot.ref.update;
  snapshot.ref.update = async () => { throw new Error('transient'); };
  await assert.rejects(ensurePdf(snapshot, bucket), /transient/);
  assert.equal(record.pdfPath, undefined);
  snapshot.ref.update = update;
  await ensurePdf(snapshot, bucket);
  assert.equal(writes.length, 1);
  assert.equal(record.prescriptionId, 'legacy-id');
});

test('Storage failures do not publish a broken path or trigger a replacement', async () => {
  const { bucket, snapshot, record, file, writes } = fixture();
  file.download = async () => { throw Object.assign(new Error('offline'), { code: 503 }); };
  await assert.rejects(ensurePdf(snapshot, bucket), /offline/);
  assert.equal(record.pdfPath, undefined);
  assert.equal(writes.length, 0);
});

test('Authenticated transport rejects bad inputs and verifies identity before file access', async () => {
  let libraryReads = 0;
  for (const [token, id, expected] of [
    ['', 'A1', 401], ['expired', 'A1', 401], ['p', '../private', 400],
    ['other', 'A1', 404], ['d', 'missing', 404], ['d', 'A1', 200], ['p', 'A1', 200],
  ]) {
    const req = {
      method: 'POST', body: { prescriptionId: id },
      get: () => token ? 'Bearer ' + token : '',
    };
    const res = {
      code: 200,
      set() { return this; },
      status(code) { this.code = code; return this; },
      type(value) { assert.equal(value, 'application/pdf'); return this; },
      send(bytes) { assert.equal(bytes.toString(), '%PDF-1.5'); },
      end() {},
    };
    await servePrescription(req, res, {
      authenticate: async (uid) => {
        if (uid === 'expired') throw new Error('revoked');
        return { uid };
      },
      find: async (requestedId) => ({ data: () => requestedId === 'A1' ? example : undefined }),
      pdf: async () => { libraryReads++; return Buffer.from('%PDF-1.5'); },
    });
    assert.equal(res.code, expected);
  }
  assert.equal(libraryReads, 2);
});
