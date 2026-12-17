import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:gym_tracker/widgets/text_prompt_dialog.dart';
import 'package:material_ui/material_ui.dart';

class PlansPage extends ConsumerWidget {
  const PlansPage({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await showTextPrompt(
      context,
      title: 'Neuer Trainingsplan',
      label: 'Name, z. B. „Push/Pull/Beine“',
      confirmLabel: 'Anlegen',
    );
    if (name == null) return;
    final id = await ref.read(planRepositoryProvider).createPlan(name);
    if (context.mounted) context.go(AppRoutes.plan(id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trainingspläne'),
        actions: [
          IconButton(
            key: const Key('planTemplates'),
            tooltip: 'Vorlagen',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => context.go(AppRoutes.planTemplates),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // All shell tabs live in one route: the default shared hero tag would
        // clash ("multiple heroes that share the same tag").
        heroTag: null,
        key: const Key('createPlan'),
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Plan anlegen'),
      ),
      body: switch (plans) {
        AsyncData(:final value) when value.isEmpty => const _EmptyPlans(),
        AsyncData(:final value) => ListView.builder(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
          itemCount: value.length,
          itemBuilder: (context, i) => _PlanCard(plan: value[i]),
        ),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _EmptyPlans extends StatelessWidget {
  const _EmptyPlans();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.list_alt, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Noch keine Trainingspläne',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Lege einen Plan mit Trainingstagen an, z. B. Push, Pull und '
              'Beine, oder übernimm eine fertige Vorlage und passe sie an.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.tonalIcon(
              key: const Key('emptyPlansTemplates'),
              onPressed: () => context.go(AppRoutes.planTemplates),
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Vorlage verwenden'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final WorkoutPlan plan;

  @override
  Widget build(BuildContext context) {
    final days = plan.days.map((d) => d.name).join(' · ');
    final exerciseCount = plan.days.fold(0, (n, d) => n + d.exercises.length);
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.list_alt)),
        title: Text(plan.name),
        subtitle: Text(
          plan.days.isEmpty
              ? 'Noch keine Trainingstage'
              : '${formatCount(plan.days.length, 'Tag', 'Tage')} · '
                    '${formatExerciseCount(exerciseCount)}\n$days',
        ),
        isThreeLine: plan.days.isNotEmpty,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(AppRoutes.plan(plan.id)),
      ),
    );
  }
}
