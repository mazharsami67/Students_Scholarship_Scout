import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/session.dart';
import 'scholarships.dart';
import 'apply_helper.dart';
import 'tracker.dart';

const destinations = ['Home', 'Explore', 'AI Helper', 'Tracker'];
const icons = [
  Icons.home_outlined,
  Icons.explore_outlined,
  Icons.auto_awesome_outlined,
  Icons.bookmark_outline,
];

class Dashboard extends ConsumerWidget {
  const Dashboard({super.key, required this.section});
  final String section;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = destinations.indexOf(section);
    final uid = ref.watch(authProvider).value?.uid;
    final name = uid == null
        ? ''
        : ref.watch(profileProvider(uid)).value?['fullName'] ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scholarship Scout'),
        actions: [
          IconButton(
            tooltip: 'Student profile',
            onPressed: () => context.go('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => context.go(
          '/${destinations[i].toLowerCase().replaceAll(' ', '-')}',
        ),
        destinations: [
          for (var i = 0; i < 4; i++)
            NavigationDestination(icon: Icon(icons[i]), label: destinations[i]),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (index == 0) ...[
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xff0b1f3a),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.school_outlined,
                          color: Color(0xff78d9ce),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Welcome, $name',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(color: Colors.white),
                        ),
                        TextButton(
                          onPressed: () => context.go('/profile'),
                          child: const Text(
                            'View profile',
                            style: TextStyle(color: Color(0xffa4e9de)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Recommended scholarships',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Recommendations(),
                  TextButton(
                    onPressed: () => context.go('/explore'),
                    child: const Text('Explore all scholarships'),
                  ),
                  if (uid != null)
                    ApplicationOverview(
                      key: ValueKey('home-$uid'),
                      uid: uid,
                      dashboard: true,
                    ),
                ] else if (index == 1) ...[
                  const Explorer(),
                ] else if (index == 2 && uid != null) ...[
                  ApplyHelper(key: ValueKey(uid), uid: uid),
                ] else if (index == 3 && uid != null) ...[
                  ApplicationOverview(
                    key: ValueKey(uid),
                    uid: uid,
                    dashboard: false,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
