import 'package:flutter/material.dart';
import '../../ui/history_list.dart';

class PatientHistoryPage extends StatelessWidget {
  const PatientHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => const HistoryList(forDoctor: false);
}
