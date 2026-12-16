import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/app.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'de_DE';
  await initializeDateFormatting('de_DE');
  runApp(const ProviderScope(child: GymTrackerApp()));
}
