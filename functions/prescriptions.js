'use strict';

const { renderPrescription } = require('./render');

const validId = (id) => typeof id === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(id);

// The file and record cannot be committed in one transaction. A create-only
// precondition and deterministic name make concurrent requests/retries safe.
async function ensurePdf(snapshot, bucket) {
  const id = snapshot.id;
  if (!validId(id)) throw new Error('Invalid prescription ID');
  const record = snapshot.data();
  const path = `prescriptions/${id}/prescription.pdf`;
  const file = bucket.file(path);
  let bytes;
  try {
    [bytes] = await file.download();
  } catch (err) {
    if (Number(err.code) !== 404) throw err;
    bytes = await renderPrescription(id, record);
    try {
      await file.save(bytes, {
        resumable: false,
        preconditionOpts: { ifGenerationMatch: 0 },
        metadata: {
          contentType: 'application/pdf',
          cacheControl: 'private, no-store',
          contentDisposition: 'attachment; filename="prescription.pdf"',
        },
      });
    } catch (err) {
      if (Number(err.code) !== 412) throw err;
      // A concurrent trigger or patient request won the race.
      [bytes] = await file.download();
    }
  }
  if (record.pdfPath !== path || record.prescriptionId !== id) {
    await snapshot.ref.update({ prescriptionId: id, pdfPath: path });
  }
  return bytes;
}

async function servePrescription(req, res, dependencies) {
  res.set('Cache-Control', 'private, no-store').set('X-Content-Type-Options', 'nosniff');
  if (req.method !== 'POST') return res.status(405).end();
  const token = /^Bearer ([^\s]+)$/.exec(req.get('Authorization') || '')?.[1];
  if (!token) return res.status(401).end();
  let user;
  try {
    user = await dependencies.authenticate(token);
  } catch {
    return res.status(401).end();
  }
  const id = req.body?.prescriptionId;
  if (!validId(id)) return res.status(400).end();
  try {
    const snap = await dependencies.find(id);
    const record = snap.data();
    // Identical responses for inaccessible and missing documents.
    if (!user.uid || !record ||
        (record.patientId !== user.uid && record.doctorId !== user.uid)) {
      return res.status(404).end();
    }
    const bytes = await dependencies.pdf(snap);
    return res.type('application/pdf').send(bytes);
  } catch {
    // Do not include user identifiers, clinical data or raw provider errors.
    return res.status(503).end();
  }
}

module.exports = { ensurePdf, servePrescription };
