import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/prescriptions.dart';
import '../../ui/app_theme.dart';
import '../../ui/clinic_widgets.dart';

class DoctorPrescriptionsPage extends StatelessWidget {
  const DoctorPrescriptionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const CareNotice('Sign in to continue.');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: user.uid)
          .where('status', isEqualTo: 'accepted')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: CareNotice('Could not load accepted appointments.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final choices = {
          for (final doc in snapshot.data!.docs)
            doc.id:
                "${doc.data()['patientName'] ?? 'Patient'}  ·  ${doc.data()['date'] ?? ''}  ${doc.data()['time'] ?? ''}",
        };
        return PrescriptionForm(choices: choices, onSave: savePrescription);
      },
    );
  }
}

class PrescriptionForm extends StatefulWidget {
  const PrescriptionForm({
    super.key,
    required this.choices,
    required this.onSave,
  });
  final Map<String, String> choices;
  final Future<void> Function(String, PrescriptionDraft) onSave;

  @override
  State<PrescriptionForm> createState() => _PrescriptionFormState();
}

class _PrescriptionFormState extends State<PrescriptionForm> {
  final _form = GlobalKey<FormState>();
  final _diagnosis = TextEditingController();
  final _medicines = TextEditingController();
  final _dosage = TextEditingController();
  final _fee = TextEditingController();
  bool _saving = false;
  String? _appointment;

  @override
  void dispose() {
    for (final controller in [_diagnosis, _medicines, _dosage, _fee]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _clear() {
    for (final controller in [_diagnosis, _medicines, _dosage, _fee]) {
      controller.clear();
    }
  }

  @override
  void didUpdateWidget(PrescriptionForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_appointment != null && !widget.choices.containsKey(_appointment)) {
      _appointment = null;
      _clear();
    }
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    final id = _appointment;
    if (id == null || !widget.choices.containsKey(id)) return;
    final draft = PrescriptionDraft(
      diagnosis: _diagnosis.text,
      medicines: _medicines.text,
      dosage: _dosage.text,
      fee: _fee.text,
    );
    setState(() => _saving = true);
    try {
      await widget.onSave(id, draft);
      if (!mounted) return;
      _clear();
      _form.currentState?.reset();
      setState(() => _appointment = null);
      _notify('Prescription saved. The patient can save an image copy.');
    } on StateError {
      if (mounted) {
        _notify('This appointment is no longer available. Check its details.');
      }
    } catch (_) {
      if (mounted) {
        _notify('Could not save. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _clinical(
    String label,
    TextEditingController controller,
    int limit,
    String hint,
  ) {
    return TextFormField(
      controller: controller,
      minLines: 2,
      maxLines: 5,
      enableSuggestions: false,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
      ),
      validator: (text) => validateClinicalText(text, limit),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.choices.isEmpty) {
      return const Center(
        child: CareNotice(
          'Accept an appointment to write a prescription.',
          icon: Icons.event_available_outlined,
        ),
      );
    }
    final theme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Text('New prescription', style: theme.headlineSmall),
        const SizedBox(height: 14),
        AbsorbPointer(
          absorbing: _saving,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey(_appointment),
                      initialValue: _appointment,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Accepted appointment',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      items: [
                        for (final row in widget.choices.entries)
                          DropdownMenuItem(
                            value: row.key,
                            child: Text(
                              row.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (id) {
                        if (_appointment != null && id != _appointment) {
                          _clear();
                        }
                        setState(() => _appointment = id);
                      },
                      validator: (id) =>
                          id == null ? 'Select an appointment.' : null,
                    ),
                    if (_appointment != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.choices[_appointment]!,
                        style: theme.bodyMedium?.copyWith(
                          color: CareColors.teal,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _clinical(
                      'Diagnosis',
                      _diagnosis,
                      1000,
                      'Clinical assessment',
                    ),
                    const SizedBox(height: 16),
                    _clinical(
                      'Medicines',
                      _medicines,
                      2000,
                      'One medicine per line',
                    ),
                    const SizedBox(height: 16),
                    _clinical(
                      'Dosage',
                      _dosage,
                      2000,
                      'Match each medicine with its instructions',
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _fee,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Consultation fee',
                        prefixText: '₹ ',
                      ),
                      validator: validateFee,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Saving completes the appointment. Check the patient and details first.',
                      style: theme.bodyMedium?.copyWith(
                        color: CareColors.slate,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(_saving ? 'Saving…' : 'Save prescription'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
