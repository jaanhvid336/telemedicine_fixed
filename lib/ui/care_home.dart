import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Common navigation for patient and doctor, keeping the active tab on resize.
class CareHome extends StatefulWidget {
  const CareHome({
    super.key,
    required this.name,
    required this.pages,
    required this.onLogout,
    this.onProfile,
  }) : assert(pages.length == 3);

  final String name;
  final List<Widget> pages;
  final VoidCallback onLogout;
  final VoidCallback? onProfile;

  @override
  State<CareHome> createState() => _CareHomeState();
}

class _CareHomeState extends State<CareHome> {
  int _selected = 0;
  final _visited = <int>{0};

  void _select(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selected = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.onProfile != null;
    final role = doctor ? 'Doctor' : 'Patient';
    final tabs = [
      (
        doctor ? 'Patients' : 'Appointments',
        doctor ? Icons.people_outline : Icons.calendar_today_outlined,
      ),
      ('Prescriptions', Icons.receipt_long_outlined),
      ('History', Icons.history_rounded),
    ];
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 840;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            const Icon(
              Icons.health_and_safety_outlined,
              color: CareColors.mint,
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tabs[_selected].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    widget.name.trim().isEmpty
                        ? role
                        : '$role  ·  ${widget.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: CareColors.mint,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined, size: 28),
            onSelected: (value) {
              if (value == 'profile') {
                widget.onProfile?.call();
              } else if (value == 'logout') {
                widget.onLogout();
              }
            },
            itemBuilder: (_) => [
              if (doctor)
                const PopupMenuItem(
                  value: 'profile',
                  child: Text('Edit profile'),
                ),
              const PopupMenuItem(value: 'logout', child: Text('Log out')),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                scrollable: true,
                extended: width >= 1100,
                labelType: width >= 1100
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                selectedIndex: _selected,
                onDestinationSelected: _select,
                destinations: [
                  for (final tab in tabs)
                    NavigationRailDestination(
                      icon: Icon(tab.$2),
                      label: Text(tab.$1),
                    ),
                ],
              ),
            Expanded(
              key: const ValueKey('tab-content'),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: IndexedStack(
                    index: _selected,
                    sizing: StackFit.expand,
                    children: [
                      for (int i = 0; i < widget.pages.length; i++)
                        TickerMode(
                          enabled: i == _selected,
                          child: _visited.contains(i)
                              ? widget.pages[i]
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _selected,
              onDestinationSelected: _select,
              destinations: [
                for (final tab in tabs)
                  NavigationDestination(
                    icon: Icon(tab.$2),
                    label: width >= 370
                        ? tab.$1
                        : switch (tab.$1) {
                            'Appointments' => 'Visits',
                            'Prescriptions' => 'Rx',
                            _ => tab.$1,
                          },
                    tooltip: tab.$1,
                  ),
              ],
            ),
    );
  }
}
