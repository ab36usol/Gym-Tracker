import 'package:gym_tracker/domain/training/effort.dart';
import 'package:material_ui/material_ui.dart';

/// Face and colour of a [SetEffort]. The faces differ as well, so the
/// rating does not depend on telling colours apart.
(IconData, Color) effortLook(SetEffort effort) => switch (effort) {
  SetEffort.easy => (Icons.mood, const Color(0xFF43A047)),
  SetEffort.medium => (Icons.sentiment_neutral, const Color(0xFFF9A825)),
  SetEffort.hard => (
    Icons.sentiment_very_dissatisfied,
    const Color(0xFFE53935),
  ),
};

/// "Wie war's?" with three smileys below a completed set. Tapping the
/// selected one removes the rating.
class SetEffortRow extends StatelessWidget {
  const SetEffortRow({
    required this.setId,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final int setId;
  final SetEffort? selected;
  final ValueChanged<SetEffort?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = selected;
    return Padding(
      key: Key('effortRow_$setId'),
      padding: const EdgeInsets.only(left: 12, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              current?.label ?? 'Wie war der Satz?',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
          for (final e in SetEffort.values)
            IconButton(
              key: Key('effort_${e.name}_$setId'),
              tooltip: e.label,
              isSelected: current == e,
              style: IconButton.styleFrom(
                backgroundColor: current == e
                    ? effortLook(e).$2.withValues(alpha: 0.2)
                    : null,
              ),
              icon: Icon(
                effortLook(e).$1,
                size: 28,
                color: current == null || current == e
                    ? effortLook(e).$2
                    : theme.colorScheme.outline,
              ),
              onPressed: () => onSelected(current == e ? null : e),
            ),
        ],
      ),
    );
  }
}
