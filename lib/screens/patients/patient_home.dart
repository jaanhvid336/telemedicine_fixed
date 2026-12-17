import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../ui/care_home.dart';

import 'book_appointment.dart';
import 'patient_prescriptions.dart';
import 'patient_history.dart';

class PatientHome extends StatefulWidget {
  const PatientHome({super.key});

  @override
  State<PatientHome> createState() => _PatientHomeState();
}

class _PatientHomeState extends State<PatientHome> {
  String patientName = '';

  final List<Widget> pages = const [
    BookAppointment(),
    PatientPrescriptions(),
    PatientHistoryPage(),
  ];

  @override
  void initState() {
    super.initState();
    _loadPatientName();
  }

  Future<void> _loadPatientName() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();

    if (mounted && doc.exists) {
      setState(() {
        patientName = doc.data()?['name'] ?? 'Patient';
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
    return CareHome(name: patientName, pages: pages, onLogout: _logout);
  }
}
