import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'firebase_options.dart';
import 'providers/session.dart';
import 'screens/auth.dart';
import 'screens/dashboard.dart';
import 'screens/profile.dart';
import 'screens/scholarships.dart';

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

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    ref.listen(authProvider, (_, _) => changed());
    final uid = auth.value?.uid;
    if (uid != null) {
      ref.watch(profileProvider(uid));
      ref.listen(profileProvider(uid), (_, _) => changed());
    }
    const navy = Color(0xff0b1f3a);
    const teal = Color(0xff007f79);
    return MaterialApp.router(
      title: 'Scholarship Scout',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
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
    router.dispose();
    refresh.dispose();
    super.dispose();
  }
}
