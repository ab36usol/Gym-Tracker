import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/platform/url_opener.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_guide.dart';
import 'package:gym_tracker/domain/exercises/video_link.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:material_ui/material_ui.dart';

/// "Anleitung": steps, tips and common mistakes plus video links.
class ExerciseGuideSection extends ConsumerWidget {
  const ExerciseGuideSection({required this.exercise, super.key});

  final Exercise exercise;

  Future<void> _open(BuildContext context, WidgetRef ref, Uri uri) async {
    final opened = await ref.read(urlOpenerProvider).open(uri);
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link konnte nicht geöffnet werden')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final seedKey = exercise.seedKey;
    final guide = seedKey == null
        ? null
        : ref.watch(exerciseGuidesProvider).value?[seedKey];
    final videoUrl = exercise.videoUrl;

    return Column(
      key: const Key('exerciseGuide'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Anleitung', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (guide != null)
          _GuideContent(guide: guide)
        else if (exercise.isCustom)
          Text(
            'Für eigene Übungen gibt es keine eingebaute Anleitung. '
            'Über „Bearbeiten“ kannst du einen eigenen Video-Link hinterlegen.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (videoUrl != null)
              FilledButton.icon(
                key: const Key('openOwnVideo'),
                onPressed: () =>
                    unawaited(_open(context, ref, Uri.parse(videoUrl))),
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Eigenes Video'),
              ),
            OutlinedButton.icon(
              key: const Key('youtubeSearch'),
              onPressed: () => unawaited(
                _open(context, ref, youtubeSearchUri(exercise.name)),
              ),
              icon: const Icon(Icons.search),
              label: const Text('Videos auf YouTube suchen'),
            ),
          ],
        ),
        if (guide != null) ...[
          const SizedBox(height: 12),
          Text(
            'Allgemeine Hinweise, kein Ersatz für eine persönliche '
            'Einweisung. Bei Schmerzen die Übung abbrechen.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _GuideContent extends StatelessWidget {
  const _GuideContent({required this.guide});

  final ExerciseGuide guide;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, step) in guide.steps.indexed)
          _GuideLine(
            leading: CircleAvatar(
              radius: 11,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
            ),
            text: step,
          ),
        if (guide.tips.isNotEmpty)
          _GuideList(
            key: const Key('guideTips'),
            title: 'Tipps',
            icon: Icons.lightbulb_outline,
            iconColor: colors.primary,
            items: guide.tips,
          ),
        if (guide.mistakes.isNotEmpty)
          _GuideList(
            key: const Key('guideMistakes'),
            title: 'Häufige Fehler',
            icon: Icons.warning_amber_rounded,
            iconColor: colors.error,
            items: guide.mistakes,
          ),
      ],
    );
  }
}

class _GuideList extends StatelessWidget {
  const _GuideList({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.items,
    super.key,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final List<String> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        for (final item in items)
          _GuideLine(
            leading: Icon(icon, size: 20, color: iconColor),
            text: item,
          ),
      ],
    ),
  );
}

class _GuideLine extends StatelessWidget {
  const _GuideLine({required this.leading, required this.text});

  final Widget leading;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 24, child: Center(child: leading)),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
