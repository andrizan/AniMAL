import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/features/search/domain/search_filters.dart';
import 'package:animal/features/search/providers/search_providers.dart';
import 'package:animal/shared/widgets/menu_pill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _anyYear = 0;

/// The format, status and year pills under the search field, and the button
/// that drops them all while any is set.
class SearchFilterBar extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(searchFiltersProvider);
    final notifier = ref.read(searchFiltersProvider.notifier);
    final years = [
      _anyYear,
      for (var y = DateTime.now().year + 1; y >= firstSearchYear; y--) y,
    ];
    final pills = ClipRect(
      clipper: const _SidesClipper(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        child: Row(
          children: [
            MenuPill<SearchFormat>(
              tooltip: 'Filter by format',
              value: filters.format,
              values: SearchFormat.values,
              labelOf: (format) => format.label,
              active: filters.format != SearchFormat.all,
              onSelected: notifier.setFormat,
            ),
            const SizedBox(width: AppSpacing.sm),
            MenuPill<SearchStatus>(
              tooltip: 'Filter by status',
              value: filters.status,
              values: SearchStatus.values,
              labelOf: (status) => status.label,
              active: filters.status != SearchStatus.any,
              onSelected: notifier.setStatus,
            ),
            const SizedBox(width: AppSpacing.sm),
            MenuPill<int>(
              tooltip: 'Filter by year',
              value: filters.year ?? _anyYear,
              values: years,
              labelOf: (year) => year == _anyYear ? 'Any year' : '$year',
              active: filters.year != null,
              onSelected: (year) =>
                  notifier.setYear(year == _anyYear ? null : year),
            ),
          ],
        ),
      ),
    );
    if (!filters.isActive) return pills;
    return Row(
      children: [
        Expanded(child: pills),
        Padding(
          padding: const EdgeInsets.only(right: AppSpacing.sm),
          child: TextButton(
            onPressed: notifier.clear,
            child: const Text('Clear filters'),
          ),
        ),
      ],
    );
  }
}

/// Cuts the pills off at the sides, where they scroll under the neighbouring
/// button, but not above and below, where their shadow reaches.
class _SidesClipper extends CustomClipper<Rect> {
  const new();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    -AppSpacing.xxl,
    size.width,
    size.height + AppSpacing.xxl,
  );

  @override
  bool shouldReclip(_SidesClipper oldClipper) => false;
}
