import 'package:flutter/material.dart';
import '../../ui/history_list.dart';

class DoctorHistoryPage extends StatelessWidget {
  const DoctorHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => const HistoryList(forDoctor: true);
}
