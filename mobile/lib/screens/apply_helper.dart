import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/scholarships.dart';
import 'scholarships.dart';

const toolLabels = {
  'search_scholarships': 'Find scholarships',
  'check_eligibility': 'Check my eligibility',
  'generate_checklist': 'Prepare my documents',
  'draft_sop': 'Draft my SOP',
};

class ApplyHelper extends StatefulWidget {
  const ApplyHelper({super.key, required this.uid});
  final String uid;
  @override
  State<ApplyHelper> createState() => _ApplyHelperState();
}

class _ApplyHelperState extends State<ApplyHelper> {
  late Future<Map<String, dynamic>> catalog = scholarshipRequest(
    'scholarships',
  );
  final query = TextEditingController();
  final message = TextEditingController();
  final contextInput = TextEditingController();
  String? selected;
  int wordLimit = 400;
  bool routeConsent = false;
  bool sopConsent = false;
  bool busy = false;
  String? error;
  Map<String, dynamic>? response;
  int revision = 0;

  Future<void> run(String action) async {
    final natural = action == 'natural_language';
    if (!natural && action != 'search_scholarships' && selected == null) {
      setState(() => error = 'Choose a scholarship first.');
      return;
    }
    if (natural && (message.text.trim().isEmpty || !routeConsent)) {
      setState(() => error = 'Enter a request and approve Gemini routing.');
      return;
    }
    if (action == 'draft_sop' && !sopConsent) {
      setState(() => error = 'Approve SOP generation before continuing.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await scholarshipRequest('agent/run', const {}, {
        'action': action,
        if (action != 'search_scholarships' && selected != null)
          'scholarship_id': selected,
        if (action == 'search_scholarships') 'query': query.text.trim(),
        if (natural) 'message': message.text.trim(),
        if (natural || action == 'draft_sop') ...{
          'additional_context': contextInput.text.trim(),
          'word_limit': wordLimit,
          'consent_to_generate': sopConsent,
          'consent_to_route': routeConsent,
        },
      });
      if (mounted) {
        setState(() {
          response = value;
          revision++;
        });
      }
    } on StateError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Unable to complete the request. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openSavedDraft() async {
    final sid = selected;
    if (sid == null) {
      setState(() => error = 'Choose a scholarship first.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await applicationRef(widget.uid, sid).get();
      final draft = saved.data()?['sopDraft'] as String?;
      if (draft == null || draft.trim().isEmpty) {
        if (mounted) {
          setState(() => error = 'No saved SOP for this scholarship.');
        }
        return;
      }
      if (mounted) {
        setState(() {
          response = {
            'action': 'draft_sop',
            'result': {
              'scholarship_id': sid,
              'title': 'Saved SOP',
              'draft': draft,
            },
            'warnings': <String>[],
            'source_urls': <String>[],
            'execution_summary': <dynamic>[],
          };
          revision++;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Unable to open saved SOP. Retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    query.dispose();
    message.dispose();
    contextInput.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final output = response;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Apply Helper', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        TextField(
          controller: query,
          maxLength: 200,
          enabled: !busy,
          decoration: const InputDecoration(
            labelText: 'Scholarship search (optional)',
          ),
        ),
        FutureBuilder<Map<String, dynamic>>(
          future: catalog,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return TextButton(
                onPressed: busy
                    ? null
                    : () => setState(
                        () => catalog = scholarshipRequest('scholarships'),
                      ),
                child: const Text('Unable to load catalog. Retry'),
              );
            }
            final records = snapshot.data!['scholarships'] as List;
            if (records.isEmpty) {
              return const Text('The scholarship catalog is empty.');
            }
            return DropdownButtonFormField<String>(
              initialValue: selected,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Scholarship for specific actions',
              ),
              items: [
                for (final record in records)
                  DropdownMenuItem(
                    value: record['id'] as String,
                    child: Text(
                      record['title'] as String,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() => selected = value),
            );
          },
        ),
        const SizedBox(height: 12),
        Text('Quick actions', style: Theme.of(context).textTheme.titleLarge),
        for (final entry in toolLabels.entries)
          if (entry.key != 'draft_sop')
            OutlinedButton(
              onPressed: busy ? null : () => run(entry.key),
              child: Text(entry.value),
            ),
        const SizedBox(height: 16),
        Text('SOP preparation', style: Theme.of(context).textTheme.titleLarge),
        TextField(
          controller: contextInput,
          enabled: !busy,
          maxLength: 2000,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Relevant achievements or goals (optional)',
          ),
        ),
        DropdownButtonFormField<int>(
          initialValue: wordLimit,
          decoration: const InputDecoration(labelText: 'Word limit'),
          items: [
            for (final limit in [200, 400, 600, 1000])
              DropdownMenuItem(value: limit, child: Text('$limit words')),
          ],
          onChanged: busy
              ? null
              : (value) => setState(() => wordLimit = value ?? 400),
        ),
        CheckboxListTile(
          value: sopConsent,
          onChanged: busy
              ? null
              : (value) => setState(() => sopConsent = value ?? false),
          title: const Text(
            'I approve SOP generation and sending my relevant profile, achievements, goals and context to Gemini.',
          ),
        ),
        FilledButton(
          onPressed: busy ? null : () => run('draft_sop'),
          child: const Text('Draft my SOP'),
        ),
        OutlinedButton(
          onPressed: busy ? null : openSavedDraft,
          child: const Text('Open saved SOP'),
        ),
        const SizedBox(height: 16),
        Text('Ask the helper', style: Theme.of(context).textTheme.titleLarge),
        TextField(
          controller: message,
          enabled: !busy,
          maxLength: 1000,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Request',
            hintText: 'Check my eligibility and prepare my documents',
          ),
        ),
        CheckboxListTile(
          value: routeConsent,
          onChanged: busy
              ? null
              : (value) => setState(() => routeConsent = value ?? false),
          title: const Text(
            'I approve sending this request and selected scholarship to Gemini for tool routing.',
          ),
        ),
        FilledButton.tonal(
          onPressed: busy ? null : () => run('natural_language'),
          child: const Text('Run request'),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (output != null) ...[
          const SizedBox(height: 16),
          if ((output['execution_summary'] as List).isNotEmpty)
            Text(
              'Tool execution',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          for (final step in output['execution_summary'] as List)
            ListTile(
              leading: Icon(
                step['status'] == 'completed'
                    ? Icons.check_circle_outline
                    : Icons.info_outline,
              ),
              title: Text(toolLabels[step['action']] ?? '${step['action']}'),
              trailing: Text(step['status'] as String),
              subtitle: step['message'] == null
                  ? null
                  : Text(step['message'] as String),
            ),
          if (output['action'] == 'natural_language')
            for (final (index, step)
                in (output['result']['steps'] as List).indexed)
              AgentResult(
                key: ValueKey('$revision-$index'),
                step: Map<String, dynamic>.from(step as Map),
                uid: widget.uid,
              )
          else
            AgentResult(key: ValueKey(revision), step: output, uid: widget.uid),
        ],
      ],
    );
  }
}

class AgentResult extends StatelessWidget {
  const AgentResult({super.key, required this.step, required this.uid});
  final Map<String, dynamic> step;
  final String uid;
  @override
  Widget build(BuildContext context) {
    final result = Map<String, dynamic>.from(step['result'] as Map);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          toolLabels[step['action']] ?? 'Result',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (step['action'] == 'search_scholarships') ...[
          Text('${result['total']} results'),
          if ((result['matches'] as List).isEmpty)
            const Text('No scholarships match your query.'),
          for (final match in result['matches'] as List)
            ScholarshipCard(
              record: Map<String, dynamic>.from(match['scholarship'] as Map),
              match: Map<String, dynamic>.from(match as Map),
            ),
        ],
        if (step['action'] == 'check_eligibility')
          ScholarshipCard(
            record: Map<String, dynamic>.from(result['scholarship'] as Map),
            match: result,
          ),
        if (step['action'] == 'generate_checklist')
          StudentChecklist(uid: uid, result: result),
        if (step['action'] == 'draft_sop') SopEditor(uid: uid, result: result),
        for (final warning in step['warnings'] as List)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(warning as String),
          ),
        if (step['action'] != 'search_scholarships')
          for (final source in step['source_urls'] as List)
            SelectableText(source as String),
        const Divider(),
      ],
    );
  }
}

