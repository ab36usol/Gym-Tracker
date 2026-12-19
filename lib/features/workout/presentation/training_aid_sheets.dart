import 'package:flutter/services.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/core/utils/number_input.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/training/training_aids.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:material_ui/material_ui.dart';

/// "8,5" for RPE values.
String formatRpe(double rpe) => formatNumber(rpe);

/// Asks which warm-up sets to add before [workingWeight]. Returns the sets
/// to add, or null if cancelled.
Future<List<({int reps, double weight})>?> showWarmupSheet(
  BuildContext context, {
  required String exerciseName,
  required double workingWeight,
  required Equipment equipment,
}) {
  final sets = warmupSets(workingWeight, equipment);
  return showModalBottomSheet<List<({int reps, double weight})>>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Aufwärmen', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '$exerciseName · Arbeitsgewicht ${formatWeight(workingWeight)}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              if (sets.isEmpty)
                const Text('Für dieses Gewicht sind keine Aufwärmsätze nötig.')
              else
                for (final s in sets)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          child: Text('A', style: theme.textTheme.labelMedium),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formatSet(s.reps, s.weight),
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 8),
              Text(
                'Leichte Sätze mit sauberer Technik; Aufwärmsätze zählen '
                'nicht für Statistik und Rekorde.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Abbrechen'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('addWarmups'),
                    onPressed: sets.isEmpty
                        ? null
                        : () => Navigator.pop(context, sets),
                    child: const Text('Hinzufügen'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Plate calculator for barbell / SZ bar, starting with [initialWeight].
Future<void> showPlateCalculator(
  BuildContext context, {
  required double initialWeight,
  required Equipment equipment,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => _PlateCalculator(
    initialWeight: initialWeight,
    initialBar: defaultBarWeight(equipment),
  ),
);

class _PlateCalculator extends StatefulWidget {
  const _PlateCalculator({
    required this.initialWeight,
    required this.initialBar,
  });

  final double initialWeight;
  final double initialBar;

  @override
  State<_PlateCalculator> createState() => _PlateCalculatorState();
}

class _PlateCalculatorState extends State<_PlateCalculator> {
  static const _bars = [20.0, 15.0, 10.0];

  late final _weight = TextEditingController(
    text: formatDecimalInput(widget.initialWeight),
  );
  late double _bar = widget.initialBar;

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = parseDecimalInput(_weight.text) ?? 0;
    final result = plateBreakdown(total, barWeight: _bar);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Scheibenrechner', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('plateWeight'),
                    controller: _weight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Gesamtgewicht',
                      suffixText: 'kg',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Stange', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            SegmentedButton<double>(
              showSelectedIcon: false,
              segments: [
                for (final b in _bars)
                  ButtonSegment(
                    value: b,
                    label: Text(formatWeight(b), key: Key('bar_${b.round()}')),
                  ),
              ],
              selected: {_bar},
              onSelectionChanged: (s) => setState(() => _bar = s.single),
            ),
            const SizedBox(height: 20),
            if (result == null)
              Text(
                'Das Gewicht ist leichter als die Stange.',
                style: theme.textTheme.bodyLarge,
              )
            else ...[
              _PlateBar(plates: result.perSide),
              const SizedBox(height: 12),
              Text(
                result.perSide.isEmpty
                    ? 'Nur die Stange.'
                    : 'Je Seite: '
                          '${result.perSide.map(formatNumber).join(' + ')} kg',
                key: const Key('platesPerSide'),
                style: theme.textTheme.titleMedium,
              ),
              if (!result.isExact)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Nicht genau möglich: geladen sind '
                    '${formatWeight(result.loadedWeight)} '
                    '(je Seite fehlen ${formatWeight(result.remainder)}).',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// One side of the bar: sleeve with the plates drawn by size.
class _PlateBar extends StatelessWidget {
  const _PlateBar({required this.plates});

  final List<double> plates;

  static Color _color(double plate) => switch (plate) {
    25 => const Color(0xFFD32F2F),
    20 => const Color(0xFF1976D2),
    15 => const Color(0xFFFBC02D),
    10 => const Color(0xFF388E3C),
    5 => const Color(0xFF616161),
    _ => const Color(0xFF9E9E9E),
  };

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    return SizedBox(
      height: 96,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Sleeve start (inner collar).
          Container(width: 28, height: 12, color: outline),
          Container(width: 6, height: 40, color: outline),
          for (final p in plates)
            Container(
              width: p >= 10 ? 16 : 11,
              height: 30 + 66 * (p / 25).clamp(0.2, 1.0),
              margin: const EdgeInsets.only(left: 2),
              decoration: BoxDecoration(
                color: _color(p),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          Expanded(
            child: Container(
              height: 12,
              margin: const EdgeInsets.only(left: 2),
              color: outline.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// RPE of a set: returns the chosen value, `-1` for "none", null if closed.
Future<double?> showRpeSheet(
  BuildContext context, {
  required String setLabel,
  required double? current,
}) => showModalBottomSheet<double>(
  context: context,
  showDragHandle: true,
  builder: (context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('RPE für Satz $setLabel', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Wie schwer war der Satz? 10 = keine Wiederholung mehr möglich, '
              '8 = noch etwa 2 im Tank, 6 = noch 4 oder mehr.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in kRpeOptions)
                  ChoiceChip(
                    key: Key('rpe_${formatRpe(v)}'),
                    label: Text(formatRpe(v)),
                    selected: current == v,
                    onSelected: (_) => Navigator.pop(context, v),
                  ),
                ChoiceChip(
                  key: const Key('rpe_none'),
                  label: const Text('Keine'),
                  selected: current == null,
                  onSelected: (_) => Navigator.pop(context, -1.0),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  },
);

/// Which side the open sets of an exercise train. Null = cancelled.
Future<({TrainedSide? side})?> showSideSheet(
  BuildContext context, {
  required TrainedSide? current,
}) => showModalBottomSheet<({TrainedSide? side})>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ListTile(
          title: Text('Einseitig trainieren'),
          subtitle: Text(
            'Gilt für alle offenen Sätze. Danach kannst du jeden Satz '
            'einzeln über L / R umschalten.',
          ),
        ),
        for (final side in <TrainedSide?>[null, ...TrainedSide.values])
          ListTile(
            key: Key('sideOption_${side?.name ?? 'both'}'),
            leading: CircleAvatar(child: Text(side?.short ?? 'L+R')),
            title: Text(side?.label ?? 'Beide Seiten'),
            trailing: side == current ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, (side: side)),
          ),
      ],
    ),
  ),
);

/// Edits the note of the whole training. Returns the new text or null.
Future<String?> showSessionNoteDialog(
  BuildContext context, {
  required String? current,
}) => showDialog<String>(
  context: context,
  builder: (context) => _SessionNoteDialog(current: current),
);

class _SessionNoteDialog extends StatefulWidget {
  const _SessionNoteDialog({required this.current});

  final String? current;

  @override
  State<_SessionNoteDialog> createState() => _SessionNoteDialogState();
}

class _SessionNoteDialogState extends State<_SessionNoteDialog> {
  late final _controller = TextEditingController(text: widget.current ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Notiz zum Training'),
    content: TextField(
      key: const Key('sessionNoteField'),
      controller: _controller,
      autofocus: true,
      minLines: 2,
      maxLines: 5,
      maxLength: 500,
      decoration: const InputDecoration(
        hintText: 'z. B. Schulter gezwickt, wenig geschlafen',
        border: OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        key: const Key('saveSessionNote'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Speichern'),
      ),
    ],
  );
}
