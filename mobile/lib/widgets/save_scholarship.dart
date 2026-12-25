import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/session.dart';
import '../services/applications.dart';

class SaveScholarshipButton extends ConsumerStatefulWidget {
  const SaveScholarshipButton({super.key, required this.sid});
  final String sid;
  @override
  ConsumerState<SaveScholarshipButton> createState() =>
      _SaveScholarshipButtonState();
}

class _SaveScholarshipButtonState extends ConsumerState<SaveScholarshipButton> {
  bool saving = false;
  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authProvider).value?.uid;
    if (uid == null) return const SizedBox.shrink();
    final apps = ref.watch(applicationsProvider(uid));
    final saved = apps.value?.records.containsKey(widget.sid) ?? false;
    return FilledButton.icon(
      icon: Icon(saved ? Icons.bookmark : Icons.bookmark_add_outlined),
      label: Text(saved ? 'Open application' : 'Save scholarship'),
      onPressed: saving
          ? null
          : () async {
              if (saved) {
                context.push('/applications/${widget.sid}');
                return;
              }
              setState(() => saving = true);
              try {
                await updateApplication(uid, widget.sid, {});
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Scholarship saved.')),
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Unable to save scholarship. Retry.'),
                    ),
                  );
                }
              } finally {
                if (mounted) setState(() => saving = false);
              }
            },
    );
  }
}
