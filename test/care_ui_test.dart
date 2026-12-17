import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telemedicine_fixed/screens/patients/video_call.dart';
import 'package:telemedicine_fixed/ui/account_form.dart';
import 'package:telemedicine_fixed/ui/app_theme.dart';
import 'package:telemedicine_fixed/ui/care_home.dart';
import 'package:telemedicine_fixed/ui/clinic_widgets.dart';

void main() {
  testWidgets('Appointment statuses and controls fit a narrow display', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var accepted = false;
    for (final entry in const {
      'upcoming': 'Pending',
      'accepted': 'Accepted',
      'postponed': 'Postponed',
      'completed': 'Completed',
      'rejected': 'Rejected',
    }.entries) {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AppointmentCard(
                name: 'Doctor with an unusually long name for testing',
                date: '14-12-2026',
                time: '14:00',
                status: entry.key,
                actions: [
                  FilledButton(
                    onPressed: () => accepted = true,
                    child: const Text('Accept'),
                  ),
                  OutlinedButton(
                    onPressed: () {},
                    child: const Text('Postpone'),
                  ),
                  TextButton(onPressed: () {}, child: const Text('Reject')),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Accept'));
    expect(accepted, isTrue);
  });

  testWidgets(
    'Patient navigation preserves typed data across tabs and resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: CareHome(
            name: 'Sample patient',
            onLogout: () {},
            pages: const [TextField(), Text('Rx screen'), Text('Past visits')],
          ),
        ),
      );
      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Keep this');
      await tester.tap(find.byIcon(Icons.receipt_long_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Rx screen'), findsOneWidget);
      tester.view.physicalSize = const Size(1280, 720);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('Rx screen'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Keep this'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Doctor can open profile and logout from the account menu', (
    tester,
  ) async {
    var edited = false;
    var loggedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: CareHome(
          name: 'Sample doctor',
          onProfile: () => edited = true,
          onLogout: () => loggedOut = true,
          pages: const [Text('Queue'), Text('Prescription'), Text('History')],
        ),
      ),
    );
    for (final label in ['Edit profile', 'Log out']) {
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(edited && loggedOut, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Account forms scroll and the call page stays contact only', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 410);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: AccountForm(
          title: 'Create account',
          submitLabel: 'Register',
          onSubmit: () {},
          loading: false,
          error: 'Check the fields.',
          fields: const [TextField(), TextField(), TextField(), TextField()],
          otherAction: const Text('Back to login'),
        ),
      ),
    );
    expect(find.byType(SingleChildScrollView), findsWidgets);
    await tester.ensureVisible(find.text('Register'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: const VideoCallPage(phoneNo: '0000000000'),
      ),
    );
    expect(find.text('0000000000'), findsOneWidget);
    expect(find.textContaining('not available'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