DocumentReference<Map<String, dynamic>> applicationRef(
  String uid,
  String sid,
) => FirebaseFirestore.instance
    .collection('users')
    .doc(uid)
    .collection('applications')
    .doc(sid);

Future<void> updateApplication(
  String uid,
  String sid,
  Map<String, dynamic> changes,
) async {
  if (FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('Sign in again.');
  }
  final doc = applicationRef(uid, sid);
  await FirebaseFirestore.instance.runTransaction((transaction) async {
    final old = await transaction.get(doc);
    transaction.set(doc, {
      if (!old.exists) ...{
        'scholarshipId': sid,
        'status': 'Saved',
        'completedDocumentIds': <String>[],
        'notes': '',
        'sopDraft': null,
        'createdAt': FieldValue.serverTimestamp(),
      },
      ...changes,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  });
}

class StudentChecklist extends StatefulWidget {
  const StudentChecklist({super.key, required this.uid, required this.result});
  final String uid;
  final Map<String, dynamic> result;
  @override
  State<StudentChecklist> createState() => _StudentChecklistState();
}

class _StudentChecklistState extends State<StudentChecklist> {
  bool saving = false;
  String? error;
  late final stream = applicationRef(
    widget.uid,
    widget.result['scholarship_id'] as String,
  ).snapshots();
  Future<void> toggle(String id, bool checked) async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await updateApplication(
        widget.uid,
        widget.result['scholarship_id'] as String,
        {
          'completedDocumentIds': checked
              ? FieldValue.arrayUnion([id])
              : FieldValue.arrayRemove([id]),
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Unable to save checklist progress. Retry.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: stream,
    builder: (context, snapshot) {
      final completed =
          (snapshot.data?.data()?['completedDocumentIds'] as List?) ?? [];
      final items = widget.result['items'] as List;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.result['title'] as String),
          if (snapshot.connectionState == ConnectionState.waiting)
            const LinearProgressIndicator(),
          if (snapshot.hasError) const Text('Saved progress is unavailable.'),
          if (error != null) Text(error!),
          for (final group in [
            'Officially required',
            'Recommended preparation',
            'Verify with provider',
          ]) ...[
            Text(group, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (!items.any((item) => item['group'] == group))
              const Text('No confirmed entries.'),
            for (final item in items.where((item) => item['group'] == group))
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: completed.contains(item['id']),
                onChanged: saving || !snapshot.hasData
                    ? null
                    : (checked) =>
                          toggle(item['id'] as String, checked ?? false),
                title: Text(item['title'] as String),
              ),
          ],
        ],
      );
    },
  );
}

