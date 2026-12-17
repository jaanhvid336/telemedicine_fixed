import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/patients/patient_prescriptions.dart';
import '../services/prescriptions.dart';
import 'app_theme.dart';
import 'clinic_widgets.dart';

class HistoryList extends StatelessWidget {
  const HistoryList({super.key, required this.forDoctor});

  final bool forDoctor;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('prescriptions')
          .where(forDoctor ? 'doctorId' : 'patientId', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: CareNotice('Unable to load consultation history.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: CareNotice(
              'No consultations yet.',
              icon: Icons.history_rounded,
            ),
          );
        }
        return ListView.separated(
          itemCount: docs.length,
          padding: const EdgeInsets.all(16),
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            if (forDoctor) {
              return PrescriptionCard(
                key: ValueKey(docs[index].id),
                id: docs[index].id,
                record: data,
                forDoctor: true,
              );
            }
            final name = data['doctorName'] ?? 'Doctor';
            final stamp = data['createdAt'];
            final text = Theme.of(context).textTheme;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(name.toString(), style: text.titleMedium),
                    if (stamp is Timestamp)
                      Text(
                        issuedOn(stamp),
                        style: text.bodyMedium?.copyWith(
                          color: CareColors.teal,
                        ),
                      ),
                    const Divider(height: 26),
                    for (final row in [
                      ('Diagnosis', data['disease'] ?? 'Not recorded'),
                      ('Medicines', data['medicines'] ?? 'Not recorded'),
                      ('Dosage', data['dosage'] ?? 'Not recorded'),
                      (
                        'Consultation fee',
                        data['fee'] == null
                            ? 'Not recorded'
                            : '₹${data['fee']}',
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${row.$1}: ',
                                style: const TextStyle(
                                  color: CareColors.slate,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextSpan(text: row.$2.toString()),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
