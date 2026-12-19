import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/training/training_aids.dart';
import 'package:material_ui/material_ui.dart';

/// Advice for one exercise after a training.
typedef ExerciseAdvice = ({String name, ProgressionSuggestion suggestion});

/// "War leicht: nächstes Mal 62,5 statt 60 kg."
String adviceText(ProgressionSuggestion s) {
  final last = formatWeight(s.lastWeight);
  return switch (s.kind) {
    ProgressionKind.increaseWeight =>
      'War leicht: nächstes Mal ${formatWeight(s.weight)} statt $last.',
    ProgressionKind.decreaseWeight =>
      'Nur ${s.worstReps} von ${s.reps} Wdh. geschafft: nächstes Mal '
          '${formatWeight(s.weight)} statt $last.',
    ProgressionKind.keepWeight when s.weight <= 0 =>
      'Gut gefordert: bleib bei ${s.reps} Wdh.',
    ProgressionKind.keepWeight => 'Passt genau: bleib bei $last.',
    ProgressionKind.moreReps when s.weight <= 0 =>
      'Nächstes Mal ${s.reps} Wdh. versuchen.',
    ProgressionKind.moreReps =>
      'Bleib bei $last, bis alle Sätze ${s.reps} Wdh. haben.',
  };
}

/// "Fürs nächste Mal" in the dialog after finishing a training.
class TrainingAdviceList extends StatelessWidget {
  const TrainingAdviceList({required this.advice, super.key});

  final List<ExerciseAdvice> advice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const Key('trainingAdvice'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Fürs nächste Mal', style: theme.textTheme.titleSmall),
        for (final a in advice)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  switch (a.suggestion.kind) {
                    ProgressionKind.increaseWeight => Icons.trending_up,
                    ProgressionKind.decreaseWeight => Icons.trending_down,
                    _ => Icons.trending_flat,
                  },
                  size: 20,
                  color: theme.colorScheme.tertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        adviceText(a.suggestion),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