class SopEditor extends StatefulWidget {
  const SopEditor({super.key, required this.uid, required this.result});
  final String uid;
  final Map<String, dynamic> result;
  @override
  State<SopEditor> createState() => _SopEditorState();
}

class _SopEditorState extends State<SopEditor> {
  late final draft = TextEditingController(
    text: widget.result['draft'] as String,
  );
  bool saving = false;
  String? status;
  Future<void> save() async {
    if (draft.text.trim().isEmpty) return;
    setState(() {
      saving = true;
      status = null;
    });
    try {
      await updateApplication(
        widget.uid,
        widget.result['scholarship_id'] as String,
        {'sopDraft': draft.text.trim()},
      );
      if (mounted) setState(() => status = 'Draft saved.');
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Unable to save draft. Your edits are still here.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.result['title'] as String),
      TextField(
        controller: draft,
        minLines: 6,
        maxLines: 16,
        decoration: const InputDecoration(labelText: 'Editable SOP draft'),
      ),
      OutlinedButton(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: draft.text));
          if (mounted) setState(() => status = 'Copied draft.');
        },
        child: const Text('Copy draft'),
      ),
      FilledButton(
        onPressed: saving ? null : save,
        child: const Text('Save edited SOP'),
      ),
      if (status != null) Text(status!),
    ],
  );
}
