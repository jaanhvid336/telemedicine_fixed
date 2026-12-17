'use strict';

const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onRequest } = require('firebase-functions/v2/https');

const { ensurePdf, servePrescription } = require('./prescriptions');

initializeApp();

const region = 'us-central1';

// Immutable Firestore records are the source of truth. Do not issue a download
// token, signed URL or public object ACL for a medical document.
exports.generatePrescriptionPdf = onDocumentCreated(
  { document: 'prescriptions/{id}', region, retry: true, maxInstances: 5 },
  async (event) => {
    if (event.data) await ensurePdf(event.data, getStorage().bucket());
  },
);

// Re-check auth and ownership on every request. This also covers pre-upgrade
// prescriptions and a patient opening a PDF before the creation trigger runs.
exports.getPrescriptionPdf = onRequest(
  { region, cors: true, timeoutSeconds: 60, maxInstances: 5 },
  (req, res) => servePrescription(req, res, {
    authenticate: (token) => getAuth().verifyIdToken(token, true),
    find: (id) => getFirestore().collection('prescriptions').doc(id).get(),
    pdf: (snap) => ensurePdf(snap, getStorage().bucket()),
  }),
);
