import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen intro shown once on the first start (see `OnboardingGate`)
/// and from the settings: what the app does, that data stays local (backup
/// hint) and how to start (template, own plan or right away).
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});

  static const int pageCount = 3;

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Marks the intro as done and leaves it towards [location].
  void _finish(String location) {
    unawaited(
      ref
          .read(settingsRepositoryProvider)
          .update((p) => p.copyWith(onboardingDone: true)),
    );
    context.go(location);
  }

  void _next() => unawaited(
    _controller.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isLast = _page == WelcomePage.pageCount - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Visibility(
                      visible: !isLast,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: TextButton(
                        key: const Key('welcomeSkip'),
                        onPressed: () => _finish(AppRoutes.today),
                        child: const Text('Überspringen'),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      const _IntroPage(),
                      const _PrivacyPage(),
                      _StartPage(onChoose: _finish),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 16, 16),
                  child: Row(
                    children: [
                      _PageDots(count: WelcomePage.pageCount, current: _page),
                      const Spacer(),
                      if (!isLast)
                        FilledButton(
                          key: const Key('welcomeNext'),
                          onPressed: _next,
                          child: const Text('Weiter'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scrollable page body with a big icon and a title.
class _WelcomeContent extends StatelessWidget {
  const _WelcomeContent({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      children: [
        Center(
          child: CircleAvatar(
            radius: 44,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(
              icon,
              size: 48,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.title, this.text);

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(text, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage();

  @override
  Widget build(BuildContext context) => const _WelcomeContent(
    icon: Icons.fitness_center,
    title: 'Willkommen beim Gym Tracker',
    children: [
      _Feature(
        Icons.check_circle_outline,
        'Training protokollieren',
        'Gewicht und Wiederholungen werden vom letzten Mal vorausgefüllt. '
            'Satz abhaken, der Pausen-Timer läuft.',
      ),
      _Feature(
        Icons.accessibility_new,
        'Muskelkarte',
        'Sieh auf einen Blick, welche Muskeln du heute trainiert hast.',
      ),
      _Feature(
        Icons.list_alt,
        'Pläne und Kalender',
        'Trainingspläne mit Tagen und Zielen, Trainings im Kalender planen.',
      ),
      _Feature(
        Icons.show_chart,
        'Fortschritt',
        'Diagramme, Rekorde, Steigerungsvorschläge und Statistiken.',
      ),
    ],
  );
}

class _PrivacyPage extends StatelessWidget {
  const _PrivacyPage();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _WelcomeContent(
      icon: Icons.lock_outline,
      title: 'Deine Daten bleiben bei dir',
      children: [
        const Text(
          'Kein Konto, keine Cloud, keine Werbung, kein Tracking. Alles wird '
          'nur auf diesem Gerät gespeichert, die App funktioniert komplett '
          'offline.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Card(
          key: const Key('welcomeBackupHint'),
          color: theme.colorScheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.save_alt,
                  color: theme.colorScheme.onTertiaryContainer,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Denk an Sicherungen',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Wenn du die App löschst oder das Handy wechselst, '
                        'sind deine Daten sonst weg. Exportiere ab und zu '
                        'eine Sicherung: Zahnrad auf „Heute“, Bereich '
                        '„Daten“.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StartPage extends StatelessWidget {
  const _StartPage({required this.onChoose});

  final void Function(String location) onChoose;

  @override
  Widget build(BuildContext context) => _WelcomeContent(
    icon: Icons.rocket_launch_outlined,
    title: 'Wie möchtest du starten?',
    children: [
      const Text(
        'Mit einer Vorlage hast du sofort einen fertigen Plan, den du '
        'jederzeit anpassen kannst.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        key: const Key('welcomeTemplates'),
        onPressed: () => onChoose(AppRoutes.planTemplates),
        icon: const Icon(Icons.auto_awesome_outlined),
        label: const Text('Plan aus Vorlage wählen'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const Key('welcomeOwnPlan'),
        onPressed: () => onChoose(AppRoutes.plans),
        icon: const Icon(Icons.edit_note),
        label: const Text('Eigenen Plan anlegen'),
      ),
      const SizedBox(height: 8),
      TextButton(
        key: const Key('welcomeStart'),
        onPressed: () => onChoose(AppRoutes.today),
        child: const Text('Ohne Plan loslegen'),
      ),
    ],
  );
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(right: 6),
            width: i == current ? 20 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == current ? scheme.primary : scheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}
