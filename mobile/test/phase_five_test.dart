import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholarshipscout/models/deadline.dart';
import 'package:scholarshipscout/screens/tracker.dart';
import 'package:scholarshipscout/services/applications.dart';
import 'package:scholarshipscout/services/reminders.dart';
// The existing shared_preferences plugin supplies its in-memory test platform.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:timezone/timezone.dart' as tz;

const url = 'https://example.edu/scholarship';
Map<String, dynamic> scholarship({
  String date = '2027-01-05',
  String status = 'confirmed',
  String? time = '16:00',
  String? zone = 'Asia/Karachi',
  String precision = 'minute',
  String source = url,
}) => {
  'title': 'Example scholarship',
  'officialUrl': url,
  'sourceUrls': [url],
  'verificationStatus': 'partial',
  'isActive': true,
  'applicationCycle': '2027',
  'deadline': {
    'status': status,
    'date': date,
    'time': time,
    'timezone': zone,
    'precision': precision,
    'source': source,
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeDeadlineZones);
  test('Verified minute deadline is converted from the published timezone', () {
    final deadline = verifiedDeadline(scholarship())!;
    expect(deadline.instant, DateTime.utc(2027, 1, 5, 11));
    final now = DateTime.utc(2026, 12, 26);
    final location = tz.getLocation('Asia/Karachi');
    final reminder = deadline.reminderTime(
      days: 3,
      hour: 9,
      minute: 30,
      location: location,
      now: now,
    )!;
    expect(reminder.toUtc(), DateTime.utc(2027, 1, 2, 4, 30));
    expect(
      deadline.reminderTime(
        days: 7,
        hour: 9,
        minute: 30,
        location: location,
        now: DateTime.utc(2027, 1, 1),
      ),
      isNull,
    );
  });
  test(
    'Unknown, malformed, unverified and unsourced deadlines cannot schedule',
    () {
      for (final record in [
        scholarship(status: 'unknown'),
        scholarship(status: 'closed'),
        scholarship(date: '2027-02-31'),
        scholarship(zone: 'Unknown/Zone'),
        scholarship(time: '25:00'),
        scholarship(source: 'https://other.edu/'),
        {...scholarship(), 'verificationStatus': 'unverified'},
        {...scholarship(), 'isActive': false},
      ]) {
        expect(verifiedDeadline(record), isNull);
      }
      expect(
        verifiedDeadline(scholarship())!.isFuture(DateTime.utc(2027, 1, 5, 11)),
        isFalse,
      );
    },
  );
  test('Date-only deadlines retain calendar date and require an independent future reminder', () {
    final deadline = verifiedDeadline(
      scholarship(time: null, zone: null, precision: 'date'),
    )!;
    expect(deadline.instant, isNull);
    final location = tz.getLocation('America/New_York');
    final reminder = deadline.reminderTime(
      days: 1,
      hour: 8,
      minute: 0,
      location: location,
      now: DateTime.utc(2026, 12, 26),
    )!;
    expect(reminder.toUtc(), DateTime.utc(2027, 1, 4, 13));
    expect(
      deadline.reminderTime(
        days: 0,
        hour: 8,
        minute: 0,
        location: location,
        now: DateTime.utc(2026, 12, 26),
      ),
      isNull,
    );
    expect(deadline.isFuture(DateTime(2027, 1, 5)), isFalse);
  });
  test('Dashboard counts real application states and orders only eligible deadlines', () {
    final apps = {
      'first': {'status': 'Saved'},
      'second': {'status': 'Preparing'},
      'done': {'status': 'Submitted'},
      'unknown': {'status': 'Saved'},
      'missing': {'status': 'Rejected'},
    };
    final catalog = {
      'first': scholarship(date: '2027-01-05'),
      'second': scholarship(date: '2027-01-02'),
      'done': scholarship(date: '2027-01-01'),
      'unknown': scholarship(status: 'unknown'),
    };
    expect(applicationCounts(apps.values), {
      'Saved': 2,
      'Preparing': 1,
      'Submitted': 1,
      'Accepted': 0,
      'Rejected': 1,
    });
    expect(upcomingApplicationIds(apps, catalog, DateTime.utc(2026, 12, 26)), [
      'second',
      'first',
    ]);
  });
  test('Local reminders are scoped per user and removed on cancellation and reconciliation', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    final deadline = verifiedDeadline(scholarship(date: '2099-01-05'))!;
    final reminder = LocalReminder(
      id: 1,
      sid: 'test',
      when: DateTime.utc(2099, 1, 1),
      zone: 'Asia/Karachi',
      deadlineSignature: deadline.signature,
    );
    SharedPreferencesAsyncPlatform
        .instance = InMemorySharedPreferencesAsync.withData({
      'scout.reminder.owner.test': jsonEncode(reminder.toJson()),
      'scout.reminder.other.test': jsonEncode({...reminder.toJson(), 'id': 2}),
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final service = ReminderService();
    expect((await service.load('owner'))['test']!.id, 1);
    expect(
      await service.reconcile(
        'owner',
        {
          'test': {'status': 'Saved'},
        },
        {'test': scholarship(date: '2099-01-05')},
      ),
      isFalse,
    );
    expect(
      await service.reconcile(
        'owner',
        {
          'test': {'status': 'Submitted'},
        },
        {'test': scholarship(date: '2099-01-05')},
      ),
      isTrue,
    );
    expect(await service.load('owner'), isEmpty);
    expect(await service.load('other'), hasLength(1));
    await service.cancelForUser('other');
    expect(await service.load('other'), isEmpty);
  });
  test('Android permission denial is reported and local cancellation invokes plugin', () async {
    final oldPrefs = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() {
      SharedPreferencesAsyncPlatform.instance = oldPrefs;
      debugDefaultTargetPlatformOverride = null;
    });
    final reminder = LocalReminder(
      id: 12,
      sid: 'test',
      when: DateTime.utc(2099),
      zone: 'Asia/Karachi',
      deadlineSignature: 'test',
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'scout.reminder.owner.test': jsonEncode(reminder.toJson()),
        });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];
    var approved = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'areNotificationsEnabled' => false,
        'requestNotificationsPermission' => approved,
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final service = ReminderService();
    await expectLater(service.requireAndroidPermission(), throwsStateError);
    expect(
      calls.map((call) => call.method),
      contains('requestNotificationsPermission'),
    );
    expect(calls.map((call) => call.method), isNot(contains('zonedSchedule')));
    approved = true;
    await service.requireAndroidPermission();
    await service.cancel('owner', 'test');
    expect(
      calls.where((call) => call.method == 'cancel').single.arguments['id'],
      12,
    );
    expect(await service.load('owner'), isEmpty);
  });
  testWidgets(
    'Tracker shows saved applications and dashboard statistics at mobile width',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const uid = 'student';
      final first = scholarship(date: '2099-01-05');
      final reminder = LocalReminder(
        id: 3,
        sid: 'first',
        when: DateTime.now().subtract(const Duration(minutes: 1)),
        zone: 'Asia/Karachi',
        deadlineSignature: verifiedDeadline(first)!.signature,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            applicationsProvider(uid).overrideWith(
              (ref) => Stream.value((
                records: <String, Map<String, dynamic>>{
                  'first': {'status': 'Saved'},
                  'second': {'status': 'Submitted'},
                },
                confirmed: true,
              )),
            ),
            trackedCatalogProvider(uid).overrideWith(
              (ref) => Stream.value((
                records: <String, Map<String, dynamic>>{
                  'first': first,
                  'second': {
                    ...scholarship(date: '2099-01-01'),
                    'title': 'Submitted scholarship',
                  },
                },
                confirmed: true,
              )),
            ),
            reminderProvider(uid)
                .overrideWith((ref) async => {'first': reminder}),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ApplicationOverview(uid: uid, dashboard: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 total'), findsOneWidget);
      expect(find.text('Saved 1'), findsOneWidget);
      expect(find.text('Example scholarship'), findsOneWidget);
      expect(find.text('Reminder due: Example scholarship'), findsOneWidget);
      expect(find.text('Submitted scholarship'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
