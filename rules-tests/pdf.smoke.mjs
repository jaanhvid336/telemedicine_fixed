// Local end-to-end check of the deployed code paths, without live accounts.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { once } from 'node:events';
import express from 'express';
import { randomUUID } from 'node:crypto';
import { setTimeout as pause } from 'node:timers/promises';
import { test } from 'node:test';
import { deleteApp, initializeApp } from 'firebase/app';
import {
  connectAuthEmulator, createUserWithEmailAndPassword, getAuth,
} from 'firebase/auth';
import {
  addDoc, collection, connectFirestoreEmulator, doc, getDocFromServer, getFirestore,
  runTransaction, serverTimestamp, setDoc, updateDoc,
} from 'firebase/firestore';
import { connectStorageEmulator, getBytes, getStorage, ref } from 'firebase/storage';

const projectId = 'demo-telemedicine-rules';
const host = '127.0.0.1';
const automatic = process.argv.includes('--auto');
let url = 'http://' + host + ':5001/' + projectId + '/us-central1/getPrescriptionPdf';

// Some CI containers disable the Unix sockets used by the Functions emulator.
// Exercise the same exported handlers in-process against real local emulators.
// npm run smoke:full instead verifies automatic Firestore event delivery.
async function runHandlers(t, id) {
  assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, host + ':9099');
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, host + ':8080');
  assert.equal(process.env.FIREBASE_STORAGE_EMULATOR_HOST, host + ':9199');
  process.env.FIREBASE_CONFIG = JSON.stringify({ projectId, storageBucket: projectId + '.appspot.com' });
  const requireFn = createRequire(new URL('../functions/index.js', import.meta.url));
  const { generatePrescriptionPdf, getPrescriptionPdf } = requireFn('./index.js');
  const { getFirestore } = requireFn('firebase-admin/firestore');
  const { deleteApp: deleteAdminApp, getApp } = requireFn('firebase-admin/app');
  t.after(() => deleteAdminApp(getApp()));
  const snap = await getFirestore().doc('prescriptions/' + id).get();
  await generatePrescriptionPdf.run({ data: snap });
  const server = express().use(express.json()).post('/', getPrescriptionPdf).listen(0, host);
  await once(server, 'listening');
  t.after(() => new Promise((done) => server.close(done)));
  url = 'http://' + host + ':' + server.address().port + '/';
}

async function createClient(t, role, name) {
  const email = randomUUID() + '@example.test';
  const app = initializeApp({
    apiKey: 'demo-key', projectId, storageBucket: projectId + '.appspot.com',
  }, email);
  t.after(() => deleteApp(app));
  const auth = getAuth(app);
  connectAuthEmulator(auth, 'http://' + host + ':9099', { disableWarnings: true });
  const db = getFirestore(app);
  connectFirestoreEmulator(db, host, 8080);
  const storage = getStorage(app);
  connectStorageEmulator(storage, host, 9199);
  const { user } = await createUserWithEmailAndPassword(auth, email, randomUUID());
  await setDoc(doc(db, 'users', user.uid), {
    name, role, email, createdAt: serverTimestamp(),
  });
  return { db, storage, name, uid: user.uid, token: await user.getIdToken() };
}

function requestPdf(id, client) {
  const headers = { 'Content-Type': 'application/json' };
  if (client) headers.Authorization = 'Bearer ' + client.token;
  return fetch(url, { method: 'POST', headers, body: JSON.stringify({ prescriptionId: id }) });
}

test('booking → issuance → ' + (automatic ? 'auto-triggered' : 'handler-generated')
  + ' PDF → private Storage and authenticated HTTP', {
  timeout: 120000,
}, async (t) => {
  assert.equal(process.env.GCLOUD_PROJECT, projectId, 'Run npm run smoke');
  const doctor = await createClient(t, 'doctor', 'Dr Example');
  const patient = await createClient(t, 'patient', 'Example Patient');
  const other = await createClient(t, 'patient', 'Another Patient');
  await setDoc(doc(doctor.db, 'doctor_profile', doctor.uid), {
    uid: doctor.uid, name: doctor.name, speciality: 'General', experience: '5',
    phone: '0000000000', degree: 'Test', createdAt: serverTimestamp(),
  });
  const participants = {
    patientId: patient.uid, patientName: patient.name,
    doctorId: doctor.uid, doctorName: doctor.name,
  };
  const { id } = await addDoc(collection(patient.db, 'appointments'), {
    ...participants, date: '1-1-2026', time: '10:00', createdAt: serverTimestamp(),
    status: 'upcoming',
  });
  const appointment = doc(doctor.db, 'appointments', id);
  await updateDoc(appointment, { status: 'accepted' });
  await runTransaction(doctor.db, async (tx) => {
    assert.equal((await tx.get(appointment)).data().status, 'accepted');
    tx.set(doc(doctor.db, 'prescriptions', id), {
      ...participants, appointmentId: id, prescriptionId: id, createdAt: serverTimestamp(),
      disease: 'Synthetic example', medicines: 'Sample medicine', dosage: 'Example dose', fee: 123.45,
    });
    tx.update(appointment, { status: 'completed', completedAt: serverTimestamp() });
  });

  if (!automatic) await runHandlers(t, id);
  // Confirm publication before testing the on-demand HTTP fallback.
  const record = doc(patient.db, 'prescriptions', id);
  const expectedPath = 'prescriptions/' + id + '/prescription.pdf';
  let saved;
  for (let attempt = 0; attempt < 60; attempt++) {
    saved = (await getDocFromServer(record)).data();
    if (saved?.pdfPath) break;
    await pause(1000);
  }
  assert.equal(saved.prescriptionId, id);
  assert.equal(saved.pdfPath, expectedPath, 'Creation trigger did not publish its PDF');
  const bytes = Buffer.from(await getBytes(ref(patient.storage, expectedPath)));
  assert.equal(bytes.subarray(0, 5).toString(), '%PDF-');
  await assert.rejects(getBytes(ref(other.storage, expectedPath)), { code: 'storage/unauthorized' });

  for (const client of [patient, doctor]) {
    const response = await requestPdf(id, client);
    assert.equal(response.status, 200);
    assert.match(response.headers.get('Content-Type'), /^application\/pdf/);
    assert.match(response.headers.get('Cache-Control'), /no-store/);
    assert.deepEqual(Buffer.from(await response.arrayBuffer()), bytes);
  }
  assert.equal((await requestPdf(id, other)).status, 404);
  assert.equal((await requestPdf(id)).status, 401);
});
