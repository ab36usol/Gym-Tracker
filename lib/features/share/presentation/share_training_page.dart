import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/platform/image_sharer.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/share/training_share.dart';
import 'package:gym_tracker/features/share/application/share_providers.dart';
import 'package:gym_tracker/features/share/presentation/training_share_card.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Preview of the share image of one training + "Teilen" (Android share
/// sheet) / "Bild speichern" (Windows).
class ShareTrainingPage extends ConsumerStatefulWidget {
  const ShareTrainingPage({required this.sessionId, super.key});

  final int sessionId;

  @override
  ConsumerState<ShareTrainingPage> createState() => _ShareTrainingPageState();
}

class _ShareTrainingPageState extends ConsumerState<ShareTrainingPage> {
  final _cardKey = GlobalKey();
  bool _busy = false;

  Future<Uint8List> _renderPng() async {
    final boundary =
        _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: kSharePixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _share(TrainingShareSummary summary) async {
    setState(() => _busy = true);
    final sharer = ref.read(imageSharerProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final png = await _renderPng();
      final day = DateFormat('yyyy-MM-dd').format(summary.date);
      final saved = await sharer.share(
        png,
        fileName: 'training_$day.png',
        text: 'Mein Training vom ${formatShortDate(summary.date)} 💪',
      );
      if (saved && !sharer.opensShareSheet) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Bild gespeichert')),
        );
      }
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Teilen fehlgeschlagen: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(trainingShareSummaryProvider(widget.sessionId));
    final sharesViaSheet = ref.watch(imageSharerProvider).opensShareSheet;
    return Scaffold(
      appBar: AppBar(title: const Text('Training teilen')),
      body: switch (summary) {
        AsyncData(value: final s?) => Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(blurRadius: 12, color: Color(0x33000000)),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: RepaintBoundary(
                          key: _cardKey,
                          child: TrainingShareCard(summary: s),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('shareImage'),
                    onPressed: _busy ? null : () => _share(s),
                    icon: Icon(sharesViaSheet ? Icons.share : Icons.save_alt),
                    label: Text(sharesViaSheet ? 'Teilen' : 'Bild speichern'),
                  ),
                ),
              ),
            ),
          ],
        ),
        AsyncData() => const Center(child: Text('Training nicht gefunden')),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
