import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/deadline.dart';
import 'applications.dart';

class LocalReminder {
  const LocalReminder({
    required this.id,
    required this.sid,
    required this.when,
    required this.zone,
    required this.deadlineSignature,
    this.scheduled = true,
  });
  final int id;
  final String sid;
  final DateTime when;
  final String zone;
  final String deadlineSignature;
  final bool scheduled;

  factory LocalReminder.fromJson(Map<String, dynamic> json) => LocalReminder(
    id: json['id'] as int,
    sid: json['sid'] as String,
    when: DateTime.parse(json['when'] as String),
    zone: json['zone'] as String,
    deadlineSignature: json['deadline'] as String,
    scheduled: json['scheduled'] != false,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'sid': sid,
    'when': when.toUtc().toIso8601String(),
    'zone': zone,
    'deadline': deadlineSignature,
    'scheduled': scheduled,
  };
}

final reminderProvider = FutureProvider.autoDispose
    .family<Map<String, LocalReminder>, String>(
      (ref, uid) => reminderService.load(uid),
    );
final reminderService = ReminderService();

class ReminderService {
  final _prefs = SharedPreferencesAsync();
  final _notifications = FlutterLocalNotificationsPlugin();
  Future<bool?>? _initialization;
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String _prefix(String uid) => 'scout.reminder.$uid.';
  String _key(String uid, String sid) => '${_prefix(uid)}$sid';

  Future<tz.Location> localTimezone() async {
    initializeDeadlineZones();
    final info = await FlutterTimezone.getLocalTimezone();
    return tz.getLocation(info.identifier);
  }

  Future<void> _initializeAndroid() async {
    if (!android) return;
    _initialization ??= _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    try {
      if (await _initialization == false) {
        throw StateError('Unable to initialize notifications.');
      }
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> requireAndroidPermission() async {
    if (!android) return;
    await _initializeAndroid();
    final plugin = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    var permission = await plugin?.areNotificationsEnabled();
    if (permission != true) {
      permission = await plugin?.requestNotificationsPermission();
    }
    if (permission != true) {
      throw StateError(
        'Notification permission denied. No Android reminder was scheduled.',
      );
    }
  }

  Future<Map<String, LocalReminder>> load(String uid) async {
    final result = <String, LocalReminder>{};
    for (final key in await _prefs.getKeys()) {
      if (!key.startsWith(_prefix(uid))) continue;
      final raw = await _prefs.getString(key);
      if (raw == null) continue;
      final record = LocalReminder.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      result[record.sid] = record;
    }
    return result;
  }

  Future<void> schedule({
    required String uid,
    required String sid,
    required VerifiedDeadline approvedDeadline,
    required tz.TZDateTime approvedTime,
    required int days,
    required int hour,
    required int minute,
  }) async {
    requireOwner(uid);
    if (!android && !kIsWeb) {
      throw StateError('Reminders are supported on Android and Chrome.');
    }
    await requireAndroidPermission();
    requireOwner(uid);
    // Server reads prevent cached, removed or revised dates from being scheduled.
    final app = await applicationRef(
      uid,
      sid,
    ).get(const GetOptions(source: Source.server));
    final scholarship = await FirebaseFirestore.instance
        .collection('scholarships')
        .doc(sid)
        .get(const GetOptions(source: Source.server));
    final record = scholarship.data();
    final deadline = verifiedDeadline(record);
    if (app.data() == null ||
        !isPreparing(app.data()!) ||
        deadline == null ||
        deadline.signature != approvedDeadline.signature) {
      throw StateError(
        'The application or verified deadline changed. Refresh and approve again.',
      );
    }
    final location = await localTimezone();
    final when = deadline.reminderTime(
      days: days,
      hour: hour,
      minute: minute,
      location: location,
      now: DateTime.now(),
    );
    if (when == null ||
        !when.isAtSameMomentAs(approvedTime) ||
        location.name != approvedTime.location.name) {
      throw StateError(
        'The reminder time changed or is in the past. Choose another time.',
      );
    }
    requireOwner(uid);
    if (!when.isAfter(DateTime.now())) {
      throw StateError('The selected reminder time has passed.');
    }
    await cancel(uid, sid);
    final id = (await _prefs.getInt('scout.reminder.nextId') ?? 0) + 1;
    await _prefs.setInt('scout.reminder.nextId', id);
    final reminder = LocalReminder(
      id: id,
      sid: sid,
      when: when.toUtc(),
      zone: location.name,
      deadlineSignature: deadline.signature,
    );
    // Persist the identifier first so cancellation can recover even if scheduling is interrupted.
    final pending = jsonEncode({...reminder.toJson(), 'scheduled': false});
    await _prefs.setString(_key(uid, sid), pending);
    try {
      requireOwner(uid);
      if (android) {
        await _notifications.zonedSchedule(
          id: id,
          scheduledDate: when,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'Scholarship deadline reminder',
          body: 'Review ${record!['title']} in Scholarship Scout.',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'scholarship_deadlines',
              'Scholarship deadlines',
              channelDescription: 'Student-approved application reminders',
            ),
          ),
        );
      }
      requireOwner(uid);
      if (await _prefs.getString(_key(uid, sid)) != pending) {
        throw StateError('The reminder was cancelled while scheduling.');
      }
      await _prefs.setString(_key(uid, sid), jsonEncode(reminder.toJson()));
      requireOwner(uid);
    } catch (_) {
      if (android) await _notifications.cancel(id: id);
      await _removeIfCurrent(uid, sid, id);
      rethrow;
    }
  }

  Future<void> _removeIfCurrent(String uid, String sid, int id) async {
    final raw = await _prefs.getString(_key(uid, sid));
    if (raw != null && (jsonDecode(raw) as Map)['id'] == id) {
      await _prefs.remove(_key(uid, sid));
    }
  }

  Future<void> cancel(String uid, String sid, {int? expectedId}) async {
    final raw = await _prefs.getString(_key(uid, sid));
    if (raw == null) return;
    final record = LocalReminder.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
    if (expectedId != null && record.id != expectedId) return;
    if (android) {
      await _initializeAndroid();
      await _notifications.cancel(id: record.id);
    }
    await _removeIfCurrent(uid, sid, record.id);
  }

  Future<void> cancelForUser(String uid) async {
    for (final sid in (await load(uid)).keys) {
      await cancel(uid, sid);
    }
  }

  Future<bool> reconcile(
    String uid,
    Map<String, Map<String, dynamic>> applications,
    Map<String, Map<String, dynamic>> catalog,
  ) async {
    var changed = false;
    for (final entry in (await load(uid)).entries) {
      final app = applications[entry.key];
      final deadline = verifiedDeadline(catalog[entry.key]);
      if (app == null ||
          !isPreparing(app) ||
          deadline == null ||
          !deadline.isFuture(DateTime.now()) ||
          deadline.signature != entry.value.deadlineSignature) {
        await cancel(uid, entry.key, expectedId: entry.value.id);
        changed = true;
      }
    }
    return changed;
  }
}
