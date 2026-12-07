import 'dart:async';

import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/home/presentation/widgets/anime_list_tab.dart';
import 'package:animal/features/home/presentation/widgets/list_find_bar.dart';
import 'package:animal/shared/providers/anime_list_providers.dart'
    show AiringFilter, ListSort, refreshUserAnimeListProvider;
import 'package:animal/shared/widgets/pill_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Home tab with tabbed anime lists and filter bar.
class AnimeHomeTab extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AnimeHomeTab> createState() => _AnimeHomeTabState();
}

class _AnimeHomeTabState extends ConsumerState<AnimeHomeTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _findController = TextEditingController();
  final _findFocus = FocusNode();

  ListSort _sortBy = ListSort.name;
  bool _ascending = true;
  AiringFilter _airingFilter = AiringFilter.all;
  bool _loaded = false;
  SharedPreferences? _prefs;

  static const _tabLabels = [
    'Watching',
    'Plan to Watch',
    'On Hold',
    'Completed',
    'Dropped',
  ];

  static const List<WatchStatus> _statuses = [
    WatchStatus.watching,
    WatchStatus.planToWatch,
    WatchStatus.onHold,
    WatchStatus.completed,
    WatchStatus.dropped,
  ];

  bool _isRefreshing = false;
  bool _finding = false;
  String _query = '';
  int _findTab = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabLabels.length, vsync: this)
      ..addListener(_onTabChanged);
    unawaited(_loadPrefs());
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging || _tabController.index == _findTab) {
      return;
    }
    _findController.clear();
    setState(() {
      _findTab = _tabController.index;
      _query = '';
    });
  }

  void _openFind() {
    if (_finding) {
      _findFocus.requestFocus();
    } else {
      setState(() => _finding = true);
    }
  }

  void _setQuery(String query) => setState(() => _query = query);

  void _clearQuery() {
    _findController.clear();
    _setQuery('');
    _findFocus.requestFocus();
  }

  void _closeFind() {
    _findController.clear();
    setState(() {
      _finding = false;
      _query = '';
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    final sort = ListSort.fromStored(prefs.get('list_sort'));
    final ascending = prefs.getBool('list_ascending') ?? true;
    final filterIndex = (prefs.getInt('airing_filter') ?? 0).clamp(
      0,
      AiringFilter.values.length - 1,
    );
    if (!mounted) return;
    setState(() {
      _sortBy = sort;
      _ascending = ascending;
      _airingFilter = AiringFilter.values[filterIndex];
      _loaded = true;
    });
  }

  Future<void> _saveSort(ListSort sort) async {
    setState(() => _sortBy = sort);
    await _prefs?.setInt('list_sort', sort.index);
  }

  Future<void> _saveAscending(bool ascending) async {
    setState(() => _ascending = ascending);
    await _prefs?.setBool('list_ascending', ascending);
  }

  Future<void> _saveAiringFilter(AiringFilter filter) async {
    setState(() => _airingFilter = filter);
    await _prefs?.setInt('airing_filter', filter.index);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    _findController.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await ref.read(refreshUserAnimeListProvider)(
        _statuses[_tabController.index],
      );
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = StatusColors.of(context);
    return Column(
      children: [
        // Tab bar
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page - AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.page,
            0,
          ),
          child: PillTabBar(
            controller: _tabController,
            labels: _tabLabels,
            dots: [
              colors.listWatching,
              colors.listPlanToWatch,
              colors.listOnHold,
              colors.listCompleted,
              colors.listDropped,
            ],
          ),
        ),

        // Filter bar
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: _SortPill(
                        sortBy: _sortBy,
                        ascending: _ascending,
                        onSort: _saveSort,
                        onDirection: _saveAscending,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: _MenuPill<AiringFilter>(
                        tooltip: 'Filter by airing status',
                        value: _airingFilter,
                        values: AiringFilter.values,
                        labelOf: (f) => f.label,
                        onSelected: _saveAiringFilter,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.find_in_page_outlined),
                tooltip: 'Find in list',
                isSelected: _finding,
                onPressed: _openFind,
              ),
              IconButton(
                icon: _isRefreshing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                tooltip: 'Refresh',
                onPressed: _isRefreshing ? null : _handleRefresh,
              ),
            ],
          ),
        ),

        if (_finding)
          ListFindBar(
            controller: _findController,
            focusNode: _findFocus,
            hint: 'Find in ${_tabLabels[_findTab]}',
            onChanged: _setQuery,
            onClose: _closeFind,
          ),

        // Tab content
        if (_loaded)
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                for (final (index, status) in _statuses.indexed)
                  AnimeListTab(
                    status: status,
                    sortBy: _sortBy,
                    ascending: _ascending,
                    airingFilter: _airingFilter,
                    query: index == _findTab ? _query : '',
                    onClearQuery: _clearQuery,
                  ),
              ],
            ),
          )
        else
          const Expanded(child: Center(child: CircularProgressIndicator())),
      ],
    );
  }
}

/// The pill body shared by the sort and filter menus: a card pill (so it
/// lifts like every card), drawn 40px tall inside a 48px hit area.
class _PillBody extends StatelessWidget {
  const new({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 48,
      child: Center(
        widthFactor: 1,
        child: Card(
          margin: EdgeInsets.zero,
          shape: const StadiumBorder(),
          child: Container(
            height: 40,
            padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: theme.textTheme.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(icon, size: 18, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Title ↑": the sort field with its direction. The menu lists the fields
/// and, below a divider, the two directions.
class _SortPill extends StatelessWidget {
  const new({
    required this.sortBy,
    required this.ascending,
    required this.onSort,
    required this.onDirection,
  });

  final ListSort sortBy;
  final bool ascending;
  final ValueChanged<ListSort> onSort;
  final ValueChanged<bool> onDirection;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<Object>(
      tooltip: 'Sort by',
      onSelected: (value) {
        if (value is ListSort) onSort(value);
        if (value is bool) onDirection(value);
      },
      itemBuilder: (context) => [
        for (final s in ListSort.values)
          PopupMenuItem<Object>(
            value: s,
            child: Row(
              children: [
                Expanded(child: Text(s.label)),
                if (s == sortBy)
                  Icon(Icons.check_rounded, size: 18, color: scheme.primary),
              ],
            ),
          ),
        const PopupMenuDivider(),
        for (final (direction, label, icon) in const [
          (true, 'Ascending', Icons.arrow_upward),
          (false, 'Descending', Icons.arrow_downward),
        ])
          PopupMenuItem<Object>(
            value: direction,
            child: Row(
              children: [
                Icon(icon, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(label)),
                if (direction == ascending)
                  Icon(Icons.check_rounded, size: 18, color: scheme.primary),
              ],
            ),
          ),
      ],
      child: _PillBody(
        label: sortBy.label,
        icon: ascending ? Icons.arrow_upward : Icons.arrow_downward,
      ),
    );
  }
}

/// A pill that opens a menu of [values].
class _MenuPill<T> extends StatelessWidget {
  const new({
    required this.tooltip,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onSelected,
  });

  final String tooltip;
  final T value;
  final List<T> values;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      initialValue: value,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final v in values)
          PopupMenuItem(value: v, child: Text(labelOf(v))),
      ],
      child: _PillBody(label: labelOf(value), icon: Icons.expand_more_rounded),
    );
  }
}
