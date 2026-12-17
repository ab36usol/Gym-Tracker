/// Normalizes a user-entered video link.
///
/// Returns null for empty input. A missing scheme is completed with
/// `https://` ("youtu.be/abc" works). Only http(s) links with a host are
/// accepted; anything else throws a [FormatException].
String? normalizeVideoUrl(String? input) {
  final text = input?.trim() ?? '';
  if (text.isEmpty) return null;
  final withScheme = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(text)
      ? text
      : 'https://$text';
  final uri = Uri.tryParse(withScheme);
  if (uri == null ||
      !(uri.scheme == 'http' || uri.scheme == 'https') ||
      uri.host.isEmpty ||
      !uri.host.contains('.') ||
      text.contains(' ')) {
    throw FormatException('Kein gültiger Link', input);
  }
  return uri.toString();
}

/// YouTube search for the correct execution of an exercise (no fixed video,
/// so links never go stale).
Uri youtubeSearchUri(String exerciseName) => Uri.https(
  'www.youtube.com',
  '/results',
  {'search_query': '$exerciseName richtige Ausführung'},
);
