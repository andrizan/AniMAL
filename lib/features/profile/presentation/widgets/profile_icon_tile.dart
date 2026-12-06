import 'package:material_ui/material_ui.dart';

/// The 40px rounded tile that leads an API status or settings row.
class ProfileIconTile extends StatelessWidget {
  const new({required this.icon, super.key, this.background, this.foreground});

  final IconData icon;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: background ?? scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, size: 20, color: foreground ?? scheme.onSurface),
    );
  }
}
