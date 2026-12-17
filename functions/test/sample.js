'use strict';

const { writeFile } = require('node:fs/promises');
const { renderPrescription } = require('../render');

// Fictitious data only. The sample never contacts Firebase.
const sample = {
  patientName: 'Anaya Shah (sample)',
  doctorName: 'Dr. Neel Kapoor (sample)',
  disease: 'Demonstration only. Not a clinical diagnosis.',
  medicines: '01   Sample medicine A\n02   Sample medicine B',
  dosage: '01   Example instructions for medicine A\n02   Example instructions for medicine B',
  fee: 450,
  createdAt: new Date('2026-12-17T04:30:00Z'),
};
renderPrescription('SAMPLE-001', sample)
  .then((bytes) => writeFile('sample-prescription.pdf', bytes))
  .catch((err) => { console.error(err); process.exitCode = 1; });
