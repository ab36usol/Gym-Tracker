import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/plans/plan_templates.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Ready-made plans (`kPlanTemplates`) that are copied into the user's plans
/// and can be adapted there.
class PlanTemplatesPage extends ConsumerWidget {
  const PlanTemplatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Seed key → exercise name (names may be edited by the user).
    final names = <String, String>{
      for (final e
          in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
        if (e.seedKey != null) e.seedKey!: e.name,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Planvorlagen')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Text(
                  'Wähle eine Vorlage. Sie wird als eigener Plan kopiert – '
                  'Übungen, Sätze, Wiederholungen und Pausen kannst du danach '
                  'frei ändern. Gewichte trägst du beim ersten Training ein.',
                ),
              ),
              for (final t in kPlanTemplates)
                _TemplateCard(template: t, names: names),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateCard extends ConsumerStatefulWidget {
  const _TemplateCard({required this.template, required this.names});

  final PlanTemplate template;
  final Map<String, String> names;

  @override
  ConsumerState<_TemplateCard> createState() => _TemplateCardState();
}

class _TemplateCardState extends ConsumerState<_TemplateCard> {
  bool _busy = false;

  Future<void> _use() async {
    setState(() => _busy = true);
    final template = widget.template;
    final id = await ref
        .read(planRepositoryProvider)
        .createPlanFromTemplate(template);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.go(AppRoutes.plan(id));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '„${template.name}“ wurde zu deinen Plänen hinzugefügt. '
          'Passe ihn gern an.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = widget.template;
    return Card(
      key: Key('template_${t.key}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _Tag(Icons.signal_cellular_alt, t.level),
                _Tag(Icons.event_repeat, t.frequency),
                _Tag(
                  Icons.view_day_outlined,
                  formatCount(t.days.length, 'Tag', 'Tage'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(t.description),
            Theme(
              // No divider lines around the expansion tile inside the card.
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: Key('templateDetails_${t.key}'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(
                  '${formatExerciseCount(t.exerciseCount)} anzeigen',
                  style: theme.textTheme.labelLarge,
                ),
                children: [
                  for (final day in t.days) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      child: Text(day.name, style: theme.textTheme.titleSmall),
                    ),
                    for (final e in day.exercises)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(widget.names[e.seedKey] ?? e.seedKey),
                            ),
                            Text(
                              '${e.sets} × ${e.reps}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                key: Key('useTemplate_${t.key}'),
                onPressed: _busy ? null : _use,
                icon: const Icon(Icons.add),
                label: const Text('Übernehmen'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
