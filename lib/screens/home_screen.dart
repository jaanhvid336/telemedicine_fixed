import 'package:flutter/material.dart';

import 'doctors/doctor_home.dart';
import 'patients/patient_home.dart';

// Retain the older entry point without a second, disconnected dashboard.
class HomeScreen extends StatelessWidget {
  final String role;
  const HomeScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    return role.toLowerCase() == 'doctor'
        ? const DoctorHome()
        : const PatientHome();
  }
}
