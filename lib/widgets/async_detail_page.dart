import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Detail page for an item loaded by id: [builder] once it is there,
/// otherwise a plain page with a spinner, the error or [notFound].
Widget asyncDetailPage<T extends Object>(
  AsyncValue<T?> value, {
  required String notFound,
  required Widget Function(T item) builder,
}) {
  Widget plain(Widget body) => Scaffold(
    appBar: AppBar(),
    body: Center(child: body),
  );
  return switch (value) {
    AsyncData(value: final item?) => builder(item),
    AsyncData() => plain(Text(notFound)),
    AsyncError(:final error) => plain(Text('Fehler: $error')),
    _ => plain(const CircularProgressIndicator()),
  };
}
