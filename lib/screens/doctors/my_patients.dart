import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../ui/app_theme.dart';
import '../../ui/clinic_widgets.dart';
import '../patients/chat.dart';

class MyPatientsPage extends StatelessWidget {
  const MyPatientsPage({super.key});

  Future<void> _setStatus(
    BuildContext context,
    DocumentReference ref,
    String status,
  ) async {
    try {
      await ref.update({'status': status});
    } on FirebaseException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update this appointment. Please retry.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctorId = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: doctorId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: CareNotice('Unable to load appointments.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs.toList();
        if (docs.isEmpty) {
          return const Center(
            child: CareNotice(
              'No patient appointments yet.',
              icon: Icons.event_note,
            ),
          );
        }
        // Surface requests that need a decision before completed consultations.
        const priority = {'upcoming': 0, 'accepted': 1, 'postponed': 2};
        docs.sort((a, b) {
          final rank = (priority[a.data()['status']] ?? 3).compareTo(
            priority[b.data()['status']] ?? 3,
          );
          if (rank != 0) return rank;
          final first = a.data()['createdAt'];
          final second = b.data()['createdAt'];
          return first is Timestamp && second is Timestamp
              ? second.compareTo(first)
              : 0;
        });
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          itemCount: docs.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Text(
                'Appointment queue',
                style: Theme.of(context).textTheme.titleLarge,
              );
            }
            final doc = docs[index - 1];
            final data = doc.data();
            final status = data['status']?.toString() ?? 'upcoming';
            final patientName = data['patientName']?.toString().trim() ?? '';
            final name = patientName.isEmpty ? 'Patient' : patientName;
            return AppointmentCard(
              name: name,
              status: status,
              date: data['date']?.toString() ?? 'Date not set',
              time: data['time']?.toString() ?? 'Time not set',
              actions: [
                if (status == 'upcoming') ...[
                  FilledButton.icon(
                    onPressed: () =>
                        _setStatus(context, doc.reference, 'accepted'),
                    icon: const Icon(Icons.check),
                    label: const Text('Accept'),
                  ),
                  OutlinedButton(
                    onPressed: () =>
                        _setStatus(context, doc.reference, 'postponed'),
                    child: const Text('Postpone'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: CareColors.danger,
                    ),
                    onPressed: () =>
                        _setStatus(context, doc.reference, 'rejected'),
                    child: const Text('Reject'),
                  ),
                ],
                if (status == 'accepted' || status == 'completed')
                  FilledButton.icon(
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Chat'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatPage(
                          appointmentId: doc.id,
                          otherUserName: name,
                          isAccepted: true,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
