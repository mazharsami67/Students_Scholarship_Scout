import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'firebase_options.dart';
import 'providers/session.dart';
import 'screens/auth.dart';
import 'screens/dashboard.dart';
import 'screens/profile.dart';
import 'screens/scholarships.dart';
import 'screens/tracker.dart';
import 'services/applications.dart';
import 'services/reminders.dart';
import 'models/deadline.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    runApp(const ProviderScope(child: ScoutApp()));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Firebase could not start. Check your connection and reopen Scholarship Scout.',
            ),
          ),
        ),
      ),
    );
  }
}

String? sessionRedirect(
  String path, {
  required bool waiting,
  required bool error,
  required bool signedIn,
  required bool complete,
}) {
  final gate = error
      ? '/connection'
      : waiting
      ? '/loading'
      : !signedIn
      ? '/login'
      : !complete
      ? '/profile'
      : null;
  if (gate != null) return path == gate ? null : gate;
  return ['/login', '/loading', '/connection', '/'].contains(path)
      ? '/home'
      : null;
}

class ScoutApp extends ConsumerStatefulWidget {
  const ScoutApp({super.key});
  @override
  ConsumerState<ScoutApp> createState() => _ScoutAppState();
}

class _ScoutAppState extends ConsumerState<ScoutApp> {
  final refresh = ValueNotifier<int>(0);
  final messenger = GlobalKey<ScaffoldMessengerState>();
  final announcedReminders = <int>{};
  Timer? reminderTimer;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      reminderTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => showDueReminder(),
      );
    }
  }

  void showDueReminder() {
    if (!kIsWeb || !mounted) return;
    final uid = ref.read(authProvider).value?.uid;
    if (uid == null) return;
    final apps = ref.read(applicationsProvider(uid)).value;
    final catalog = ref.read(trackedCatalogProvider(uid)).value;
    final reminders = ref.read(reminderProvider(uid)).value;
    if (apps == null || catalog == null || reminders == null) return;
    final records = catalog.records;
    final now = DateTime.now();
    for (final sid in upcomingApplicationIds(apps.records, records, now)) {
      final reminder = reminders[sid];
      if (reminder == null ||
          !reminder.scheduled ||
          reminder.when.isAfter(now) ||
          reminder.deadlineSignature !=
              verifiedDeadline(records[sid])?.signature ||
          announcedReminders.contains(reminder.id)) {
        continue;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            ref.read(authProvider).value?.uid != uid ||
            !announcedReminders.add(reminder.id)) {
          return;
        }
        messenger.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              'Deadline reminder: ${records[sid]?['title'] ?? sid}',
            ),
            action: SnackBarAction(
              label: 'View',
              onPressed: () => router.push('/applications/$sid'),
            ),
          ),
        );
      });
      WidgetsBinding.instance.ensureVisualUpdate();
      break;
    }
  }

  late final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final uid = auth.value?.uid;
      final profile = uid == null ? null : ref.read(profileProvider(uid));
      return sessionRedirect(
        state.uri.path,
        waiting: auth.isLoading || (profile?.isLoading ?? false),
        error: auth.hasError || (profile?.hasError ?? false),
        signedIn: uid != null,
        complete: profile?.value?['profileCompleted'] == true,
      );
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const AuthScreen()),
      GoRoute(
        path: '/loading',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(
        path: '/connection',
        builder: (_, _) => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to load your account.'),
                TextButton(
                  onPressed: () {
                    final uid = ref.read(authProvider).value?.uid;
                    if (uid != null) ref.invalidate(profileProvider(uid));
                    ref.invalidate(authProvider);
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/profile',
        builder: (_, _) {
          final uid = ref.read(authProvider).value?.uid;
          return uid == null
              ? const SizedBox.shrink()
              : ProfileScreen(key: ValueKey(uid), uid: uid);
        },
      ),
      GoRoute(
        path: '/scholarships/:id',
        builder: (_, state) =>
            ScholarshipDetail(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/applications/:id',
        builder: (_, state) =>
            ApplicationDetail(sid: state.pathParameters['id']!),
      ),
      for (final path in destinations)
        GoRoute(
          path: '/${path.toLowerCase().replaceAll(' ', '-')}',
          builder: (_, _) => Dashboard(section: path),
        ),
    ],
  );
  void changed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refresh.value++;
    });
  }

  Future<void> reconcileReminders(String uid) async {
    final apps = ref.read(applicationsProvider(uid)).value;
    final catalog = ref.read(trackedCatalogProvider(uid)).value;
    if (apps == null ||
        catalog == null ||
        !apps.confirmed ||
        !catalog.confirmed ||
        ref.read(authProvider).value?.uid != uid) {
      return;
    }
    try {
      final changed = await reminderService.reconcile(
        uid,
        apps.records,
        catalog.records,
      );
      if (changed && mounted && ref.read(authProvider).value?.uid == uid) {
        ref.invalidate(reminderProvider(uid));
      }
      showDueReminder();
    } catch (_) {
      debugPrint('Unable to reconcile local reminders.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    ref.listen(authProvider, (previous, next) async {
      changed();
      final oldUid = previous?.value?.uid;
      if (oldUid != null && oldUid != next.value?.uid) {
        announcedReminders.clear();
        messenger.currentState?.clearSnackBars();
        try {
          await reminderService.cancelForUser(oldUid);
        } catch (_) {
          debugPrint('Unable to cancel signed-out reminders.');
        }
      }
    });
    final uid = auth.value?.uid;
    if (uid != null) {
      ref.watch(profileProvider(uid));
      ref.listen(profileProvider(uid), (_, _) => changed());
      ref.listen(applicationsProvider(uid), (_, _) => reconcileReminders(uid));
      ref.listen(
        trackedCatalogProvider(uid),
        (_, _) => reconcileReminders(uid),
      );
      if (kIsWeb) {
        ref.listen(reminderProvider(uid), (_, _) => showDueReminder());
      }
    }
    const navy = Color(0xff0b1f3a);
    const teal = Color(0xff007f79);
    return MaterialApp.router(
      title: 'Scholarship Scout',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      scaffoldMessengerKey: messenger,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: teal)
            .copyWith(primary: teal, onSurface: navy),
        scaffoldBackgroundColor: const Color(0xfff5f8fc),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xffd9e6e6)),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    reminderTimer?.cancel();
    router.dispose();
    refresh.dispose();
    super.dispose();
  }
}
