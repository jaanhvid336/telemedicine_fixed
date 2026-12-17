import 'package:flutter/material.dart';
import 'app_theme.dart';

class CareNotice extends StatelessWidget {
  const CareNotice(this.text, {super.key, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32, color: CareColors.teal),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class AppointmentCard extends StatelessWidget {
  const AppointmentCard({
    super.key,
    required this.name,
    required this.date,
    required this.time,
    required this.status,
    required this.actions,
  });

  final String name;
  final String date;
  final String time;
  final String status;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (label, icon, color, background) = switch (status) {
      'accepted' => (
        'Accepted',
        Icons.check_circle_outline,
        CareColors.teal,
        CareColors.mint,
      ),
      'completed' => (
        'Completed',
        Icons.done_all,
        CareColors.navy,
        const Color(0xFFE7EDF4),
      ),
      'rejected' => (
        'Rejected',
        Icons.cancel_outlined,
        CareColors.danger,
        const Color(0xFFFFEBEA),
      ),
      'postponed' => (
        'Postponed',
        Icons.update,
        const Color(0xFF805200),
        const Color(0xFFFFF2D1),
      ),
      'upcoming' => (
        'Pending',
        Icons.schedule,
        CareColors.navy,
        const Color(0xFFE5F0FA),
      ),
      _ => (
        status.isEmpty ? 'Unknown' : status,
        Icons.info_outline,
        CareColors.slate,
        CareColors.canvas,
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(name, style: text.titleMedium),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16, color: color),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          label,
                          style: text.labelMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 6,
              children: [
                _Detail(Icons.calendar_month_outlined, date),
                _Detail(Icons.access_time_rounded, time),
              ],
            ),
            if (actions.isNotEmpty) ...[
              const Divider(height: 28),
              Wrap(spacing: 10, runSpacing: 6, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.icon, this.value);
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: CareColors.teal),
        const SizedBox(width: 7),
        Flexible(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
