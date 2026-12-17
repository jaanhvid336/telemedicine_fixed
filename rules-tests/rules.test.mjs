import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import {
  assertFails, assertSucceeds, initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection, deleteDoc, doc, getDoc, getDocs, orderBy, query, runTransaction,
  serverTimestamp, setDoc, setLogLevel, updateDoc, where, writeBatch,
} from 'firebase/firestore';
import {
  deleteObject, getBytes, listAll, ref, uploadBytes,
} from 'firebase/storage';

const projectId = 'demo-telemedicine-rules';
const pdfPath = 'prescriptions/visit/prescription.pdf';
const pdf = new TextEncoder().encode('%PDF-1.4\nSynthetic rules fixture\n%%EOF');
const timestamp = new Date('2026-01-01T00:00:00Z');
const names = {
  doctorId: 'doctor', doctorName: 'Dr Test', patientId: 'patient', patientName: 'Test Patient',
};
const visit = { ...names, date: '1-1-2026', time: '11:00', status: 'accepted', createdAt: timestamp };
const prescription = {
  ...names, prescriptionId: 'visit', appointmentId: 'visit',
  disease: 'Example', medicines: 'Example medicine', dosage: 'Example instructions',
  fee: 199.99, createdAt: timestamp,
};
const profile = {
  uid: 'doctor', name: names.doctorName, speciality: 'General', experience: '5',
  phone: '0000000000', degree: 'Test', createdAt: timestamp,
};

let env;
const contexts = new Map();
const db = (uid) => contexts.get(uid).db;
const storage = (uid) => contexts.get(uid).storage;
const rx = (uid, id = 'visit') => doc(db(uid), 'prescriptions', id);
const appt = (uid, id = 'visit') => doc(db(uid), 'appointments', id);
const complete = () => ({ status: 'completed', completedAt: serverTimestamp() });
const issue = (overrides = {}) => ({ ...prescription, createdAt: serverTimestamp(), ...overrides });
function save(uid, changes = {}, completion = complete()) {
  const batch = writeBatch(db(uid));
  batch.set(rx(uid), issue(changes));
  batch.update(appt(uid), completion);
  return batch.commit();
}

before(async () => {
  // Never use a configured production Firebase project or a non-local endpoint.
  assert.equal(process.env.GCLOUD_PROJECT, projectId, 'Run with npm test');
  const local = (port) => ({ host: '127.0.0.1', port });
  const rules = (file) => readFile(new URL('../' + file, import.meta.url), 'utf8');
  setLogLevel('silent'); // Denied writes are intentionally asserted below.
  env = await initializeTestEnvironment({
    projectId,
    firestore: { ...local(8080), rules: await rules('firestore.rules') },
    storage: { ...local(9199), rules: await rules('storage.rules') },
  });
  for (const uid of ['doctor', 'patient', 'otherDoctor', 'otherPatient', null]) {
    const client = uid ? env.authenticatedContext(uid, { email: uid + '@example.test' })
      : env.unauthenticatedContext();
    contexts.set(uid, { db: client.firestore(), storage: client.storage() });
  }
});
after(async () => env?.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const store = ctx.firestore();
    const batch = writeBatch(store);
    for (const [uid, name, role] of [
      ['doctor', names.doctorName, 'doctor'], ['patient', names.patientName, 'patient'],
      ['otherDoctor', 'Other Doctor', 'doctor'], ['otherPatient', 'Other Patient', 'patient'],
    ]) {
      batch.set(doc(store, 'users', uid), { name, role, email: uid + '@example.test', createdAt: timestamp });
    }
    batch.set(doc(store, 'doctor_profile/doctor'), profile);
    batch.set(doc(store, 'appointments/visit'), visit);
    await batch.commit();
  });
});

test('only the account owner can register or read their private user record', async () => {
  const newUser = env.authenticatedContext('new', { email: 'new@example.test' }).firestore();
  const user = doc(newUser, 'users/new');
  const info = { name: 'New', role: 'patient', email: 'new@example.test', createdAt: serverTimestamp() };
  await assertFails(setDoc(doc(newUser, 'users/someoneElse'), info));
  await assertFails(setDoc(user, { ...info, role: 'admin' }));
  await assertSucceeds(setDoc(user, info));
  await assertSucceeds(getDoc(user));
  await assertFails(updateDoc(user, { role: 'doctor' }));
  await assertFails(getDoc(doc(db('doctor'), 'users/patient')));
  await assertFails(getDocs(collection(db('patient'), 'users')));
});

