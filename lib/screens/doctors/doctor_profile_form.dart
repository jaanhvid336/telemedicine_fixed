import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DoctorProfileForm extends StatefulWidget {
  const DoctorProfileForm({super.key});

  @override
  State<DoctorProfileForm> createState() => _DoctorProfileFormState();
}

class _DoctorProfileFormState extends State<DoctorProfileForm> {
  final phoneController = TextEditingController();
  final degreeController = TextEditingController();
  final experienceController = TextEditingController();
  final specialityController = TextEditingController();

  String doctorName = '';

  bool loading = true;
  bool saving = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    phoneController.dispose();
    degreeController.dispose();
    experienceController.dispose();
    specialityController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    try {
      final result = await Future.wait([
        db.collection('users').doc(uid).get(),
        db.collection('doctor_profile').doc(uid).get(),
      ]);
      if (!mounted) return;
      doctorName = result.first.data()?['name']?.toString() ?? '';
      final profile = result.last.data();
      phoneController.text = profile?['phone']?.toString() ?? '';
      degreeController.text = profile?['degree']?.toString() ?? '';
      experienceController.text = profile?['experience']?.toString() ?? '';
      specialityController.text = profile?['speciality']?.toString() ?? '';
      setState(() {
        loading = false;
        failed = doctorName.trim().isEmpty;
      });
    } on FirebaseException {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> saveProfile() async {
    if (loading || saving || failed) return;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final fields = {
      'phone': phoneController.text.trim(),
      'degree': degreeController.text.trim(),
      'experience': experienceController.text.trim(),
      'speciality': specialityController.text.trim(),
    };
    if (fields.values.any((value) => value.length > 200)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use up to 200 characters per field.')),
      );
      return;
    }
    setState(() => saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('doctor_profile')
          .doc(uid)
          .set({
            'uid': uid,
            'name': doctorName,
            ...fields,
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
      Navigator.pop(context);
    } on FirebaseException {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your profile. Please retry.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor profile')),
      body: SafeArea(
        child: Center(
          child: loading
              ? const CircularProgressIndicator()
              : failed
              ? TextButton(
                  onPressed: () {
                    setState(() => loading = true);
                    _loadProfile();
                  },
                  child: const Text('Could not load your profile. Retry'),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              doctorName,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: phoneController,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Phone',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: degreeController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Degree',
                                prefixIcon: Icon(Icons.school_outlined),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: experienceController,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Experience (years)',
                                prefixIcon: Icon(Icons.work_outline),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: specialityController,
                              decoration: const InputDecoration(
                                labelText: 'Speciality',
                                prefixIcon: Icon(
                                  Icons.medical_services_outlined,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: saving ? null : saveProfile,
                              child: Text(saving ? 'Saving…' : 'Save profile'),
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
