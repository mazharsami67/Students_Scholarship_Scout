import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/deadline.dart';
import '../services/applications.dart';
import '../services/reminders.dart';
import '../services/scholarships.dart';
import '../providers/session.dart';
import 'apply_helper.dart';

String reminderLabel(LocalReminder reminder) {
  initializeDeadlineZones();
  final local = tz.TZDateTime.from(
    reminder.when,
    tz.getLocation(reminder.zone),
  );
  return '${DateFormat('yyyy-MM-dd HH:mm').format(local)} (${reminder.zone})';
}

class ApplicationOverview extends ConsumerStatefulWidget {
  const ApplicationOverview({
    super.key,
    required this.uid,
    required this.dashboard,
  });
  final String uid;
  final bool dashboard;
  @override
  ConsumerState<ApplicationOverview> createState() =>
      _ApplicationOverviewState();
}

class _ApplicationOverviewState extends ConsumerState<ApplicationOverview> {
  String filter = 'All';
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    final apps = ref.watch(applicationsProvider(uid));
    final catalogState = ref.watch(trackedCatalogProvider(uid));
    final remindersState = ref.watch(reminderProvider(uid));
    return apps.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => TextButton(
        onPressed: () => ref.invalidate(applicationsProvider(uid)),
        child: const Text('Unable to load applications. Retry'),
      ),
      data: (snapshot) {
        final applications = snapshot.records;
        final catalog = catalogState.value == null
            ? <String, Map<String, dynamic>>{}
            : catalogState.value!.records;
        final reminders = remindersState.value ?? {};
        final now = DateTime.now();
        final upcoming = upcomingApplicationIds(applications, catalog, now);
        final due = upcoming.where((id) {
          final reminder = reminders[id];
          return reminder != null &&
              reminder.scheduled &&
              reminder.deadlineSignature ==
                  verifiedDeadline(catalog[id])?.signature &&
              !reminder.when.isAfter(now);
        });
        final counts = applicationCounts(applications.values);
        Widget applicationCard(String id) {
          final app = applications[id]!;
          return Card(
            child: ListTile(
              title: Text('${catalog[id]?['title'] ?? id}'),
              subtitle: Text(
                '${app['status']} • ${deadlineLabel(catalog[id])}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/applications/$id'),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.dashboard
                  ? 'Application statistics'
                  : 'Application tracker',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('${applications.length} total')),
                for (final entry in counts.entries)
                  Chip(label: Text('${entry.key} ${entry.value}')),
              ],
            ),
            if (catalogState.isLoading) const LinearProgressIndicator(),
            if (catalogState.hasError)
              TextButton(
                onPressed: () => ref.invalidate(trackedCatalogProvider(uid)),
                child: const Text('Scholarship details unavailable. Retry'),
              ),
            if (remindersState.hasError)
              TextButton(
                onPressed: () => ref.invalidate(reminderProvider(uid)),
                child: const Text('Local reminders unavailable. Retry'),
              ),
            for (final id in due)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: Text('Reminder due: ${catalog[id]?['title'] ?? id}'),
                  subtitle: Text(deadlineLabel(catalog[id])),
                  onTap: () => context.push('/applications/$id'),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'Upcoming verified deadlines',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (upcoming.isEmpty && !catalogState.isLoading)
              const Text(
                'No verified upcoming deadlines for saved or preparing applications.',
              ),
            for (final id in upcoming.take(
              widget.dashboard ? 3 : upcoming.length,
            ))
              applicationCard(id),
            if (widget.dashboard)
              TextButton(
                onPressed: () => context.go('/tracker'),
                child: const Text('View applications'),
              )
            else ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: filter,
                decoration: const InputDecoration(
                  labelText: 'Filter by status',
                ),
                items: [
                  for (final status in ['All', ...applicationStatuses])
                    DropdownMenuItem(value: status, child: Text(status)),
                ],
                onChanged: (value) => setState(() => filter = value ?? 'All'),
              ),
              const SizedBox(height: 8),
              if (applications.isEmpty) ...[
                const Text('No saved scholarships yet.'),
                TextButton(
                  onPressed: () => context.go('/explore'),
                  child: const Text('Explore scholarships'),
                ),
              ] else if (!applications.values.any(
                (app) => filter == 'All' || app['status'] == filter,
              ))
                const Text('No applications in this status.'),
              for (final id in applications.keys.where(
                (id) =>
                    filter == 'All' || applications[id]!['status'] == filter,
              ))
                applicationCard(id),
            ],
          ],
        );
      },
    );
  }
}

