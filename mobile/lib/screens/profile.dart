import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/session.dart';
import '../services/reminders.dart';

const labels = {
  'fullName': 'Full name',
  'nationality': 'Nationality',
  'countryOfResidence': 'Country of residence',
  'currentEducationLevel': 'Current education level',
  'targetDegree': 'Target degree',
  'fieldOfStudy': 'Field of study',
  'cgpa': 'CGPA',
  'cgpaScale': 'Grading scale maximum',
  'preferredCountries': 'Preferred countries (comma-separated)',
  'fundingPreference': 'Funding preference',
  'englishTest': 'English language test',
  'englishScore': 'English test score',
  'achievements': 'Achievements',
  'careerGoals': 'Career goals',
};
const requiredFields = {
  'fullName',
  'nationality',
  'currentEducationLevel',
  'targetDegree',
  'fieldOfStudy',
};
const choices = {
  'currentEducationLevel': [
    'Secondary school',
    'Bachelor’s',
    'Master’s',
    'PhD',
    'Other',
  ],
  'targetDegree': ['Bachelor’s', 'Master’s', 'PhD'],
  'fundingPreference': ['Full', 'Partial', 'Any'],
  'englishTest': ['IELTS', 'TOEFL iBT', 'Duolingo', 'Other'],
};

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<ProfileScreen> {
  final form = GlobalKey<FormState>();
  late final Map<String, String> values;
  late bool editing;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileProvider(widget.uid)).value ?? {};
    editing = profile['profileCompleted'] != true;
    values = {
      for (final key in labels.keys)
        key: profile[key] is List
            ? (profile[key] as List).join(', ')
            : profile[key]?.toString() ?? '',
    };
  }

  String? validate(String key, String? raw) {
    final text = raw?.trim() ?? '';
    if (requiredFields.contains(key) && text.isEmpty) {
      return 'This field is required.';
    }
    if (key == 'preferredCountries' &&
        text.split(',').where((s) => s.trim().isNotEmpty).length > 20) {
      return 'Choose up to 20 countries.';
    }
    if (key == 'cgpaScale' &&
        values['cgpa']!.trim().isNotEmpty &&
        text.isEmpty) {
      return 'Enter your grading scale.';
    }
    if (text.isEmpty) return null;
    if (['cgpa', 'cgpaScale', 'englishScore'].contains(key)) {
      final num = double.tryParse(text);
      if (num == null || !num.isFinite || num < 0) {
        return 'Enter a valid non-negative number.';
      }
      if (key == 'cgpaScale' &&
          (num <= 0 || num < (double.tryParse(values['cgpa']!) ?? 0))) {
        return 'Scale must be positive and at least your CGPA.';
      }
      if (key == 'englishScore') {
        final test = values['englishTest'];
        if (test == null || test.isEmpty) {
          return 'Select the English test first.';
        }
        if (test == 'IELTS' && num > 9 ||
            test == 'Duolingo' && num > 160 ||
            test == 'TOEFL iBT' && num > 120) {
          return 'Check the score for this test.';
        }
      }
    }
    return null;
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final doc = FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid);
      final data = <String, dynamic>{
        for (final e in values.entries) e.key: e.value.trim(),
        'profileCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      for (final key in ['cgpa', 'cgpaScale', 'englishScore']) {
        data[key] = double.tryParse(values[key]!.trim());
      }
      if (values['englishTest']!.isEmpty) data['englishTest'] = null;
      data['preferredCountries'] = values['preferredCountries']!
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final old = await tx.get(doc);
        tx.set(doc, {
          ...data,
          if (!old.exists) 'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });
      if (mounted) context.go('/home');
    } on FirebaseException catch (e) {
      if (mounted) setState(() => error = messageFor(e.code));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(editing ? 'Student profile' : 'Your profile'),
      actions: [
        IconButton(
          tooltip: 'Sign out',
          onPressed: busy
              ? null
              : () async {
                  try {
                    setState(() {
                      busy = true;
                      error = null;
                    });
                    await reminderService.cancelForUser(widget.uid);
                    await FirebaseAuth.instance.signOut();
                  } on FirebaseAuthException catch (e) {
                    if (mounted) setState(() => error = messageFor(e.code));
                  } catch (_) {
                    if (mounted) {
                      setState(
                        () => error = 'Unable to cancel device reminders before sign-out. Retry.',
                      );
                    }
                  } finally {
                    if (mounted) setState(() => busy = false);
                  }
                },
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    editing ? 'Profile details' : values['fullName']!,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  if (editing)
                    const Text(
                      'Fields marked * are required. Leave unknown details blank.',
                    ),
                  for (final key in labels.keys) ...[
                    if ({
                      'fullName',
                      'currentEducationLevel',
                      'englishTest',
                      'achievements',
                    }.contains(key))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          {
                            'fullName': 'Personal details',
                            'currentEducationLevel': 'Academic background',
                            'englishTest': 'Language proficiency',
                            'achievements': 'Your story',
                          }[key]!,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: choices.containsKey(key)
                          ? DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: values[key]!.isEmpty
                                  ? null
                                  : values[key],
                              decoration: InputDecoration(
                                labelText:
                                    '${labels[key]}${requiredFields.contains(key) ? ' *' : ''}',
                              ),
                              items: [
                                if (!requiredFields.contains(key))
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text('Unspecified'),
                                  ),
                                for (final v in {
                                  ...choices[key]!,
                                  if (values[key]!.isNotEmpty) values[key]!,
                                })
                                  DropdownMenuItem(value: v, child: Text(v)),
                              ],
                              onChanged: editing && !busy
                                  ? (v) => values[key] = v ?? ''
                                  : null,
                              validator: (v) => validate(key, v),
                            )
                          : TextFormField(
                              initialValue: values[key],
                              readOnly: !editing || busy,
                              maxLength:
                                  [
                                    'achievements',
                                    'careerGoals',
                                    'preferredCountries',
                                  ].contains(key)
                                  ? 2000
                                  : 160,
                              maxLines:
                                  ['achievements', 'careerGoals'].contains(key)
                                  ? 3
                                  : 1,
                              keyboardType:
                                  [
                                    'cgpa',
                                    'cgpaScale',
                                    'englishScore',
                                  ].contains(key)
                                  ? const TextInputType.numberWithOptions(
                                      decimal: true,
                                    )
                                  : null,
                              decoration: InputDecoration(
                                counterText: '',
                                labelText:
                                    '${labels[key]}${requiredFields.contains(key) ? ' *' : ''}',
                              ),
                              onChanged: (v) => values[key] = v,
                              validator: (v) => validate(key, v),
                            ),
                    ),
                  ],
                  if (error != null) Text(error!),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : editing
                        ? save
                        : () => setState(() => editing = true),
                    child: Text(
                      busy
                          ? 'Saving…'
                          : editing
                          ? 'Save profile'
                          : 'Edit profile',
                    ),
                  ),
                  if (ref
                          .watch(profileProvider(widget.uid))
                          .value?['profileCompleted'] ==
                      true)
                    TextButton(
                      onPressed: busy ? null : () => context.go('/home'),
                      child: const Text('Back to dashboard'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
