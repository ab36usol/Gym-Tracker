import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/exercises/video_link.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_selection.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_role_legend.dart';
import 'package:material_ui/material_ui.dart';

const double _kTwoColumnMinWidth = 760;
const String _kMuscleError = 'Bitte mindestens einen primären Muskel wählen';

/// Create (no [exerciseId]) or edit an exercise. Muscles are picked by tapping
/// the muscle map (1× primary, 2× secondary, 3× off) or via the list.
class ExerciseEditPage extends ConsumerStatefulWidget {
  const ExerciseEditPage({
    this.exerciseId,
    this.initialName = '',
    this.initialEquipment,
    this.popWithId = false,
    super.key,
  });

  final int? exerciseId;

  /// Prefilled values of a new exercise (opened from the exercise picker).
  final String initialName;
  final Equipment? initialEquipment;

  /// After creating: return the new id to the caller instead of opening the
  /// detail page.
  final bool popWithId;

  bool get isNew => exerciseId == null;

  @override
  ConsumerState<ExerciseEditPage> createState() => _ExerciseEditPageState();
}

class _ExerciseEditPageState extends ConsumerState<ExerciseEditPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _videoUrl = TextEditingController();
  Equipment _equipment = Equipment.barbell;
  ExerciseTracking _tracking = ExerciseTracking.weightReps;
  Map<MuscleId, MuscleRole> _muscles = const {};
  MuscleId? _lastTapped;
  Exercise? _original;
  bool _loading = false;
  bool _saving = false;
  bool _showMuscleError = false;

  @override
  void initState() {
    super.initState();
    final id = widget.exerciseId;
    if (id != null) {
      _loading = true;
      unawaited(_load(id));
    } else {
      _name.text = widget.initialName;
      _equipment = widget.initialEquipment ?? _equipment;
    }
  }

  Future<void> _load(int id) async {
    Exercise? e;
    try {
      e = await ref.read(exerciseRepositoryProvider).getById(id);
    } on Object {
      e = null;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _original = e;
      if (e != null) {
        _name.text = e.name;
        _description.text = e.description ?? '';
        _videoUrl.text = e.videoUrl ?? '';
        _equipment = e.equipment;
        _muscles = e.muscles;
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _videoUrl.dispose();
    super.dispose();
  }

  /// The own video link is offered for custom exercises (built-in ones
  /// have a guide and a YouTube search).
  bool get _showVideoField => _original?.isCustom ?? true;

  bool get _hasPrimary => _muscles.containsValue(MuscleRole.primary);

  void _onMuscleTap(MuscleId muscle) => setState(() {
    _muscles = toggleMuscle(_muscles, muscle);
    _lastTapped = muscle;
    if (_hasPrimary) _showMuscleError = false;
  });

  void _setRole(MuscleId muscle, MuscleRole? role) => setState(() {
    _muscles = {
      for (final e in _muscles.entries)
        if (e.key != muscle) e.key: e.value,
      muscle: ?role,
    };
    if (_hasPrimary) _showMuscleError = false;
  });

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    if (!_hasPrimary) {
      setState(() => _showMuscleError = true);
      // The inline error may be scrolled out of view on phones.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(_kMuscleError)));
    }
    if (!formOk || !_hasPrimary || _saving) return;

    setState(() => _saving = true);
    final repo = ref.read(exerciseRepositoryProvider);
    try {
      final original = _original;
      if (original == null) {
        final id = await repo.createCustom(
          name: _name.text,
          description: _description.text,
          equipment: _equipment,
          muscles: _muscles,
          videoUrl: _videoUrl.text,
          tracking: _tracking,
        );
        if (!mounted) return;
        if (widget.popWithId) {
          Navigator.pop(context, id);
        } else {
          context.go(AppRoutes.exerciseDetail(id));
        }
      } else {
        await repo.update(
          original.copyWith(
            name: _name.text,
            description: _description.text,
            equipment: _equipment,
            muscles: _muscles,
            videoUrl: _showVideoField ? _videoUrl.text : original.videoUrl,
          ),
        );
        if (mounted) context.go(AppRoutes.exerciseDetail(original.id));
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isNew ? 'Neue Übung' : 'Übung bearbeiten';
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!widget.isNew && _original == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: Text('Übung nicht gefunden')),
      );
    }

    final fields = _buildFields(context);
    final picker = _buildMusclePicker(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              key: const Key('saveExercise'),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Speichern'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= _kTwoColumnMinWidth) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: fields,
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  SizedBox(
                    width: 380,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: picker,
                    ),
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [...fields, const SizedBox(height: 16), ...picker],
            );
          },
        ),
      ),
    );
  }

  String? _validateVideoUrl(String? value) {
    try {
      normalizeVideoUrl(value);
      return null;
    } on FormatException {
      return 'Bitte einen gültigen Link eingeben (https://…)';
    }
  }

  List<Widget> _buildFields(BuildContext context) => [
    TextFormField(
      key: const Key('exerciseName'),
      controller: _name,
      decoration: const InputDecoration(
        labelText: 'Name',
        border: OutlineInputBorder(),
      ),
      textCapitalization: TextCapitalization.sentences,
      maxLength: 120,
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Bitte einen Namen eingeben' : null,
    ),
    const SizedBox(height: 8),
    TextFormField(
      controller: _description,
      decoration: const InputDecoration(
        labelText: 'Beschreibung (optional)',
        border: OutlineInputBorder(),
      ),
      minLines: 2,
      maxLines: 5,
    ),
    if (_showVideoField) ...[
      const SizedBox(height: 8),
      TextFormField(
        key: const Key('exerciseVideoUrl'),
        controller: _videoUrl,
        decoration: const InputDecoration(
          labelText: 'Video-Link (optional)',
          hintText: 'z. B. https://youtu.be/…',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.link),
        ),
        keyboardType: TextInputType.url,
        autocorrect: false,
        validator: _validateVideoUrl,
      ),
    ],
    const SizedBox(height: 16),
    Text('Equipment', style: Theme.of(context).textTheme.titleSmall),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in Equipment.values)
          ChoiceChip(
            label: Text(e.label),
            selected: _equipment == e,
            onSelected: (_) => setState(() => _equipment = e),
          ),
      ],
    ),
    // Fixed after creation: logged sets depend on it.
    if (_original == null) ...[
      const SizedBox(height: 16),
      Text('Erfassung', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in ExerciseTracking.values)
            ChoiceChip(
              key: Key('tracking_${t.name}'),
              label: Text(t.label),
              selected: _tracking == t,
              onSelected: (_) => setState(() => _tracking = t),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        'Dauer: z. B. Plank (mit Stoppuhr). Dauer + Distanz: z. B. Laufen. '
        'Kann später nicht mehr geändert werden.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  ];

  List<Widget> _buildMusclePicker(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Text('Muskeln', style: theme.textTheme.titleSmall),
      const SizedBox(height: 4),
      Text(
        'Antippen: 1× primär, 2× sekundär, 3× abwählen',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      MuscleMap(
        intensities: roleIntensities(_muscles),
        onMuscleTap: _onMuscleTap,
        highlightedMuscle: _lastTapped,
      ),
      const MuscleRoleLegend(),
      if (_showMuscleError)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _kMuscleError,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      const SizedBox(height: 8),
      ExpansionTile(
        key: const Key('muscleListPicker'),
        tilePadding: EdgeInsets.zero,
        title: const Text('Muskeln als Liste wählen'),
        children: [
          for (final m in MuscleId.values)
            _MuscleRoleRow(
              muscle: m,
              role: _muscles[m],
              onChanged: (role) => _setRole(m, role),
            ),
        ],
      ),
    ];
  }
}

enum _RoleChoice { none, primary, secondary }

class _MuscleRoleRow extends StatelessWidget {
  const _MuscleRoleRow({
    required this.muscle,
    required this.role,
    required this.onChanged,
  });

  final MuscleId muscle;
  final MuscleRole? role;
  final ValueChanged<MuscleRole?> onChanged;

  @override
  Widget build(BuildContext context) {
    final choice = switch (role) {
      null => _RoleChoice.none,
      MuscleRole.primary => _RoleChoice.primary,
      MuscleRole.secondary => _RoleChoice.secondary,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(muscle.label)),
          SegmentedButton<_RoleChoice>(
            key: Key('role_${muscle.name}'),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: _RoleChoice.none, label: Text('–')),
              ButtonSegment(value: _RoleChoice.primary, label: Text('Primär')),
              ButtonSegment(value: _RoleChoice.secondary, label: Text('Sek.')),
            ],
            selected: {choice},
            onSelectionChanged: (s) => onChanged(switch (s.single) {
              _RoleChoice.none => null,
              _RoleChoice.primary => MuscleRole.primary,
              _RoleChoice.secondary => MuscleRole.secondary,
            }),
          ),
        ],
      ),
    );
  }
}
