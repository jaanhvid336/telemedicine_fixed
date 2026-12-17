import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:telemedicine_fixed/screens/doctors/doctor_prescriptions.dart';
import 'package:telemedicine_fixed/screens/patients/patient_prescriptions.dart';
import 'package:telemedicine_fixed/services/prescriptions.dart';
import 'package:telemedicine_fixed/ui/app_theme.dart';

void main() {
  const visit = {
    'patientId': 'p',
    'patientName': 'Demo Patient',
    'doctorId': 'd',
    'doctorName': 'Demo Doctor',
    'status': 'accepted',
  };
  const draft = PrescriptionDraft(
    diagnosis: '  Demo  ',
    medicines: 'A\nB',
    dosage: 'A: X\nB: Y',
    fee: '310.25',
  );

  test('Fee and clinical validators reject invalid or ambiguous data', () {
    for (final entry in [
      '',
      '  ',
      'NaN',
      'Infinity',
      '-1',
      '1e3',
      '1.234',
      '1.',
      '1000000',
      '2,00',
    ]) {
      expect(validateFee(entry), isNotNull, reason: entry);
    }
    for (final entry in ['0', '0.1', ' 10.50 ', '999999.99']) {
      expect(validateFee(entry), isNull, reason: entry);
    }
    expect(validateClinicalText('  \n ', 100), isNotNull);
    expect(validateClinicalText('abcd', 3), isNotNull);
  });

  test(
    'Only the accepting doctor can derive a record; appointment anchors both IDs',
    () {
      final data = draft.toRecord(
        appointmentId: 'A1',
        doctorId: 'd',
        visit: visit,
      );
      expect(data['prescriptionId'], 'A1');
      expect(data['appointmentId'], 'A1');
      expect(data['patientId'], 'p');
      expect(data['doctorName'], 'Demo Doctor');
      expect(data['disease'], 'Demo');
      expect(data['fee'], 310.25);
      expect(data.containsKey('pdfPath'), isFalse);
      expect(
        () => draft.toRecord(
          appointmentId: 'A1',
          doctorId: 'other',
          visit: visit,
        ),
        throwsStateError,
      );
      expect(
        () => draft.toRecord(
          appointmentId: 'A1',
          doctorId: 'd',
          visit: {...visit, 'status': 'completed'},
        ),
        throwsStateError,
      );
    },
  );

  test('India issue date is stable across midnight', () {
    expect(
      issuedOn(Timestamp.fromDate(DateTime.utc(2026, 12, 16, 21))),
      '17 Dec 2026',
    );
    expect(issuedOn(null), 'Date unavailable');
  });

  test('Private PDF request sends no medical fields or URL tokens', () async {
    final client = MockClient((req) async {
      expect(req.method, 'POST');
      expect(
        req.url.toString(),
        'https://us-central1-demo-nabha.cloudfunctions.net/getPrescriptionPdf',
      );
      expect(req.headers['Authorization'], 'Bearer fake');
      expect(jsonDecode(req.body), {'prescriptionId': 'A1'});
      return http.Response(
        '%PDF-1.5',
        200,
        headers: {'Content-Type': 'application/pdf'},
      );
    });
    expect(
      await requestPrescriptionPdf(
        client: client,
        project: 'demo-nabha',
        id: 'A1',
        idToken: 'fake',
      ),
      ascii.encode('%PDF-1.5'),
    );
  });

  test('Refuses HTML login pages, non-PDF bytes and access failures', () async {
    for (final response in [
      http.Response('error', 200, headers: {'Content-Type': 'application/pdf'}),
      http.Response(
        '%PDF-data',
        403,
        headers: {'Content-Type': 'application/pdf'},
      ),
      http.Response('<html/>', 200),
    ]) {
      await expectLater(
        requestPrescriptionPdf(
          client: MockClient((_) async => response),
          project: 'demo-nabha',
          id: 'A1',
          idToken: 'fake',
        ),
        throwsFormatException,
      );
    }
  });

  testWidgets(
    'Doctor cannot save invalid data and can submit valid details once',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1100);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final saved = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: PrescriptionForm(
              choices: const {'A1': 'Demo Patient'},
              onSave: (id, details) async => saved.add('$id:${details.fee}'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Save prescription'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      expect(find.text('Select an appointment.'), findsOneWidget);
      expect(find.text('This field is required.'), findsNWidgets(3));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo Patient').last);
      await tester.pumpAndSettle();
      for (final entry in [
        'Demo',
        'Medicine',
        'Instructions',
        '1.234',
      ].asMap().entries) {
        await tester.enterText(
          find.byType(TextFormField).at(entry.key),
          entry.value,
        );
      }
      await tester.tap(find.text('Save prescription'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      await tester.enterText(find.byType(TextFormField).last, '75.50');
      await tester.tap(find.text('Save prescription'));
      await tester.pumpAndSettle();
      expect(saved, ['A1:75.50']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Patient card shows all actions, confirms sharing and handles a failed fetch',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 770);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var requests = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: ListView(
              children: [
                PrescriptionCard(
                  id: 'A1',
                  record: {
                    ...visit,
                    'disease': 'Demo',
                    'fee': 310.25,
                    'medicines': 'A',
                    'dosage': 'Text',
                  },
                  loadPdf: (id) async {
                    expect(id, 'A1');
                    if (++requests > 1) {
                      throw StateError('Private diagnostic detail');
                    }
                    return Uint8List.fromList(ascii.encode('%PDF-1.5'));
                  },
                ),
              ],
            ),
          ),
        ),
      );
      for (final name in ['View', 'Download', 'Share']) {
        expect(find.text(name), findsOneWidget);
      }
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(find.text('Share this PDF?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not retrieve'), findsOneWidget);
      expect(find.textContaining('Private diagnostic detail'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
