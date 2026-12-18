import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'data/repository.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/progress/progress_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/weight/weight_screen.dart';
import 'notifications/reminder_service.dart';
import 'state/app_state.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'de';
  await initializeDateFormatting('de');
  await ReminderService.instance.init();
  runApp(const ProviderScope(child: DuoSportoApp()));
}

class DuoSportoApp extends StatelessWidget {
  const DuoSportoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DuoSporto',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const RootGate(),
    );
  }
}

/// Zeigt Onboarding oder die App und lädt beim Zurückkehren neu
/// (z.B. wenn über Nacht ein neuer Tag begonnen hat).
class RootGate extends ConsumerStatefulWidget {
  const RootGate({super.key});

  @override
  ConsumerState<RootGate> createState() => _RootGateState();
}

class _RootGateState extends ConsumerState<RootGate> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(appProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider);
    return app.when(
      loading: () => const Scaffold(
        body: Center(child: Text('🦊', style: TextStyle(fontSize: 72))),
      ),
      error: (e, st) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Fehler beim Laden:\n$e', textAlign: TextAlign.center),
          ),
        ),
      ),
      data: (snap) =>
          snap == null ? const OnboardingScreen() : MainShell(snap: snap),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.snap});
  final AppSnapshot snap;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(snap: widget.snap),
      WeightScreen(snap: widget.snap),
      ProgressScreen(snap: widget.snap),
      SettingsScreen(snap: widget.snap),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Heute'),
          NavigationDestination(icon: Icon(Icons.monitor_weight_outlined), label: 'Gewicht'),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), label: 'Erfolge'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Einstellungen'),
        ],
      ),
    );
  }
}
