import 'package:material_ui/material_ui.dart';

/// The one icon tile that stands in for an illustration in empty, error and
/// success states: a rounded square with a centred icon. Soft accent by
/// default, so pass a status pair for a failure or a success.
class StateTile extends StatelessWidget {
  const new({
    required this.icon,
    super.key,
    this.background,
    this.foreground,
    this.size = 76,
  });

  final IconData icon;
  final Color? background;
  final Color? foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background ?? scheme.primaryContainer,
        borderRadius: BorderRadius.circular((size * 0.34).roundToDouble()),
      ),
      child: Icon(
        icon,
        size: (size * 0.45).roundToDouble(),
        color: foreground ?? scheme.onPrimaryContainer,
      ),
    );
  }
}
