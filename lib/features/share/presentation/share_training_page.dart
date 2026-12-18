import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/features/share/application/share_providers.dart';
import 'package:gym_tracker/features/share/presentation/share_preview.dart';
import 'package:gym_tracker/features/share/presentation/training_share_card.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Preview of the share image of one training + "Teilen".
class ShareTrainingPage extends ConsumerWidget {
  const ShareTrainingPage({required this.sessionId, super.key});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(trainingShareSummaryProvider(sessionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Training teilen')),
      body: switch (summary) {
        AsyncData(value: final s?) => SharePreview(
          card: TrainingShareCard(summary: s),
          fileName: 'training_${DateFormat('yyyy-MM-dd').format(s.date)}.png',
          text: 'Mein Training vom ${formatShortDate(s.date)} 💪',
        ),
        AsyncData() => const Center(child: Text('Training nicht gefunden')),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
