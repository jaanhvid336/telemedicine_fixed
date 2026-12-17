import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RescheduleAppointmentPage extends StatefulWidget {
  const RescheduleAppointmentPage({
    super.key,
    required this.appointmentId,
    required this.doctorId,
    this.doctorName = 'Doctor',
  });

  final String appointmentId;
  final String doctorId;
  final String doctorName;

  @override
  State<RescheduleAppointmentPage> createState() =>
      _RescheduleAppointmentPageState();
}

class _RescheduleAppointmentPageState extends State<RescheduleAppointmentPage> {
  DateTime? selectedDate;
  TimeOfDay? selectedTime;
  bool saving = false;

  Future<void> saveChanges() async {
    final date = selectedDate;
    final time = selectedTime;
    if (date == null || time == null || saving) return;
    final slot = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!slot.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a time in the future.')),
      );
      return;
    }

    setState(() => saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.appointmentId)
          .update({
            'date': '${date.day}-${date.month}-${date.year}',
            'time': "${time.hour}:${time.minute.toString().padLeft(2, '0')}",
            'status': 'upcoming',
          });
      if (mounted) Navigator.pop(context);
    } on FirebaseException {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not reschedule. Check the appointment status.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reschedule')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.doctorName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text('Request a new appointment time.'),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                final now = DateTime.now();
                                final date = await showDatePicker(
                                  context: context,
                                  firstDate: now,
                                  lastDate: DateTime(2100),
                                );
                                if (mounted && date != null) {
                                  setState(() => selectedDate = date);
                                }
                              },
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          selectedDate == null
                              ? 'Select date'
                              : MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(selectedDate!),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: selectedTime ?? TimeOfDay.now(),
                                );
                                if (mounted && time != null) {
                                  setState(() => selectedTime = time);
                                }
                              },
                        icon: const Icon(Icons.schedule),
                        label: Text(
                          selectedTime?.format(context) ?? 'Select time',
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed:
                            saving ||
                                selectedDate == null ||
                                selectedTime == null
                            ? null
                            : saveChanges,
                        child: Text(
                          saving ? 'Requesting…' : 'Request new time',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
