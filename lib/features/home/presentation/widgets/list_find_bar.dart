import 'package:animal/core/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// The "find in list" row under the filter bar: the pill field of the search
/// page and a Close action that hides it. [controller] owns the text so the
/// Clear button follows it without the parent rebuilding.
class ListFindBar extends StatelessWidget {
  const new({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    required this.onClose,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  OutlineInputBorder _pillBorder(BorderSide side) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.pill),
    borderSide: side,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Card(
              margin: EdgeInsets.zero,
              shape: const StadiumBorder(),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => TextField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: hint,
                    prefixIcon: const Icon(Icons.search),
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: 14,
                    ),
                    border: _pillBorder(BorderSide.none),
                    enabledBorder: _pillBorder(BorderSide.none),
                    focusedBorder: _pillBorder(
                      BorderSide(color: scheme.primary, width: 2),
                    ),
                    suffixIcon: value.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: 'Clear',
                            onPressed: () {
                              controller.clear();
                              onChanged('');
                              focusNode.requestFocus();
                            },
                          ),
                  ),
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          TextButton(onPressed: onClose, child: const Text('Close')),
        ],
      ),
    );
  }
}
