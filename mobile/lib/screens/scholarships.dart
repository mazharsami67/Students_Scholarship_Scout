import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/session.dart';
import '../services/scholarships.dart';
import '../widgets/save_scholarship.dart';

final recommendationsProvider = FutureProvider.autoDispose((ref) async {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return <dynamic>[];
  ref.watch(profileProvider(uid));
  final data = await scholarshipRequest('matches');
  return data['matches'] as List<dynamic>;
});

class ScholarshipCard extends StatelessWidget {
  const ScholarshipCard({super.key, required this.record, this.match});
  final Map<String, dynamic> record;
  final Map<String, dynamic>? match;
  @override
  Widget build(BuildContext context) {
    final details = match;
    return Card(
      child: ListTile(
        title: Text(record['title'] as String),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${record['provider']} • ${(record['degreeLevels'] as List).join(', ')}',
            ),
            Text(
              '${(record['hostCountries'] as List).join(', ')} • ${record['fundingType']} funding',
            ),
            if (details != null) ...[
              Text(
                'Match ${details['match_score'] == null ? 'unknown' : "${details['match_score']}%"} • ${details['earned_points']}/${details['assessable_points']} points • ${details['evidence_coverage']}% coverage',
              ),
              Text(details['eligibility_status'] as String),
              if ((details['evidence_coverage'] as num) < 60)
                const Text('Limited evidence — review requirements.'),
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Match explanation'),
                    content: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final entry in [
                            ('Matched', 'matched_reasons'),
                            ('Failed or different', 'failed_reasons'),
                            ('Needs review', 'unknown_reasons'),
                          ]) ...[
                            Text(
                              entry.$1,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            for (final reason in details[entry.$2] as List)
                              Text('• $reason'),
                          ],
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Why this match?'),
              ),
            ],
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/scholarships/${record['id']}'),
      ),
    );
  }
}

class Recommendations extends ConsumerWidget {
  const Recommendations({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(recommendationsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(recommendationsProvider),
            child: const Text('Unable to load matches. Retry'),
          ),
          data: (matches) => matches.isEmpty
              ? const Text('No scholarships available yet.')
              : Column(
                  children: [
                    for (final match in matches.take(3))
                      ScholarshipCard(
                        record: Map<String, dynamic>.from(
                          match['scholarship'] as Map,
                        ),
                        match: Map<String, dynamic>.from(match as Map),
                      ),
                  ],
                ),
        );
  }
}

class Explorer extends StatefulWidget {
  const Explorer({super.key});
  @override
  State<Explorer> createState() => _ExplorerState();
}

class _ExplorerState extends State<Explorer> {
  final filters = <String, String>{};
  bool personalized = false;
  late Future<Map<String, dynamic>> results;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    results = scholarshipRequest(
      personalized ? 'matches' : 'scholarships',
      Map.of(filters),
    );
  }

  void refresh() => setState(load);
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Explore scholarships',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Catalog')),
            ButtonSegment(value: true, label: Text('My matches')),
          ],
          selected: {personalized},
          onSelectionChanged: (selection) {
            personalized = selection.first;
            refresh();
          },
        ),
        const SizedBox(height: 12),
        for (final entry in [
          ('q', 'Search title or provider'),
          ('country', 'Destination country'),
          ('field', 'Field of study'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              decoration: InputDecoration(labelText: entry.$2),
              onChanged: (value) => filters[entry.$1] = value.trim(),
              onSubmitted: (_) => refresh(),
            ),
          ),
        for (final entry in [
          ('degree', 'Degree', ['', 'Bachelor’s', 'Master’s', 'PhD']),
          ('funding', 'Funding', ['', 'full', 'partial', 'unknown']),
          (
            'deadline_status',
            'Deadline',
            ['', 'confirmed', 'closed', 'rolling', 'not_announced', 'unknown'],
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DropdownButtonFormField<String>(
              initialValue: filters[entry.$1] ?? '',
              decoration: InputDecoration(labelText: entry.$2),
              items: [
                for (final value in entry.$3)
                  DropdownMenuItem(
                    value: value,
                    child: Text(
                      value.isEmpty ? 'Any' : value.replaceAll('_', ' '),
                    ),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => filters[entry.$1] = value ?? ''),
            ),
          ),
        FilledButton(
          onPressed: refresh,
          child: const Text('Search scholarships'),
        ),
        const SizedBox(height: 12),
        FutureBuilder<Map<String, dynamic>>(
          future: results,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return TextButton(
                onPressed: refresh,
                child: const Text('Unable to load scholarships. Retry'),
              );
            }
            final records =
                (snapshot.data?[personalized ? 'matches' : 'scholarships']
                    as List?) ??
                [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${records.length} results'),
                if (records.isEmpty)
                  const Text('No scholarships match these filters.'),
                for (final item in records)
                  ScholarshipCard(
                    record: Map<String, dynamic>.from(
                      (personalized ? item['scholarship'] : item) as Map,
                    ),
                    match: personalized
                        ? Map<String, dynamic>.from(item as Map)
                        : null,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class ScholarshipDetail extends StatefulWidget {
  const ScholarshipDetail({super.key, required this.id});
  final String id;
  @override
  State<ScholarshipDetail> createState() => _ScholarshipDetailState();
}

class _ScholarshipDetailState extends State<ScholarshipDetail> {
  late Future<Map<String, dynamic>> result = scholarshipRequest(
    'scholarships/${widget.id}',
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scholarship details')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: FutureBuilder<Map<String, dynamic>>(
            future: result,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(
                    () => result = scholarshipRequest(
                      'scholarships/${widget.id}',
                    ),
                  ),
                  child: const Text('Unable to load details. Retry'),
                );
              }
              final data = snapshot.data!;
              final deadline = data['deadline'] as Map;
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    data['title'] as String,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text(data['provider'] as String),
                  const SizedBox(height: 12),
                  SaveScholarshipButton(sid: widget.id),
                  const SizedBox(height: 16),
                  Text(data['description'] as String),
                  for (final entry in [
                    ('Destination', (data['hostCountries'] as List).join(', ')),
                    ('Degrees', (data['degreeLevels'] as List).join(', ')),
                    ('Funding', data['fundingDescription']),
                    ('Cycle', data['applicationCycle']),
                    (
                      'Deadline',
                      '${deadline['status']} ${deadline['date'] ?? ''} ${deadline['time'] ?? ''} ${deadline['timezone'] ?? ''}',
                    ),
                    ('Last reviewed', data['lastReviewedAt']),
                    ('Verification', data['verificationStatus']),
                  ])
                    ListTile(
                      title: Text(entry.$1),
                      subtitle: Text(
                        entry.$2 == null || entry.$2 == ''
                            ? 'Unknown'
                            : '${entry.$2}',
                      ),
                    ),
                  Text(
                    'Requirements',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final rule in (data['eligibility'] as Map).values)
                    ListTile(
                      title: Text(rule['description'] as String),
                      subtitle: Text(rule['verificationStatus'] as String),
                    ),
                  for (final document in data['requiredDocuments'] as List)
                    ListTile(title: Text(document['title'] as String)),
                  const Text(
                    'Check the official provider for the complete document list and current eligibility.',
                  ),
                  Text(data['reviewNotes'] as String),
                  for (final source
                      in (data['sourceUrls'] as List).cast<String>())
                    TextButton(
                      onPressed: () async {
                        if (!await launchUrl(
                              Uri.parse(source),
                              mode: LaunchMode.externalApplication,
                            ) &&
                            context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not open source.'),
                            ),
                          );
                        }
                      },
                      child: Text(source),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
