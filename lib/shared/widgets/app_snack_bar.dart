import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

enum AppSnackKind {
  success(Icons.check_rounded),
  info(Icons.info_outline_rounded),
  copy(Icons.copy_rounded),
  download(Icons.download_rounded);

  new(this.icon);

  final IconData icon;
}

const _iconSize = 22.0;
const _sidePadding = 18.0;
const _defaultDuration = Duration(seconds: 4);

/// The one snack bar of the app: a leading icon for the [kind], the plain
/// [message], then an optional [action] and close icon. The colours, radius,
/// inset and type come from `snackBarTheme`.
SnackBar buildAppSnackBar(
  String message, {
  AppSnackKind kind = AppSnackKind.info,
  AppSnackBarAction? action,
  Duration? duration,
  bool showCloseIcon = false,
}) {
  final trailing = action != null || showCloseIcon;
  return SnackBar(
    padding: EdgeInsetsDirectional.only(
      start: _sidePadding,
      end: trailing ? 0 : _sidePadding,
    ),
    duration: duration ?? _defaultDuration,
    persist: false,
    showCloseIcon: showCloseIcon,
    action: action,
    content: _SnackContent(kind: kind, message: message),
  );
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  AppSnackKind kind = AppSnackKind.info,
  AppSnackBarAction? action,
  Duration? duration,
  bool showCloseIcon = false,
}) => showAppSnackBarOn(
  ScaffoldMessenger.of(context),
  message,
  kind: kind,
  action: action,
  duration: duration,
  showCloseIcon: showCloseIcon,
);

/// For callers that hold the messenger already: one read before an `await`,
/// or a global key.
void showAppSnackBarOn(
  ScaffoldMessengerState messenger,
  String message, {
  AppSnackKind kind = AppSnackKind.info,
  AppSnackBarAction? action,
  Duration? duration,
  bool showCloseIcon = false,
}) => messenger.showSnackBar(
  buildAppSnackBar(
    message,
    kind: kind,
    action: action,
    duration: duration,
    showCloseIcon: showCloseIcon,
  ),
);

class _SnackContent extends StatelessWidget {
  const new({required this.kind, required this.message});

  final AppSnackKind kind;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              kind.icon,
              size: _iconSize,
              color: DefaultTextStyle.of(context).style.color,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// A [SnackBarAction] drawn in the `bodyLarge` slot at w800. `snackBarTheme`
/// has no slot for the label style, and the stock action uses `labelLarge`.
/// It is pressed once, then hides the snack bar, like the stock one.
class AppSnackBarAction extends SnackBarAction {
  const new({super.key, required super.label, required super.onPressed});

  @override
  State<SnackBarAction> createState() => _AppSnackBarActionState();
}

class _AppSnackBarActionState extends State<SnackBarAction> {
  var _pressed = false;

  void _press() {
    if (_pressed) return;
    setState(() => _pressed = true);
    widget.onPressed();
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar(reason: SnackBarClosedReason.action);
  }

  @override
  Widget build(BuildContext context) {
    final bar = SnackBarTheme.of(context);
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: bar.actionTextColor,
        disabledForegroundColor: bar.disabledActionTextColor,
        textStyle: AppTextStyles.withWeight(
          Theme.of(context).textTheme.bodyLarge!,
          FontWeight.w800,
        ),
        padding: const EdgeInsetsDirectional.only(
          start: AppSpacing.md,
          end: _sidePadding,
        ),
      ),
      onPressed: _pressed ? null : _press,
      child: Text(widget.label),
    );
  }
}
