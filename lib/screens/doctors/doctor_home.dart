import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../ui/care_home.dart';

import 'my_patients.dart';
import 'doctor_profile_form.dart';
import 'doctor_prescriptions.dart';
import 'patient_data.dart';

class DoctorHome extends StatefulWidget {
  const DoctorHome({super.key});

  @override
  State<DoctorHome> createState() => _DoctorHomeState();
}

class _DoctorHomeState extends State<DoctorHome> {
  String doctorName = '';

  final List<Widget> pages = const [
    MyPatientsPage(),
    DoctorPrescriptionsPage(),
    DoctorHistoryPage(),
  ];

  @override
  void initState() {
    super.initState();
    _loadDoctorName();
  }

  Future<void> _loadDoctorName() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();

    if (mounted && doc.exists) {
      setState(() {
        doctorName = doc.data()?['name'] ?? 'Doctor';
      });
    }
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return CareHome(
      name: doctorName,
      pages: pages,
      onLogout: _logout,
      onProfile: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const DoctorProfileForm()),
      ),
    );
  }
}
