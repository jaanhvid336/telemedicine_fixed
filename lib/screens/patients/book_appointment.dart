import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../ui/clinic_widgets.dart';
import 'patient_appointments.dart';

class BookAppointment extends StatelessWidget {
  const BookAppointment({super.key});

  @override
  Widget build(BuildContext context) {
    return const PatientAppointments(bookingForm: _BookingForm());
  }
}

class _BookingForm extends StatefulWidget {
  const _BookingForm();

  @override
  State<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<_BookingForm>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String? doctorId;
  String? doctorName;
  DateTime? selectedDate;
  TimeOfDay? selectedTime;
  bool saving = false;

  final user = FirebaseAuth.instance.currentUser!;
  final doctors = FirebaseFirestore.instance
      .collection('doctor_profile')
      .snapshots();

  Future<void> pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate != null && selectedDate!.isAfter(now)
          ? selectedDate
          : now,
      firstDate: now,
      lastDate: DateTime(2100),
    );
    if (!mounted || date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: selectedTime ?? TimeOfDay.now(),
    );
    if (!mounted || time == null) return;

    setState(() {
      selectedDate = date;
      selectedTime = time;
    });
  }

  Future<void> confirmAppointment() async {
    final date = selectedDate;
    final time = selectedTime;
    if (saving || doctorId == null || date == null || time == null) return;
    final requested = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final messenger = ScaffoldMessenger.of(context);
    if (!requested.isAfter(DateTime.now())) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Choose a time in the future.')),
      );
      return;
    }

    setState(() => saving = true);
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!mounted) return;
      await FirebaseFirestore.instance.collection('appointments').add({
        'patientId': user.uid,
        'patientName': profile.data()?['name'] ?? 'Patient',
        'doctorId': doctorId,
        'doctorName': doctorName,
        'date': '${date.day}-${date.month}-${date.year}',
        'time': "${time.hour}:${time.minute.toString().padLeft(2, '0')}",
        'status': 'upcoming',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() {
        selectedDate = null;
        selectedTime = null;
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Appointment requested.')),
      );
    } on FirebaseException {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Could not request this appointment. Please retry.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final date = selectedDate;
    final time = selectedTime;
    final hasSlot = date != null && time != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Book an appointment',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: doctors,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const CareNotice('Unable to load doctors right now.');
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final profiles = <String, Map<String, dynamic>>{};
                for (final doc in snapshot.data!.docs) {
                  final uid = doc.data()['uid'];
                  if (uid is String && uid == doc.id) {
                    profiles[uid] = doc.data();
                  }
                }
                if (profiles.isEmpty) {
                  return const CareNotice('No doctors are available yet.');
                }
                final selected = profiles.containsKey(doctorId)
                    ? doctorId
                    : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey(selected),
                      initialValue: selected,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Doctor',
                        prefixIcon: Icon(Icons.medical_services_outlined),
                      ),
                      items: [
                        for (final profile in profiles.entries)
                          DropdownMenuItem(
                            value: profile.key,
                            child: Text(
                              _label(profile.value),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: saving
                          ? null
                          : (value) {
                              final data = profiles[value];
                              if (data == null) return;
                              setState(() {
                                doctorId = value;
                                doctorName = _name(data);
                              });
                            },
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        hasSlot
                            ? '${MaterialLocalizations.of(context).formatMediumDate(date)}  ·  ${time.format(context)}'
                            : 'Choose date and time',
                      ),
                      onPressed: saving ? null : pickDateTime,
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: !saving && selected != null && hasSlot
                          ? confirmAppointment
                          : null,
                      child: Text(
                        saving ? 'Requesting…' : 'Request appointment',
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _name(Map<String, dynamic> data) {
    final name = data['name']?.toString() ?? '';
    return name.trim().isNotEmpty
        ? name
        : data['doctorName']?.toString() ?? 'Doctor';
  }

  String _label(Map<String, dynamic> data) {
    final name = _name(data);
    final speciality = data['speciality']?.toString().trim() ?? '';
    return speciality.isEmpty ? name.toString() : '$name · $speciality';
  }
}
