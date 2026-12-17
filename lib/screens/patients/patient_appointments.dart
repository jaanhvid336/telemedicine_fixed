import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../ui/app_theme.dart';
import '../../ui/clinic_widgets.dart';
import 'chat.dart';
import 'reschedule_appointment.dart';

class PatientAppointments extends StatelessWidget {
  const PatientAppointments({super.key, this.bookingForm});

  final Widget? bookingForm;

  Future<void> _delete(
    BuildContext context,
    DocumentReference reference,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete appointment?'),
        content: const Text(
          'This removes the appointment from both schedules.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CareColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await reference.delete();
    } on FirebaseException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete this appointment.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final patientUid = FirebaseAuth.instance.currentUser!.uid;
    final list = StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('patientId', isEqualTo: patientUid)
          .snapshots(),
      builder: (context, snapshot) {
        final docs =
            snapshot.data?.docs.toList() ??
            <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        docs.sort((a, b) {
          final first = a.data()['createdAt'];
          final second = b.data()['createdAt'];
          return first is Timestamp && second is Timestamp
              ? second.compareTo(first)
              : 0;
        });
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: 1 + (docs.isEmpty ? 1 : docs.length),
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (bookingForm != null) ...[
                    bookingForm!,
                    const SizedBox(height: 24),
                  ],
                  Text(
                    'My appointments',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              );
            }
            if (snapshot.hasError) {
              return const CareNotice('Unable to load appointments.');
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            if (docs.isEmpty) {
              return const CareNotice(
                'No appointments yet.',
                icon: Icons.event_available_outlined,
              );
            }
            final doc = docs[index - 1];
            final data = doc.data();
            final status = data['status']?.toString() ?? 'upcoming';
            final name = data['doctorName']?.toString() ?? 'Doctor';
            return AppointmentCard(
              name: name,
              status: status,
              date: data['date']?.toString() ?? 'Date not set',
              time: data['time']?.toString() ?? 'Time not set',
              actions: [
                if (status == 'accepted' || status == 'completed')
                  FilledButton.icon(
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
                    label: const Text('Chat'),
                    icon: const Icon(Icons.chat_bubble_outline),
                  ),
                if (status == 'postponed')
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Reschedule'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RescheduleAppointmentPage(
                          appointmentId: doc.id,
                          doctorId: data['doctorId'] ?? '',
                          doctorName: name,
                        ),
                      ),
                    ),
                  ),
                if (const {
                  'upcoming',
                  'postponed',
                  'rejected',
                }.contains(status))
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: CareColors.danger,
                    ),
                    onPressed: () => _delete(context, doc.reference),
                    label: const Text('Delete'),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            );
          },
        );
      },
    );
    return bookingForm == null
        ? Scaffold(
            appBar: AppBar(title: const Text('Appointments')),
            body: list,
          )
        : list;
  }
}
