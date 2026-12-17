'use strict';

const PDFDocument = require('pdfkit');
const { join } = require('node:path');

const navy = '#142E4A', teal = '#006D68', ink = '#182F43', slate = '#4E6171';
const rule = '#DDE4E4', tint = '#E9F6F2';
const dateFormat = new Intl.DateTimeFormat('en-GB', {
  timeZone: 'Asia/Kolkata', day: '2-digit', month: 'short', year: 'numeric',
});
const money = new Intl.NumberFormat('en-IN', { style: 'currency', currency: 'INR' });
const segments = new Intl.Segmenter('en', { granularity: 'grapheme' });

function valueOf(value) {
  if (Array.isArray(value)) return value.map(valueOf).join('\n');
  return (typeof value === 'string' ? value.trim() : '') || 'Not recorded';
}

function formatDate(ts) {
  const date = ts?.toDate?.() ?? ts;
  return date instanceof Date && Number.isFinite(date.valueOf())
    ? dateFormat.format(date) : 'Not recorded';
}

function renderPrescription(id, record) {
  return new Promise((resolve, reject) => {
    const pdf = new PDFDocument({
      size: 'A4', margin: 0, autoFirstPage: false, bufferPages: true,
      info: { Title: 'Prescription', Author: 'Nabha Seva' },
    });
    const chunks = [];
    pdf.on('data', (chunk) => chunks.push(chunk));
    pdf.on('error', reject);
    pdf.on('end', () => resolve(Buffer.concat(chunks)));
    for (const [name, file] of Object.entries({
      body: 'NotoSans-Regular', bold: 'NotoSans-Bold',
      devanagari: 'NotoSansDevanagari-Regular', gurmukhi: 'NotoSansGurmukhi-Regular',
    })) {
      pdf.registerFont(name, join(__dirname, 'fonts', file + '.ttf'));
    }

    const left = 44, width = 507, bottom = 754;
    let y;
    function text(s, x, top, size, color = ink, font = 'body', align = 'left', w = width) {
      pdf.fillColor(color).font(font).fontSize(size).text(s, x, top,
        { lineBreak: false, width: w, align });
    }
    function line(top) {
      pdf.moveTo(left, top).lineTo(left + width, top).lineWidth(0.8).stroke(rule);
    }
    function page() {
      pdf.addPage();
      pdf.rect(0, 0, pdf.page.width, 94).fill(navy);
      pdf.roundedRect(left, 29, 36, 36, 9).fill(teal);
      pdf.rect(left + 15, 37, 6, 20).fill('white');
      pdf.rect(left + 8, 44, 20, 6).fill('white');
      text('NABHA SEVA', 93, 25, 16, 'white', 'bold');
      text('Telemedicine', 93, 48, 10.5, '#C5E7E2');
      text('DATE OF ISSUE', left, 26, 8.5, '#C5E7E2', 'bold', 'right');
      text(formatDate(record.createdAt), left, 43, 13, 'white', 'bold', 'right');
      y = 117;
    }
    function space(needed) {
      if (y + needed > bottom) page();
    }

    // Measure before painting, wrapping even long unbroken names or medicine
    // codes. Keep script runs together so Indic shaping can be applied.
    function runs(s) {
      return (s.match(/[\u0900-\u097f\u200c\u200d]+|[\u0a00-\u0a7f\u200c\u200d]+|[^\u0900-\u097f\u0a00-\u0a7f\u200c\u200d]+/gu) || [])
        .map((part) => {
          const font = /[\u0900-\u097f]/u.test(part) ? 'devanagari' :
            /[\u0a00-\u0a7f]/u.test(part) ? 'gurmukhi' : 'body';
          return { part, font, length: pdf.font(font).fontSize(12).widthOfString(part) };
        });
    }
    const measure = (s) => runs(s).reduce((sum, r) => sum + r.length, 0);
    function write(s) {
      space(21);
      let x = left;
      for (const { part, font, length } of runs(s.trimEnd())) {
        text(part, x, y, 12, ink, font, 'left', length + 2);
        x += length;
      }
      y += 20;
    }
    function section(label, value) {
      space(52);
      text(label, left, y, 10, teal, 'bold');
      y += 20;
      for (const paragraph of valueOf(value).split(/\r?\n/)) {
        let current = '';
        for (const word of paragraph.trim().split(/\s+/)) {
          const next = current ? current + ' ' + word : word;
          if (measure(next) <= width) {
            current = next;
            continue;
          }
          if (current) write(current);
          current = '';
          if (measure(word) <= width) {
            current = word;
            continue;
          }
          for (const { segment } of segments.segment(word)) {
            if (current && measure(current + segment) > width) {
              write(current);
              current = '';
            }
            current += segment;
          }
        }
        write(current);
      }
      y += 15;
    }

    page();
    text('Prescription', left, y, 25, navy, 'bold');
    y += 51;
    section('PATIENT', record.patientName);
    section('PRESCRIBING DOCTOR', record.doctorName);
    line(y);
    y += 21;
    section('DIAGNOSIS', record.disease);
    section('MEDICINES', record.medicines);
    section('DOSAGE & INSTRUCTIONS', record.dosage);
    space(68);
    pdf.roundedRect(left, y, width, 56, 8).fill(tint);
    text('Consultation fee', left + 16, y + 17, 12, navy, 'bold');
    const amount = typeof record.fee === 'number' && Number.isFinite(record.fee)
      ? money.format(record.fee) : 'Not recorded';
    text(amount, left, y + 14, 15, teal, 'bold', 'right', width - 16);

    const { count } = pdf.bufferedPageRange();
    for (let i = 0; i < count; i++) {
      pdf.switchToPage(i);
      line(771);
      text('Prescription ID: ' + id, left, 784, 8.5, slate);
      text('Page ' + (i + 1) + ' of ' + count, left, 784, 8.5, slate, 'body', 'right');
      text('Private medical record  /  Share only with people you trust.', left, 800, 8.5, slate);
    }
    pdf.end();
  });
}

module.exports = { renderPrescription, formatDate };
