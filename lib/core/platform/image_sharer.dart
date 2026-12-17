import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'image_sharer.g.dart';

/// Hands a PNG image to the platform: the system share sheet on Android
/// (WhatsApp, Signal, mail, …), a save dialog elsewhere.
abstract interface class ImageSharer {
  /// `true` if [share] opens the system share sheet, `false` if it saves a
  /// file (button label "Teilen" vs. "Speichern").
  bool get opensShareSheet;

  /// Shares/saves [png] as [fileName]. [text] accompanies the image where
  /// the target supports it. Returns `false` if the user cancelled a save
  /// dialog (the share sheet gives no reliable answer: always `true`).
  Future<bool> share(
    Uint8List png, {
    required String fileName,
    required String text,
  });
}

/// Android: `ImageShare.kt` (channel `gym_tracker/share`) writes the image to
/// the app cache and opens the share sheet via a FileProvider URI. No
/// storage permission needed, nothing is sent without the user's choice.
class MethodChannelImageSharer implements ImageSharer {
  const MethodChannelImageSharer([
    this._channel = const MethodChannel('gym_tracker/share'),
  ]);

  final MethodChannel _channel;

  @override
  bool get opensShareSheet => true;

  @override
  Future<bool> share(
    Uint8List png, {
    required String fileName,
    required String text,
  }) async {
    await _channel.invokeMethod<void>('shareImage', <String, Object>{
      'bytes': png,
      'fileName': fileName,
      'text': text,
    });
    return true;
  }
}

/// Windows (and other desktops): native "save as" dialog.
class SaveDialogImageSharer implements ImageSharer {
  const SaveDialogImageSharer();

  @override
  bool get opensShareSheet => false;

  @override
  Future<bool> share(
    Uint8List png, {
    required String fileName,
    required String text,
  }) async {
    final path = await FilePicker.saveFile(
      dialogTitle: 'Bild speichern',
      fileName: fileName,
      bytes: png,
      mimeType: 'image/png',
      windowsOptions: const WindowsOptions(saveExtensions: ['png']),
    );
    return path != null;
  }
}

@Riverpod(keepAlive: true)
ImageSharer imageSharer(Ref ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return const MethodChannelImageSharer();
  }
  return const SaveDialogImageSharer();
}
