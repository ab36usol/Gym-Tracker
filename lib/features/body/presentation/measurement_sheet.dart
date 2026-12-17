import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:material_ui/material_ui.dart';

/// Metrics shown directly; the circumferences sit in an expandable section.
const List<BodyMetric> _mainMetrics = [BodyMetric.weight, BodyMetric.bodyFat];

/// Enter or edit all measurements of one day ([day] = today if null).
Future<void> showMeasurementSheet(BuildContext context, {DateTime? day}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _MeasurementSheet(initialDay: day),
    );

class _MeasurementSheet extends ConsumerStatefulWidget {
  const _MeasurementSheet({this.initialDay});

  final DateTime? initialDay;

  @override
  ConsumerState<_MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends ConsumerState<_MeasurementSheet> {
  late DateTime _day;
  final _controllers = {
    for (final m in BodyMetric.values) m: TextEditingController(),
  };
  final _errors = <BodyMetric, String>{};

  /// Values stored for [_day] when it was loaded.
  Map<BodyMetric, double> _stored = const {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _day = dateOnly(widget.initialDay ?? ref.read(clockProvider).now());
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final values = await ref.read(bodyRepositoryProvider).valuesOn(_day);
    if (!mounted) return;
    setState(() {
      _stored = values;
      _errors.clear();
      for (final MapEntry(key: m, value: c) in _controllers.entries) {
        final v = values[m];
        c.text = v == null ? '' : formatNumber(v);
      }
      _loading = false;
    });
  }

  Future<void> _pickDay() async {
    final today = dateOnly(ref.read(clockProvider).now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked == null || isSameDay(picked, _day)) return;
    _day = dateOnly(picked);
    await _load();
  }

  Future<void> _save() async {
    final values = <BodyMetric, double?>{};
    final errors = <BodyMetric, String>{};
    for (final MapEntry(key: m, value: c) in _controllers.entries) {
      switch (parseBodyValue(c.text, m)) {
        case BodyValueOk(:final value):
          values[m] = value;
        case BodyValueEmpty():
          if (_stored.containsKey(m)) values[m] = null;
        case BodyValueInvalid(:final message):
          errors[m] = message;
      }
    }
    if (errors.isNotEmpty) {
      setState(
        () => _errors
          ..clear()
          ..addAll(errors),
      );
      return;
    }
    setState(() => _saving = true);
    await ref.read(bodyRepositoryProvider).saveDay(_day, values);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    setState(() => _saving = true);
    await ref.read(bodyRepositoryProvider).deleteDay(_day);
    if (mounted) Navigator.pop(context);
  }

  Widget _field(BodyMetric m) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key('bodyField_${m.name}'),
      controller: _controllers[m],
      enabled: !_loading,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: m.label,
        suffixText: m.unit,
        errorText: _errors[m],
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final circumferences = BodyMetric.values.where(
      (m) => !_mainMetrics.contains(m),
    );
    final hasCircumferences = circumferences.any(_stored.containsKey);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Körpermaße', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            ListTile(
              key: const Key('bodyDay'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(formatDate(_day)),
              subtitle: const Text('Tag ändern'),
              onTap: _saving ? null : _pickDay,
            ),
            const SizedBox(height: 8),
            for (final m in _mainMetrics) _field(m),
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                // Rebuilt per loaded day so stored values open the section.
                key: ValueKey('circumferences_${_day}_$hasCircumferences'),
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: hasCircumferences,
                title: const Text('Umfänge', key: Key('bodyCircumferences')),
                subtitle: const Text('Brust, Taille, Arme, Beine …'),
                childrenPadding: const EdgeInsets.only(top: 8),
                children: [for (final m in circumferences) _field(m)],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Leere Felder werden nicht gespeichert. Am besten morgens '
              'nüchtern wiegen – die Kurve zeigt zusätzlich den '
              '7-Tage-Schnitt.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            OverflowBar(
              alignment: _stored.isEmpty
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.end,
              overflowSpacing: 8,
              children: [
                if (_stored.isNotEmpty)
                  TextButton.icon(
                    key: const Key('deleteMeasurement'),
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Tag löschen'),
                  ),
                FilledButton(
                  key: const Key('saveMeasurement'),
                  onPressed: _loading || _saving ? null : _save,
                  child: const Text('Speichern'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
