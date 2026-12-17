import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

String? validateClinicalText(String? value, int limit) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'This field is required.';
  if (text.length > limit) return 'Use at most $limit characters.';
  return null;
}

/// Fees can be zero (free consultation), but never negative, infinite,
/// exponential notation or a partial/over-precision amount.
String? validateFee(String? input) {
  final fee = input?.trim() ?? '';
  if (!RegExp(r'^\d{1,6}(?:\.\d{1,2})?$').hasMatch(fee)) {
    return 'Enter ₹0 to ₹999999.99, with up to two decimal places.';
  }
  return null;
}

class PrescriptionDraft {
  const PrescriptionDraft({
    required this.diagnosis,
    required this.medicines,
    required this.dosage,
    required this.fee,
  });

  final String diagnosis;
  final String medicines;
  final String dosage;
  final String fee;

  Map<String, dynamic> toRecord({
    required String appointmentId,
    required String doctorId,
    required Map<String, dynamic> visit,
  }) {
    if (visit['doctorId'] != doctorId ||
        visit['status'] != 'accepted' ||
        visit['patientId'] is! String ||
        (visit['patientId'] as String).isEmpty ||
        validateClinicalText(visit['patientName'] as String?, 200) != null ||
        validateClinicalText(visit['doctorName'] as String?, 200) != null) {
      throw StateError('The appointment cannot be completed.');
    }
    if (validateClinicalText(diagnosis, 1000) != null ||
        validateClinicalText(medicines, 2000) != null ||
        validateClinicalText(dosage, 2000) != null ||
        validateFee(fee) != null) {
      throw const FormatException('Check the prescription fields.');
    }
    return {
      'prescriptionId': appointmentId,
      'appointmentId': appointmentId,
      'doctorId': doctorId,
      'doctorName': visit['doctorName'],
      'patientId': visit['patientId'],
      'patientName': visit['patientName'],
      'disease': diagnosis.trim(),
      'medicines': medicines.trim(),
      'dosage': dosage.trim(),
      'fee': num.parse(fee.trim()),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

Future<void> savePrescription(
  String appointmentId,
  PrescriptionDraft draft,
) async {
  final doctorId = FirebaseAuth.instance.currentUser?.uid;
  if (doctorId == null) throw StateError('Sign in again.');
  final db = FirebaseFirestore.instance;
  final appointment = db.collection('appointments').doc(appointmentId);
  final prescription = db.collection('prescriptions').doc(appointmentId);
  // Re-read the accepted appointment inside the transaction. A parallel save
  // either observes the completed state on retry or is denied by the rules.
  await db.runTransaction((tx) async {
    final visit = (await tx.get(appointment)).data();
    if (visit == null) throw StateError('The appointment is missing.');
    tx.set(
      prescription,
      draft.toRecord(
        appointmentId: appointmentId,
        doctorId: doctorId,
        visit: visit,
      ),
    );
    tx.update(appointment, {
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
    });
  });
}

// Use the same Indian calendar date on every device.
String issuedOn(dynamic time) {
  if (time is! Timestamp) return 'Date unavailable';
  final date = time.toDate().toUtc().add(const Duration(hours: 5, minutes: 30));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return "${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}";
}
