import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _zonesReady = false;
void initializeDeadlineZones() {
  if (!_zonesReady) {
    tzdata.initializeTimeZones();
    _zonesReady = true;
  }
}

class VerifiedDeadline {
  const VerifiedDeadline({
    required this.date,
    required this.instant,
    required this.source,
    required this.signature,
  });
  final DateTime date; // UTC calendar components only, not an inferred cutoff.
  final DateTime? instant;
  final String source;
  final String signature;

  DateTime localDate(tz.Location location) {
    final local = instant == null
        ? date
        : tz.TZDateTime.from(instant!, location);
    return DateTime.utc(local.year, local.month, local.day);
  }

  bool isFuture(DateTime now) {
    if (instant != null) return instant!.isAfter(now);
    return date.isAfter(DateTime.utc(now.year, now.month, now.day));
  }

  tz.TZDateTime? reminderTime({
    required int days,
    required int hour,
    required int minute,
    required tz.Location location,
    required DateTime now,
  }) {
    if (![1, 3, 7].contains(days) ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    final localNow = tz.TZDateTime.from(now, location);
    if (!isFuture(localNow)) return null;
    final day = localDate(location).subtract(Duration(days: days));
    final candidate = tz.TZDateTime(
      location,
      day.year,
      day.month,
      day.day,
      hour,
      minute,
    );
    if (candidate.hour != hour ||
        candidate.minute != minute ||
        !candidate.isAfter(now) ||
        (instant != null && !candidate.isBefore(instant!))) {
      return null;
    }
    return candidate;
  }
}

VerifiedDeadline? verifiedDeadline(Map<String, dynamic>? scholarship) {
  if (scholarship == null ||
      scholarship['isActive'] != true ||
      !['partial', 'verified'].contains(scholarship['verificationStatus'])) {
    return null;
  }
  final deadline = scholarship['deadline'];
  if (deadline is! Map || deadline['status'] != 'confirmed') return null;
  final source = deadline['source'];
  final rawDate = deadline['date'];
  if (source is! String ||
      rawDate is! String ||
      !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)) {
    return null;
  }
  final uri = Uri.tryParse(source);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      (source != scholarship['officialUrl'] &&
          !(scholarship['sourceUrls'] is List &&
              (scholarship['sourceUrls'] as List).contains(source)))) {
    return null;
  }
  final date = DateTime.tryParse('${rawDate}T00:00:00Z');
  if (date == null || date.toIso8601String().substring(0, 10) != rawDate) {
    return null;
  }
  final precision = deadline['precision'];
  final time = deadline['time'];
  final zone = deadline['timezone'];
  DateTime? instant;
  if (precision == 'date' && time == null) {
    // Date-only deadlines have no known cutoff instant.
  } else if (precision == 'minute' &&
      time is String &&
      zone is String &&
      RegExp(r'^\d{2}:\d{2}$').hasMatch(time)) {
    final hour = int.parse(time.substring(0, 2));
    final minute = int.parse(time.substring(3));
    if (hour > 23 || minute > 59) return null;
    initializeDeadlineZones();
    try {
      final local = tz.TZDateTime(
        tz.getLocation(zone),
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      );
      if (local.hour != hour || local.minute != minute) return null;
      instant = local.toUtc();
    } catch (_) {
      return null;
    }
  } else {
    return null;
  }
  return VerifiedDeadline(
    date: date,
    instant: instant,
    source: source,
    signature:
        '$rawDate|$precision|$time|$zone|$source|${scholarship['applicationCycle']}',
  );
}

String deadlineLabel(Map<String, dynamic>? scholarship) {
  final d = scholarship?['deadline'];
  if (d is! Map) return 'Deadline unknown';
  final date = d['date'];
  if (date == null) return 'Deadline ${d['status'] ?? 'unknown'}';
  return '${d['status']}: $date${d['time'] == null ? ' (date only)' : " ${d['time']} ${d['timezone'] ?? ''}"}';
}

List<String> upcomingApplicationIds(
  Map<String, Map<String, dynamic>> applications,
  Map<String, Map<String, dynamic>> catalog,
  DateTime now,
) {
  final entries = <(String, DateTime)>[];
  for (final entry in applications.entries) {
    if (!['Saved', 'Preparing'].contains(entry.value['status'])) continue;
    final deadline = verifiedDeadline(catalog[entry.key]);
    if (deadline != null && deadline.isFuture(now)) {
      entries.add((entry.key, deadline.instant ?? deadline.date));
    }
  }
  entries.sort((a, b) => a.$2.compareTo(b.$2));
  return entries.map((e) => e.$1).toList();
}
