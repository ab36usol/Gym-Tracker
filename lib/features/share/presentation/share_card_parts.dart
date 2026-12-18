import 'package:gym_tracker/core/theme/app_theme.dart';
import 'package:gym_tracker/features/share/presentation/share_preview.dart';
import 'package:gym_tracker/widgets/app_icon/app_icon_painter.dart';
import 'package:material_ui/material_ui.dart';

/// Frame of every share image: fixed width, always light (looks the same
/// in every chat), header, [children], "Erstellt mit Gym Tracker".
class ShareCardFrame extends StatelessWidget {
  const ShareCardFrame({
    required this.header,
    required this.children,
    super.key,
  });

  final ShareCardHeader header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.light(),
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          return SizedBox(
            width: kShareCardWidth,
            child: Material(
              color: scheme.surface,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  ...children,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Text(
                      'Erstellt mit Gym Tracker',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Red header with app icon, [title] and [subtitle].
class ShareCardHeader extends StatelessWidget {
  const ShareCardHeader({
    required this.title,
    required this.subtitle,
    this.titleKey,
    super.key,
  });

  final String title;
  final String subtitle;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const onHeader = Colors.white;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFB71C1C), Color(0xFF7F1D1D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const AppIconPreview(style: AppIconStyle.defaultStyle, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: titleKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: onHeader,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: onHeader.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One key figure (icon, value, label) in the stats row of a share image.
class ShareStat extends StatelessWidget {
  const ShareStat({
    required this.icon,
    required this.value,
    required this.label,
    super.key,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
