import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/platform/image_sharer.dart';
import 'package:material_ui/material_ui.dart';

/// Logical width of share images; rendered with [kSharePixelRatio]
/// → 1080 px (sharp in messengers, still small as PNG).
const double kShareCardWidth = 360;
const double kSharePixelRatio = 3;

/// Full-screen preview of a share image ([card]) + "Teilen" (Android share
/// sheet) / "Bild speichern" (Windows). Shared by all share pages.
class SharePreview extends ConsumerStatefulWidget {
  const SharePreview({
    required this.card,
    required this.fileName,
    required this.text,
    this.top,
    super.key,
  });

  /// Optional controls above the preview (e.g. a range selector).
  final Widget? top;

  /// The image content, [kShareCardWidth] wide.
  final Widget card;

  /// File name of the PNG (e.g. `training_2026-12-16.png`).
  final String fileName;

  /// Text that accompanies the image in the share sheet.
  final String text;

  @override
  ConsumerState<SharePreview> createState() => _SharePreviewState();
}

class _SharePreviewState extends ConsumerState<SharePreview> {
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

  Future<void> _share() async {
    setState(() => _busy = true);
    final sharer = ref.read(imageSharerProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final png = await _renderPng();
      final saved = await sharer.share(
        png,
        fileName: widget.fileName,
        text: widget.text,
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
    final sharesViaSheet = ref.watch(imageSharerProvider).opensShareSheet;
    return Column(
      children: [
        ?widget.top,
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
                    child: RepaintBoundary(key: _cardKey, child: widget.card),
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
                onPressed: _busy ? null : _share,
                icon: Icon(sharesViaSheet ? Icons.share : Icons.save_alt),
                label: Text(sharesViaSheet ? 'Teilen' : 'Bild speichern'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
