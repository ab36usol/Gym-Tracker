import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
    title: 'Kalender',
    icon: Icons.calendar_month,
    phase: 5,
  );
}