class ApplicationDetail extends ConsumerWidget {
  const ApplicationDetail({super.key, required this.sid});
  final String sid;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authProvider).value?.uid;
    if (uid == null) return const SizedBox.shrink();
    final apps = ref.watch(applicationsProvider(uid));
    final catalog = ref.watch(trackedCatalogProvider(uid));
    return Scaffold(
      appBar: AppBar(title: const Text('Application details')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: apps.when(
              loading: () => const CircularProgressIndicator(),
              error: (_, _) => TextButton(
                onPressed: () => ref.invalidate(applicationsProvider(uid)),
                child: const Text('Unable to load application. Retry'),
              ),
              data: (snapshot) {
                final app = snapshot.records[sid];
                if (app == null) {
                  return const Text('This application is not saved.');
                }
                final record = catalog.value == null
                    ? null
                    : catalog.value!.records[sid];
                return ApplicationEditor(
                  key: ValueKey('$uid/$sid'),
                  uid: uid,
                  sid: sid,
                  application: app,
                  scholarship: record,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class ApplicationEditor extends ConsumerStatefulWidget {
  const ApplicationEditor({
    super.key,
    required this.uid,
    required this.sid,
    required this.application,
    required this.scholarship,
  });
  final String uid;
  final String sid;
  final Map<String, dynamic> application;
  final Map<String, dynamic>? scholarship;
  @override
  ConsumerState<ApplicationEditor> createState() => _ApplicationEditorState();
}

class _ApplicationEditorState extends ConsumerState<ApplicationEditor> {
  late String status = widget.application['status'] as String;
  late final notes = TextEditingController(
    text: widget.application['notes'] as String? ?? '',
  );
  bool busy = false;
  String? feedback;
  Future<Map<String, dynamic>>? checklist;

  @override
  void didUpdateWidget(covariant ApplicationEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (status == oldWidget.application['status']) {
      status = widget.application['status'] as String;
    }
    if (notes.text == (oldWidget.application['notes'] ?? '')) {
      notes.text = widget.application['notes'] as String? ?? '';
    }
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      final changes = <String, dynamic>{};
      if (status != widget.application['status']) changes['status'] = status;
      if (notes.text.trim() != (widget.application['notes'] ?? '')) {
        changes['notes'] = notes.text.trim();
      }
      if (changes.containsKey('status') &&
          !['Saved', 'Preparing'].contains(status)) {
        await reminderService.cancel(widget.uid, widget.sid);
        if (mounted) ref.invalidate(reminderProvider(widget.uid));
      }
      if (changes.isNotEmpty) {
        await updateApplication(
          widget.uid,
          widget.sid,
          changes,
          createIfMissing: false,
        );
      }
      if (mounted) setState(() => feedback = 'Application updated.');
    } catch (_) {
      if (mounted) setState(() => feedback = 'Unable to save changes. Retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove application?'),
        content: const Text(
          'This removes saved notes, checklist progress, SOP and device reminder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final router = GoRouter.of(context);
    final uid = widget.uid;
    final sid = widget.sid;
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      requireOwner(uid);
      await reminderService.cancel(uid, sid);
      if (mounted) {
        ref.invalidate(reminderProvider(uid));
      }
      requireOwner(uid);
      await applicationRef(uid, sid).delete();
      // The Firestore deletion can dispose this editor before the write completes.
      if (router.routerDelegate.currentConfiguration.uri.path ==
          '/applications/$sid') {
        router.go('/tracker');
      }
    } catch (_) {
      if (mounted) {
        setState(() => feedback = 'Unable to remove application. Retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Map<String, dynamic> savedChecklist() {
    final docs = widget.scholarship?['requiredDocuments'] as List? ?? [];
    final items = <Map<String, dynamic>>[
      for (final doc in docs)
        {
          'id': doc['id'],
          'title': doc['title'],
          'group': doc['verificationStatus'] == 'verified'
              ? 'Officially required'
              : 'Verify with provider',
        },
    ];
    for (final id
        in widget.application['completedDocumentIds'] as List? ?? []) {
      if (!items.any((item) => item['id'] == id)) {
        items.add({
          'id': id,
          'title': '$id'.replaceAll('-', ' '),
          'group': id.toString().startsWith('prep-')
              ? 'Recommended preparation'
              : 'Verify with provider',
        });
      }
    }
    return {
      'scholarship_id': widget.sid,
      'title': 'Saved checklist',
      'items': items,
    };
  }

  void loadChecklist() => setState(
    () => checklist = scholarshipRequest('agent/run', const {}, {
      'action': 'generate_checklist',
      'scholarship_id': widget.sid,
    }),
  );

  @override
  Widget build(BuildContext context) {
    final record = widget.scholarship;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          '${record?['title'] ?? widget.sid}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(deadlineLabel(record)),
        if (record != null)
          TextButton(
            onPressed: () => context.push('/scholarships/${widget.sid}'),
            child: const Text('Scholarship details'),
          ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey(widget.application['status']),
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Application status'),
          items: [
            for (final value in applicationStatuses)
              DropdownMenuItem(value: value, child: Text(value)),
          ],
          onChanged: busy
              ? null
              : (value) => setState(() => status = value ?? status),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: notes,
          enabled: !busy,
          maxLines: 4,
          maxLength: 3000,
          decoration: const InputDecoration(labelText: 'Application notes'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Save status and notes'),
        ),
        if (feedback != null) Text(feedback!),
        const Divider(),
        ReminderPanel(
          uid: widget.uid,
          sid: widget.sid,
          application: widget.application,
          scholarship: record,
        ),
        const Divider(),
        Text(
          'Document checklist',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        OutlinedButton(
          onPressed: loadChecklist,
          child: const Text('Load personalized checklist'),
        ),
        FutureBuilder<Map<String, dynamic>>(
          future: checklist,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LinearProgressIndicator();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (snapshot.hasError)
                  const Text(
                    'Personalized checklist unavailable. Saved progress is shown below.',
                  ),
                StudentChecklist(
                  key: ValueKey(snapshot.hasData),
                  uid: widget.uid,
                  result: snapshot.hasData
                      ? Map<String, dynamic>.from(
                          snapshot.data!['result'] as Map,
                        )
                      : savedChecklist(),
                  existingOnly: true,
                ),
              ],
            );
          },
        ),
        const Divider(),
        Text('Saved SOP', style: Theme.of(context).textTheme.titleLarge),
        SopEditor(
          uid: widget.uid,
          result: {
            'scholarship_id': widget.sid,
            'title': 'Edit draft',
            'draft': widget.application['sopDraft'] as String? ?? '',
          },
          existingOnly: true,
        ),
        const Divider(),
        OutlinedButton(
          onPressed: busy ? null : remove,
          child: const Text('Remove application'),
        ),
      ],
    );
  }
}

class ReminderPanel extends ConsumerStatefulWidget {
  const ReminderPanel({
    super.key,
    required this.uid,
    required this.sid,
    required this.application,
    required this.scholarship,
  });
  final String uid;
  final String sid;
  final Map<String, dynamic> application;
  final Map<String, dynamic>? scholarship;
  @override
  ConsumerState<ReminderPanel> createState() => _ReminderPanelState();
}

class _ReminderPanelState extends ConsumerState<ReminderPanel> {
  bool busy = false;
  String? feedback;
  Future<void> setReminder(VerifiedDeadline deadline) async {
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      final location = await reminderService.localTimezone();
      if (!mounted) return;
      int days = 1;
      var time = const TimeOfDay(hour: 9, minute: 0);
      final choice = await showDialog<(int, TimeOfDay, tz.TZDateTime)>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) {
            tz.TZDateTime? candidate(int offset) => deadline.reminderTime(
              days: offset,
              hour: time.hour,
              minute: time.minute,
              location: location,
              now: DateTime.now(),
            );
            final valid = [
              for (final offset in [1, 3, 7])
                if (candidate(offset) != null) offset,
            ];
            if (!valid.contains(days) && valid.isNotEmpty) days = valid.first;
            final when = candidate(days);
            return AlertDialog(
              title: const Text('Approve deadline reminder'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(deadlineLabel(widget.scholarship)),
                    Text(
                      deadline.instant == null
                          ? 'The provider gives a date only. Choose a separate local reminder time.'
                          : 'Choose a reminder before the published deadline.',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final offset in valid)
                          ChoiceChip(
                            label: Text(
                              '$offset day${offset == 1 ? '' : 's'} before',
                            ),
                            selected: days == offset,
                            onSelected: (_) =>
                                setDialogState(() => days = offset),
                          ),
                      ],
                    ),
                    TextButton(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: time,
                        );
                        if (picked != null && context.mounted) {
                          setDialogState(() => time = picked);
                        }
                      },
                      child: Text('Time: ${time.format(context)}'),
                    ),
                    Text(
                      when == null
                          ? 'No future reminder for this time.'
                          : '${DateFormat('yyyy-MM-dd HH:mm').format(when)} (${location.name})',
                    ),
                    Text(
                      kIsWeb
                          ? 'Chrome shows this reminder in the app while open or when reopened.'
                          : 'Android will ask for notification permission if needed. Delivery time is approximate.',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: when == null
                      ? null
                      : () => Navigator.pop(context, (days, time, when)),
                  child: const Text('Approve reminder'),
                ),
              ],
            );
          },
        ),
      );
      if (choice == null || !mounted) return;
      await reminderService.schedule(
        uid: widget.uid,
        sid: widget.sid,
        approvedDeadline: deadline,
        approvedTime: choice.$3,
        days: choice.$1,
        hour: choice.$2.hour,
        minute: choice.$2.minute,
      );
      if (mounted) {
        setState(
          () => feedback = kIsWeb
              ? 'In-app reminder approved.'
              : 'Android reminder scheduled.',
        );
      }
    } on StateError catch (error) {
      if (mounted) setState(() => feedback = error.message.toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => feedback =
              'Unable to schedule reminder. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(reminderProvider(widget.uid));
        setState(() => busy = false);
      }
    }
  }

  Future<void> cancel() async {
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      await reminderService.cancel(widget.uid, widget.sid);
      if (mounted) setState(() => feedback = 'Reminder cancelled.');
    } catch (_) {
      if (mounted) {
        setState(() => feedback = 'Unable to cancel reminder. Retry.');
      }
    } finally {
      if (mounted) {
        ref.invalidate(reminderProvider(widget.uid));
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deadline = verifiedDeadline(widget.scholarship);
    final eligible =
        deadline != null &&
        deadline.isFuture(DateTime.now()) &&
        isPreparing(widget.application);
    final reminders = ref.watch(reminderProvider(widget.uid));
    final existing = reminders.value?[widget.sid];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Deadline reminder',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (reminders.isLoading) const LinearProgressIndicator(),
        if (reminders.hasError)
          TextButton(
            onPressed: () => ref.invalidate(reminderProvider(widget.uid)),
            child: const Text('Unable to load reminder. Retry'),
          ),
        if (existing != null) ...[
          Text(
            existing.scheduled
                ? '${kIsWeb ? 'In-app' : 'Android'} reminder: ${reminderLabel(existing)}'
                : 'Reminder setup was interrupted. Cancel or approve it again.',
          ),
          OutlinedButton(
            onPressed: busy ? null : cancel,
            child: const Text('Cancel reminder'),
          ),
        ],
        if (!eligible)
          const Text(
            'A verified future deadline and a saved or preparing application are required.',
          ),
        FilledButton(
          onPressed:
              busy || !eligible || reminders.isLoading || reminders.hasError
              ? null
              : () => setReminder(deadline),
          child: Text(existing == null ? 'Set reminder' : 'Change reminder'),
        ),
        if (feedback != null) Text(feedback!),
      ],
    );
  }
}
