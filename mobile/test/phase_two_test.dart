import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scholarshipscout/providers/session.dart';
import 'package:scholarshipscout/screens/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholarshipscout/main.dart';
import 'package:scholarshipscout/screens/auth.dart';

void main() {
  testWidgets(
    'A returning student can view and edit the saved profile on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final provider = profileProvider('widget-student');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            provider.overrideWith(
              (ref) => Stream.value({
                'profileCompleted': true,
                'fullName': 'Test Student',
                'nationality': 'Pakistani',
                'currentEducationLevel': 'Secondary school',
                'targetDegree': 'PhD',
                'fieldOfStudy': 'Computing',
              }),
            ),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (_, ref, _) => ref.watch(provider).hasValue
                  ? const ProfileScreen(uid: 'widget-student')
                  : const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your profile'), findsOneWidget);
      await tester.ensureVisible(find.text('Edit profile'));
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      expect(find.text('Save profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  test('Session gates protect home and route returning students', () {
    String? gate(
      String path, {
      bool waiting = false,
      bool error = false,
      bool signedIn = false,
      bool complete = false,
    }) => sessionRedirect(
      path,
      waiting: waiting,
      error: error,
      signedIn: signedIn,
      complete: complete,
    );
    expect(gate('/home'), '/login');
    expect(gate('/home', waiting: true), '/loading');
    expect(gate('/home', error: true), '/connection');
    expect(gate('/home', signedIn: true), '/profile');
    expect(gate('/login', signedIn: true, complete: true), '/home');
    expect(gate('/profile', signedIn: true, complete: true), isNull);
  });
  testWidgets('Auth form validates registration and toggles visibility', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.tap(find.text('Create an account'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).last, '123');
    await tester.tap(find.text('Register'));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });
}