test('the doctor directory is signed-in only and profile writes are owner-bound', async () => {
  await assertSucceeds(getDocs(collection(db('patient'), 'doctor_profile')));
  await assertFails(getDocs(collection(db(null), 'doctor_profile')));
  await assertFails(setDoc(doc(db('patient'), 'doctor_profile/patient'), { ...profile, uid: 'patient' }));
  await assertFails(updateDoc(doc(db('otherDoctor'), 'doctor_profile/doctor'), { phone: '0' }));
  await assertSucceeds(setDoc(doc(db('otherDoctor'), 'doctor_profile/otherDoctor'),
    { ...profile, uid: 'otherDoctor', name: 'Other Doctor' }));
  await assertSucceeds(updateDoc(doc(db('doctor'), 'doctor_profile/doctor'), { phone: '1' }));
});

test('a patient books with directory names, and only the assigned doctor can accept', async () => {
  const data = { ...visit, status: 'upcoming', createdAt: serverTimestamp() };
  const booking = appt('patient', 'new');
  await assertFails(setDoc(appt('patient', 'invalid.id'), data));
  await assertFails(setDoc(booking, { ...data, patientId: 'otherPatient' }));
  await assertFails(setDoc(booking, { ...data, doctorName: 'Incorrect' }));
  await assertFails(setDoc(booking, { ...data, status: 'accepted' }));
  await assertSucceeds(setDoc(booking, data));
  await assertFails(updateDoc(booking, { status: 'accepted' }));
  await assertFails(updateDoc(appt('otherDoctor', 'new'), { status: 'accepted' }));
  await assertSucceeds(updateDoc(appt('doctor', 'new'), { status: 'postponed' }));
  await assertSucceeds(updateDoc(booking, { status: 'upcoming', time: '12:00' }));
  await assertSucceeds(updateDoc(appt('doctor', 'new'), { status: 'accepted' }));
  await assertFails(deleteDoc(booking));
});

test('rejected appointments can only be removed by their patient', async () => {
  await assertSucceeds(setDoc(appt('patient', 'unaccepted'),
    { ...visit, status: 'upcoming', createdAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(appt('doctor', 'unaccepted'), { status: 'rejected' }));
  await assertFails(deleteDoc(appt('doctor', 'unaccepted')));
  await assertFails(deleteDoc(appt('otherPatient', 'unaccepted')));
  await assertSucceeds(deleteDoc(appt('patient', 'unaccepted')));
});

test('assigned doctor can atomically issue from an accepted appointment; records are immutable', async () => {
  await assertSucceeds(runTransaction(db('doctor'), async (tx) => {
    const snap = await tx.get(appt('doctor'));
    assert.equal(snap.data().status, 'accepted');
    tx.set(rx('doctor'), issue());
    tx.update(appt('doctor'), complete());
  }));
  assert.equal((await getDoc(appt('patient'))).data().status, 'completed');
  assert.equal((await getDoc(rx('patient'))).data().fee, 199.99);
  await assertFails(deleteDoc(appt('patient')));
  for (const uid of ['doctor', 'patient']) {
    await assertFails(updateDoc(rx(uid), { patientId: 'otherPatient' }));
    await assertFails(updateDoc(rx(uid), { pdfPath }));
    await assertFails(deleteDoc(rx(uid)));
  }
});

test('neither half of the issuance transaction can be committed alone', async () => {
  await assertFails(updateDoc(appt('doctor'), complete()));
  await assertFails(setDoc(rx('doctor'), issue()));
  await assertFails(save('doctor', {}, { ...complete(), patientName: 'Changed' }));
  await assertFails(save('doctor', {}, { ...complete(), completedAt: timestamp }));
  await assertFails(save('doctor', {}, { ...complete(), patientId: 'otherPatient' }));
  await assertSucceeds(save('doctor', { fee: 0 }));
});

test('forged identities, invalid IDs and untrusted metadata cannot be saved', async () => {
  for (const uid of ['patient', 'otherPatient', 'otherDoctor', null]) {
    await assertFails(save(uid));
  }
  for (const changes of [
    { patientId: 'otherPatient' }, { doctorId: 'otherDoctor' },
    { doctorName: 'Wrong doctor' }, { patientName: 'Wrong patient' },
    { appointmentId: 'wrong' }, { prescriptionId: 'wrong' },
    { pdfPath }, { createdAt: timestamp },
  ]) {
    await assertFails(save('doctor', changes));
  }
});

test('new prescription IDs must be compatible with the renderer', async () => {
  const id = 'invalid.id';
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), 'appointments', id), visit));
  const batch = writeBatch(db('doctor'));
  batch.set(rx('doctor', id), issue({ appointmentId: id, prescriptionId: id }));
  batch.update(appt('doctor', id), complete());
  await assertFails(batch.commit());
});

test('only accepted appointments can transition to prescribed', async () => {
  for (const status of ['upcoming', 'postponed', 'rejected', 'completed']) {
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), 'appointments/visit'), { status }));
    await assertFails(save('doctor'));
  }
});

test('clinical text and numeric fee validation applies to direct writes too', async () => {
  for (const fee of [-1, 1.001, '50', 1000000, NaN, Infinity]) {
    await assertFails(save('doctor', { fee }));
  }
  for (const [key, limit] of [['disease', 1000], ['medicines', 2000], ['dosage', 2000]]) {
    await assertFails(save('doctor', { [key]: '  \n\t' }));
    await assertFails(save('doctor', { [key]: 'x'.repeat(limit + 1) }));
  }
  await assertSucceeds(save('doctor', { fee: 999999.99, medicines: 'Line one\nLine two' }));
});

test('record and query reads require the patient or doctor, including legacy records', async () => {
  await assertSucceeds(save('doctor'));
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'prescriptions/legacy'),
    { ...names, createdAt: timestamp, disease: 'Example', fee: 1 }));
  for (const uid of ['patient', 'doctor']) {
    await assertSucceeds(getDoc(rx(uid, 'legacy')));
    for (const group of ['appointments', 'prescriptions']) {
      const all = collection(db(uid), group);
      await assertFails(getDocs(all));
      const mine = query(all, where(uid + 'Id', '==', uid), orderBy('createdAt', 'desc'));
      assert.equal((await assertSucceeds(getDocs(mine))).size, group === 'prescriptions' ? 2 : 1);
    }
  }
  for (const uid of ['otherPatient', 'otherDoctor', null]) {
    await assertFails(getDoc(rx(uid)));
    await assertFails(getDoc(rx(uid, 'legacy')));
    await assertFails(getDoc(appt(uid)));
    await assertFails(getDocs(query(collection(db(uid), 'prescriptions'), where('patientId', '==', 'patient'))));
  }
});

test('chat is limited to the visit participants with an authentic sender', async () => {
  const chat = (uid) => collection(appt(uid), 'messages');
  const message = { senderId: 'patient', createdAt: serverTimestamp(), text: 'Test message' };
  await assertFails(setDoc(doc(chat('doctor')), message));
  await assertFails(getDocs(chat('otherPatient')));
  await assertSucceeds(setDoc(doc(chat('patient')), message));
  await assertSucceeds(getDocs(chat('doctor')));
  await assertSucceeds(save('doctor'));
  await assertSucceeds(getDocs(chat('patient')));
});

test('only the participants can download the published PDF; no listing or client writes', async () => {
  await assertSucceeds(save('doctor'));
  await env.withSecurityRulesDisabled(async (ctx) => {
    await uploadBytes(ref(ctx.storage(), pdfPath), pdf, { contentType: 'application/pdf' });
    await updateDoc(doc(ctx.firestore(), 'prescriptions/visit'), { pdfPath });
  });
  for (const uid of ['patient', 'doctor']) {
    const file = ref(storage(uid), pdfPath);
    assert.deepEqual(new Uint8Array(await assertSucceeds(getBytes(file))), pdf);
    await assertFails(listAll(ref(storage(uid), 'prescriptions/visit')));
    await assertFails(uploadBytes(file, pdf));
    await assertFails(deleteObject(file));
    await assertFails(uploadBytes(ref(storage(uid), 'prescriptions/another/prescription.pdf'), pdf));
  }
  for (const uid of ['otherDoctor', 'otherPatient', null]) {
    await assertFails(getBytes(ref(storage(uid), pdfPath)));
  }
});

test('orphaned, unpublished, or mismatched files stay private even to an involved patient', async () => {
  const file = ref(storage('patient'), pdfPath);
  await env.withSecurityRulesDisabled(async (ctx) => {
    await uploadBytes(ref(ctx.storage(), pdfPath), pdf, { contentType: 'application/pdf' });
  });
  await assertFails(getBytes(file));
  await assertSucceeds(save('doctor'));
  await assertFails(getBytes(file));
  for (const extra of [{ pdfPath: 'other/path' }, { pdfPath, prescriptionId: 'wrong' }]) {
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), 'prescriptions/visit'), extra));
    await assertFails(getBytes(file));
  }
});
